package main

import (
	"bufio"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/url"
	"strings"
	"time"

	"github.com/metacubex/mihomo/adapter"
	"github.com/metacubex/mihomo/common/utils"
	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
)

const (
	fastDelayConcurrency   = 128
	defaultFastDelayMs     = 2500
	legacyHTTPSGstaticURL  = "https://www.gstatic.com/generate_204"
	defaultHTTPGstaticURL  = "http://www.gstatic.com/generate_204"
)

// delayTestSem bounds concurrent delay probes without retaining results in an
// unbounded map (unlike the legacy global mBatch).
var delayTestSem = make(chan struct{}, fastDelayConcurrency)

// handleFastAsyncTestDelay executes a high-concurrency, low-overhead delay test
// modeled after Surge Mac's benchmark:
//   - 128 concurrent probes with zero shared result-map contention/leak
//   - Direct raw HTTP/1.1 keep-alive HEAD over proxy.DialContext (zero
//     http.Transport/TLS pool churn for plain HTTP test URLs)
//   - On unified-delay=true: 1st HEAD warms the proxy tunnel + remote TCP,
//     2nd HEAD on the same keep-alive connection measures exact 1-RTT latency
//     with automatic fallback to 1st HEAD if the upstream closes keep-alive.
func handleFastAsyncTestDelay(paramsString string, fn func(string)) {
	go func() {
		delayTestSem <- struct{}{}
		defer func() {
			<-delayTestSem
		}()

		var params TestDelayParams
		if err := json.Unmarshal([]byte(paramsString), &params); err != nil {
			fn("")
			return
		}

		expectedStatus, err := utils.NewUnsignedRanges[uint16]("")
		if err != nil {
			fn("")
			return
		}

		timeoutMs := params.Timeout
		if timeoutMs <= 0 {
			timeoutMs = defaultFastDelayMs
		}

		ctx, cancel := context.WithTimeout(
			context.Background(),
			time.Millisecond*time.Duration(timeoutMs),
		)
		defer cancel()

		proxies := tunnel.AllProxies()
		proxy := proxies[params.ProxyName]

		requestedUrl := constantDefaultTestURL()
		if params.TestUrl != "" {
			requestedUrl = params.TestUrl
		}

		delayData := &Delay{
			Name:  params.ProxyName,
			Url:   requestedUrl,
			Value: -1,
		}

		if proxy == nil {
			data, _ := json.Marshal(delayData)
			fn(string(data))
			return
		}

		// Seamlessly upgrade the legacy slow HTTPS gstatic default to plain HTTP
		// for probing while keeping delayData.Url equal to requestedUrl so the UI
		// cache key always matches the caller.
		probeUrl := requestedUrl
		if probeUrl == legacyHTTPSGstaticURL {
			probeUrl = defaultHTTPGstaticURL
		}

		delay, err := runFastDelayProbe(ctx, proxy, probeUrl, expectedStatus)
		if err == nil && delay > 0 {
			delayData.Value = int32(delay)
		}

		data, _ := json.Marshal(delayData)
		fn(string(data))
	}()
}

func constantDefaultTestURL() string {
	if C.DefaultTestURL != "" {
		return C.DefaultTestURL
	}
	return defaultHTTPGstaticURL
}

func runFastDelayProbe(
	ctx context.Context,
	proxy C.Proxy,
	probeUrl string,
	expectedStatus utils.IntRanges[uint16],
) (uint16, error) {
	parsed, err := url.Parse(probeUrl)
	if err != nil {
		return 0, err
	}

	// For plain HTTP URLs, use a direct raw HTTP/1.1 keep-alive probe over the
	// proxy tunnel to eliminate TLS handshake overhead and http.Transport churn.
	if strings.EqualFold(parsed.Scheme, "http") {
		if delay, ok, fastErr := fastHTTPKeepAliveProbe(ctx, proxy, parsed, expectedStatus); ok {
			return delay, fastErr
		}
	}

	// Fallback to mihomo's standard URLTest for HTTPS or custom proxy types.
	return proxy.URLTest(ctx, probeUrl, expectedStatus)
}

func fastHTTPKeepAliveProbe(
	ctx context.Context,
	proxy C.Proxy,
	parsed *url.URL,
	expectedStatus utils.IntRanges[uint16],
) (uint16, bool, error) {
	// Resolve selector/group proxies to their concrete dialable proxy if possible,
	// while still supporting direct DialContext on any C.Proxy.
	port := parsed.Port()
	if port == "" {
		port = "80"
	}
	host := parsed.Hostname()
	if host == "" {
		return 0, false, errors.New("empty host")
	}

	var addr C.Metadata
	if err := addr.SetRemoteAddress(net.JoinHostPort(host, port)); err != nil {
		return 0, false, err
	}

	// Only use direct DialContext for concrete proxies (groups like URLTest/Selector
	// delegate cleanly through proxy.DialContext as well, except special built-ins
	// without DialContext support — fall back if DialContext fails on them).
	switch proxy.Type() {
	case C.Reject, C.RejectDrop, C.Pass, C.Compatible:
		return 0, false, nil
	}

	dialStart := time.Now()
	conn, err := proxy.DialContext(ctx, &addr)
	if err != nil {
		return 0, true, err
	}
	defer func() {
		_ = conn.Close()
	}()

	if deadline, ok := ctx.Deadline(); ok {
		_ = conn.SetDeadline(deadline)
	}

	reqPath := parsed.RequestURI()
	if reqPath == "" {
		reqPath = "/"
	}
	hostHeader := parsed.Host
	if hostHeader == "" {
		hostHeader = host
	}

	rawReq := fmt.Sprintf(
		"HEAD %s HTTP/1.1\r\nHost: %s\r\nConnection: keep-alive\r\nUser-Agent: QuanClash\r\n\r\n",
		reqPath,
		hostHeader,
	)

	reader := bufio.NewReaderSize(conn, 1024)
	dummyReq, _ := http.NewRequest(http.MethodHead, parsed.String(), nil)

	// Pass 1: warm up proxy protocol handshake + remote TCP + 1st HTTP response.
	if _, err = conn.Write([]byte(rawReq)); err != nil {
		return 0, true, err
	}
	resp1, err := http.ReadResponse(reader, dummyReq)
	if err != nil {
		return 0, true, err
	}
	status1 := resp1.StatusCode
	closedAfterFirst := resp1.Close
	_ = resp1.Body.Close()

	firstMs := elapsedMs(dialStart)
	if expectedStatus != nil && !expectedStatus.Check(uint16(status1)) {
		return 0, true, fmt.Errorf("unexpected status %d", status1)
	}

	// Pass 2 (when unified-delay is enabled and connection stayed open):
	// measures pure 1-RTT round-trip through the warm proxy tunnel (matching Surge).
	if adapter.UnifiedDelay.Load() && !closedAfterFirst {
		secondStart := time.Now()
		if _, wErr := conn.Write([]byte(rawReq)); wErr == nil {
			if resp2, rErr := http.ReadResponse(reader, dummyReq); rErr == nil {
				status2 := resp2.StatusCode
				_ = resp2.Body.Close()
				if expectedStatus == nil || expectedStatus.Check(uint16(status2)) {
					return elapsedMs(secondStart), true, nil
				}
			}
		}
	}

	return firstMs, true, nil
}

func elapsedMs(start time.Time) uint16 {
	ms := time.Since(start).Milliseconds()
	if ms < 1 {
		return 1
	}
	if ms > 65535 {
		return 65535
	}
	return uint16(ms)
}
