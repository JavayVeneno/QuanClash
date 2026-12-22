package main

import (
	"context"
	"encoding/json"
	"time"

	"github.com/metacubex/mihomo/common/utils"
	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
)

const (
	fastDelayConcurrency   = 128
	defaultFastDelayMs     = 5000
	defaultHTTPSGstaticURL = "https://www.gstatic.com/generate_204"
)

// delayTestSem bounds concurrent delay probes without retaining results in an
// unbounded map (unlike the legacy global mBatch).
var delayTestSem = make(chan struct{}, fastDelayConcurrency)

// handleFastAsyncTestDelay runs concurrent delay probes through Mihomo's native
// proxy.URLTest so:
//   - up to 128 probes run in parallel with zero shared result-map leak
//   - user/profile test URLs (including HTTPS) are never silently downgraded
//   - Mihomo's internal alive state, delay history, unified-delay keep-alive
//     2nd-HEAD measurement, and UrlTestHook all stay consistent.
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

		delay, err := proxy.URLTest(ctx, requestedUrl, expectedStatus)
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
	return defaultHTTPSGstaticURL
}
