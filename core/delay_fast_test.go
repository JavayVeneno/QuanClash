package main

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/metacubex/mihomo/adapter"
	"github.com/metacubex/mihomo/adapter/outbound"
	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
)

func TestDefaultTestURLPreservesHTTPS(t *testing.T) {
	if got := defaultSetupParams().TestURL; !strings.HasPrefix(got, "https://") {
		t.Fatalf("defaultSetupParams().TestURL = %q, want https:// URL", got)
	}
	if got := constantDefaultTestURL(); !strings.HasPrefix(got, "https://") {
		t.Fatalf("constantDefaultTestURL() = %q, want https:// URL", got)
	}
}

func TestHandleFastAsyncTestDelayUsesProxyURLTestAndRecordsHealth(t *testing.T) {
	var hitCount atomic.Int32
	srv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		hitCount.Add(1)
		time.Sleep(5 * time.Millisecond)
		w.WriteHeader(http.StatusNoContent)
	}))
	defer srv.Close()

	proxy := adapter.NewProxy(outbound.NewDirect())

	prevProxies := tunnel.AllProxies()
	nextProxies := make(map[string]C.Proxy, len(prevProxies)+1)
	for k, v := range prevProxies {
		nextProxies[k] = v
	}
	nextProxies[proxy.Name()] = proxy
	tunnel.UpdateProxies(nextProxies, tunnel.Providers())
	defer tunnel.UpdateProxies(prevProxies, tunnel.Providers())

	var hookCalled atomic.Bool
	prevHook := adapter.UrlTestHook
	adapter.UrlTestHook = func(url string, name string, delay uint16, timedOut bool) {
		if name == proxy.Name() && url == srv.URL && !timedOut {
			hookCalled.Store(true)
		}
	}
	defer func() {
		adapter.UrlTestHook = prevHook
	}()

	params, _ := json.Marshal(TestDelayParams{
		ProxyName: proxy.Name(),
		TestUrl:   srv.URL,
		Timeout:   2000,
	})

	done := make(chan string, 1)
	handleFastAsyncTestDelay(string(params), func(res string) {
		done <- res
	})

	select {
	case raw := <-done:
		var delay Delay
		if err := json.Unmarshal([]byte(raw), &delay); err != nil {
			t.Fatalf("unmarshal delay result %q: %v", raw, err)
		}
		if delay.Name != proxy.Name() || delay.Url != srv.URL {
			t.Fatalf("unexpected delay metadata: %+v", delay)
		}
		if delay.Value <= 0 {
			t.Fatalf("expected positive delay, got %d", delay.Value)
		}
		if !hookCalled.Load() {
			t.Fatalf("expected Mihomo UrlTestHook to be invoked")
		}
		if !proxy.AliveForTestUrl(srv.URL) {
			t.Fatalf("expected proxy.AliveForTestUrl(%q) to be true", srv.URL)
		}
		if hitCount.Load() == 0 {
			t.Fatalf("expected test server to receive probe request")
		}
	case <-time.After(3 * time.Second):
		t.Fatalf("timed out waiting for handleFastAsyncTestDelay")
	}
}
