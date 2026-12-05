package main

import (
	"fmt"
	"net"
	"testing"
	"time"

	"github.com/metacubex/mihomo/adapter"
	"github.com/metacubex/mihomo/adapter/outbound"
	"github.com/metacubex/mihomo/config"
	"github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
)

func setupAppFlowTestCore(t *testing.T, proxies map[string]constant.Proxy) {
	t.Helper()
	runLock.Lock()
	prevInit := isInit
	prevCfg := currentConfig
	prevProxies := tunnel.AllProxies()
	appFlowListeners.resetAllLocked()
	isInit = true
	currentConfig = &config.Config{}
	tunnel.UpdateProxies(proxies, nil)
	runLock.Unlock()

	t.Cleanup(func() {
		runLock.Lock()
		appFlowListeners.resetAllLocked()
		isInit = prevInit
		currentConfig = prevCfg
		if prevProxies != nil {
			tunnel.UpdateProxies(prevProxies, nil)
		}
		runLock.Unlock()
	})
}

func testSocks5AuthHandshake(t *testing.T, port int, user, pass string) (bool, error) {
	t.Helper()
	conn, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", port), 2*time.Second)
	if err != nil {
		return false, err
	}
	defer conn.Close()
	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))

	if _, err := conn.Write([]byte{0x05, 0x01, 0x02}); err != nil {
		return false, err
	}
	choice := make([]byte, 2)
	if _, err := conn.Read(choice); err != nil {
		return false, err
	}
	if choice[0] != 0x05 || choice[1] != 0x02 {
		return false, nil
	}

	pkt := make([]byte, 0, 3+len(user)+len(pass))
	pkt = append(pkt, 0x01, byte(len(user)))
	pkt = append(pkt, []byte(user)...)
	pkt = append(pkt, byte(len(pass)))
	pkt = append(pkt, []byte(pass)...)
	if _, err := conn.Write(pkt); err != nil {
		return false, err
	}
	reply := make([]byte, 2)
	if _, err := conn.Read(reply); err != nil {
		return false, err
	}
	return reply[1] == 0x00, nil
}

func testSocks5UdpAssociateHandshake(t *testing.T, port int, user, pass string) (int, error) {
	t.Helper()
	conn, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", port), 2*time.Second)
	if err != nil {
		return 0, err
	}
	defer conn.Close()
	_ = conn.SetDeadline(time.Now().Add(2 * time.Second))

	if _, err := conn.Write([]byte{0x05, 0x01, 0x02}); err != nil {
		return 0, err
	}
	choice := make([]byte, 2)
	if _, err := conn.Read(choice); err != nil || choice[0] != 0x05 || choice[1] != 0x02 {
		return 0, fmt.Errorf("unexpected method choice: %x err=%v", choice, err)
	}
	pkt := make([]byte, 0, 3+len(user)+len(pass))
	pkt = append(pkt, 0x01, byte(len(user)))
	pkt = append(pkt, []byte(user)...)
	pkt = append(pkt, byte(len(pass)))
	pkt = append(pkt, []byte(pass)...)
	if _, err := conn.Write(pkt); err != nil {
		return 0, err
	}
	authReply := make([]byte, 2)
	if _, err := conn.Read(authReply); err != nil || authReply[1] != 0x00 {
		return 0, fmt.Errorf("auth failed: %x err=%v", authReply, err)
	}
	// CMD=0x03 (UDP ASSOCIATE) with 0.0.0.0:0
	udpReq := []byte{0x05, 0x03, 0x00, 0x01, 0, 0, 0, 0, 0, 0}
	if _, err := conn.Write(udpReq); err != nil {
		return 0, err
	}
	resp := make([]byte, 10)
	if _, err := conn.Read(resp); err != nil {
		return 0, err
	}
	if resp[0] != 0x05 || resp[1] != 0x00 || resp[3] != 0x01 {
		return 0, fmt.Errorf("unexpected UDP ASSOCIATE reply: %x", resp)
	}
	bndPort := int(resp[8])<<8 | int(resp[9])
	return bndPort, nil
}

func TestAppFlowListenersMultiSessionAuthAndReload(t *testing.T) {
	directProxy := adapter.NewProxy(outbound.NewDirect())
	rejectProxy := adapter.NewProxy(outbound.NewReject())
	setupAppFlowTestCore(t, map[string]constant.Proxy{
		"DIRECT": directProxy,
		"REJECT": rejectProxy,
		"HK-01":  directProxy,
	})

	// 1. Rejects unknown target proxy.
	if _, err := handleOpenAppFlowListener(map[string]any{
		"sessionId":   "sess-missing",
		"targetProxy": "NO-SUCH-NODE",
	}); err != errAppFlowTargetMissing {
		t.Fatalf("expected errAppFlowTargetMissing, got %v", err)
	}

	// 2. Opens two independent concurrent loopback listeners.
	grantA, err := handleOpenAppFlowListener(map[string]any{
		"sessionId":   "sess-app-a",
		"targetProxy": "DIRECT",
	})
	if err != nil {
		t.Fatalf("open listener A failed: %v", err)
	}
	if grantA.ListenAddr != "127.0.0.1" || grantA.PortV4 <= 0 {
		t.Fatalf("unexpected loopback bind for A: %+v", grantA)
	}

	grantB, err := handleOpenAppFlowListener(map[string]any{
		"sessionId":   "sess-app-b",
		"targetProxy": "HK-01",
	})
	if err != nil {
		t.Fatalf("open listener B failed: %v", err)
	}
	if grantB.PortV4 == grantA.PortV4 {
		t.Fatalf("expected distinct ephemeral loopback ports, both got %d", grantA.PortV4)
	}

	// 3. Enforces per-session random SOCKS5 credentials.
	if ok, err := testSocks5AuthHandshake(t, grantA.PortV4, "wrong", "creds"); err != nil || ok {
		t.Fatalf("expected wrong creds rejected, ok=%v err=%v", ok, err)
	}
	if ok, err := testSocks5AuthHandshake(t, grantA.PortV4, grantA.Username, grantA.Password); err != nil || !ok {
		t.Fatalf("expected valid creds accepted, ok=%v err=%v", ok, err)
	}
	if bndPort, err := testSocks5UdpAssociateHandshake(t, grantA.PortV4, grantA.Username, grantA.Password); err != nil || bndPort != grantA.PortV4 {
		t.Fatalf("expected SOCKS5 UDP ASSOCIATE bound on %d, got bndPort=%d err=%v", grantA.PortV4, bndPort, err)
	}

	// 4. Reload removing HK-01 invalidates & closes sess-app-b while keeping sess-app-a active.
	runLock.Lock()
	tunnel.UpdateProxies(map[string]constant.Proxy{
		"DIRECT": directProxy,
		"REJECT": rejectProxy,
	}, nil)
	appFlowListeners.reconcileAfterConfigReloadLocked()
	runLock.Unlock()

	snap := handleGetAppFlowListeners()
	if !snap.CoreActive {
		t.Fatalf("expected coreActive=true")
	}
	byID := map[string]AppFlowListenerStatus{}
	for _, item := range snap.Listeners {
		byID[item.SessionID] = item
	}
	if !byID["sess-app-a"].Active {
		t.Fatalf("expected sess-app-a to remain active: %+v", byID["sess-app-a"])
	}
	if byID["sess-app-b"].Active || byID["sess-app-b"].InvalidReason != "target_missing" {
		t.Fatalf("expected sess-app-b invalidated with target_missing: %+v", byID["sess-app-b"])
	}

	// 5. Closing sess-app-a cleanly releases it.
	closed, err := handleCloseAppFlowListener(map[string]any{"sessionId": "sess-app-a"})
	if err != nil || !closed {
		t.Fatalf("expected sess-app-a closed, closed=%v err=%v", closed, err)
	}
}
