package main

import (
	"net/netip"
	"sync"
	"testing"

	"github.com/metacubex/mihomo/config"
	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
)

func TestExtractMacAppBundlePrefix(t *testing.T) {
	cases := []struct {
		in   string
		want string
	}{
		{"/Applications/Google Chrome.app", "/Applications/Google Chrome.app/"},
		{"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "/Applications/Google Chrome.app/"},
		{"/Applications/Cursor.app/Contents/Frameworks/Cursor Helper (Renderer).app/Contents/MacOS/Cursor Helper", "/Applications/Cursor.app/"},
		{"/opt/homebrew/bin/curl", ""},
		{"", ""},
	}
	for _, tc := range cases {
		got := extractMacAppBundlePrefix(tc.in)
		if got != tc.want {
			t.Fatalf("extractMacAppBundlePrefix(%q) = %q, want %q", tc.in, got, tc.want)
		}
	}
}

func TestAppFlowProcessRouterBundleAndAncestryMatching(t *testing.T) {
	prevResolver := appFlowAncestryResolver
	defer func() {
		appFlowAncestryResolver = prevResolver
		appFlowRules.resetLocked()
	}()

	// Install deterministic ancestry lookup: curl spawned by Warp.app.
	appFlowAncestryResolver = func(network string, srcIP netip.Addr, srcPort int) []string {
		if srcPort == 54321 {
			return []string{
				"/opt/homebrew/bin/curl",
				"/bin/zsh",
				"/Applications/Warp.app/Contents/MacOS/stable",
			}
		}
		return nil
	}

	mgr := &appFlowRuleManager{
		specs: []AppFlowRuleSpec{
			{
				SessionID:       "sess-cursor",
				AppName:         "Cursor",
				BundlePath:      "/Applications/Cursor.app",
				ExecutablePath:  "/Applications/Cursor.app/Contents/MacOS/Cursor",
				TargetProxy:     "JP-Tokyo",
				IncludeChildren: true,
				Enabled:         true,
			},
			{
				SessionID:       "sess-warp",
				AppName:         "Warp",
				BundlePath:      "/Applications/Warp.app",
				ExecutablePath:  "/Applications/Warp.app/Contents/MacOS/stable",
				TargetProxy:     "US-West",
				IncludeChildren: true,
				Enabled:         true,
			},
			{
				SessionID:       "sess-missing",
				AppName:         "Broken",
				BundlePath:      "/Applications/Broken.app",
				ExecutablePath:  "/Applications/Broken.app/Contents/MacOS/Broken",
				TargetProxy:     "DeletedNode",
				IncludeChildren: true,
				Enabled:         true,
			},
		},
	}

	proxies := map[string]C.Proxy{
		"JP-Tokyo": nil,
		"US-West":  nil,
	}
	mgr.rebuildLocked(proxies)

	router := &appFlowProcessRouter{manager: mgr}

	// 1. Bundle helper process match (Electron renderer inside Cursor.app).
	mdCursor := &C.Metadata{
		NetWork:     C.TCP,
		ProcessPath: "/Applications/Cursor.app/Contents/Frameworks/Cursor Helper (Renderer).app/Contents/MacOS/Cursor Helper (Renderer)",
	}
	matched, adapter := router.Match(mdCursor, C.RuleMatchHelper{})
	if !matched || adapter != "JP-Tokyo" {
		t.Fatalf("expected Cursor helper to match JP-Tokyo, got matched=%v adapter=%q", matched, adapter)
	}

	// 2. Child CLI process spawned by Warp.app (PPID ancestry inheritance).
	mdCurl := &C.Metadata{
		NetWork:     C.UDP,
		SrcIP:       netip.MustParseAddr("127.0.0.1"),
		SrcPort:     54321,
		ProcessPath: "/opt/homebrew/bin/curl",
	}
	matched, adapter = router.Match(mdCurl, C.RuleMatchHelper{})
	if !matched || adapter != "US-West" {
		t.Fatalf("expected curl child of Warp.app to match US-West, got matched=%v adapter=%q", matched, adapter)
	}

	// 3. Unrelated process must fall through.
	mdSafari := &C.Metadata{
		NetWork:     C.TCP,
		SrcIP:       netip.MustParseAddr("127.0.0.1"),
		SrcPort:     55555,
		ProcessPath: "/Applications/Safari.app/Contents/MacOS/Safari",
	}
	if m, _ := router.Match(mdSafari, C.RuleMatchHelper{}); m {
		t.Fatalf("expected unrelated Safari process not to match")
	}

	// 4. Verify live counters & target_missing status.
	snap := mgr.snapshot(true)
	byID := map[string]AppFlowRuleStatus{}
	for _, r := range snap.Rules {
		byID[r.SessionID] = r
	}
	if byID["sess-cursor"].MatchedTcpCount != 1 {
		t.Fatalf("expected sess-cursor tcp count 1, got %d", byID["sess-cursor"].MatchedTcpCount)
	}
	if byID["sess-warp"].MatchedUdpCount != 1 {
		t.Fatalf("expected sess-warp udp count 1, got %d", byID["sess-warp"].MatchedUdpCount)
	}
	if byID["sess-missing"].Active || byID["sess-missing"].InvalidReason != "target_missing" {
		t.Fatalf("expected sess-missing to be invalidated with target_missing, got %+v", byID["sess-missing"])
	}
}

func TestAppFlowRouterConcurrentMatchAndRebuild(t *testing.T) {
	mgr := &appFlowRuleManager{}
	router := &appFlowProcessRouter{manager: mgr}
	proxies := map[string]C.Proxy{"DIRECT": nil}

	var wg sync.WaitGroup
	wg.Add(2)
	go func() {
		defer wg.Done()
		for i := 0; i < 200; i++ {
			mgr.mu.Lock()
			mgr.specs = []AppFlowRuleSpec{{
				SessionID:      "sess-conc",
				BundlePath:     "/Applications/Telegram.app",
				ExecutablePath: "/Applications/Telegram.app/Contents/MacOS/Telegram",
				TargetProxy:    "DIRECT",
				Enabled:        i%2 == 0,
			}}
			mgr.mu.Unlock()
			mgr.rebuildLocked(proxies)
		}
	}()
	go func() {
		defer wg.Done()
		md := &C.Metadata{
			NetWork:     C.TCP,
			ProcessPath: "/Applications/Telegram.app/Contents/MacOS/Telegram",
		}
		for i := 0; i < 500; i++ {
			_, _ = router.Match(md, C.RuleMatchHelper{})
		}
	}()
	wg.Wait()
}

// Keep unused imports checked cleanly.
var (
	_ = config.Config{}
	_ = tunnel.Rules
)
