package main

import (
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"regexp"
	"sort"
	"strconv"
	"strings"

	"github.com/metacubex/mihomo/listener/inbound"
	"github.com/metacubex/mihomo/tunnel"
)

const (
	maxAppFlowListeners = 64
	maxTargetProxyBytes = 256
)

var (
	appFlowSessionIDPattern = regexp.MustCompile(`^[a-zA-Z0-9._-]{1,64}$`)

	errAppFlowCoreInactive   = errors.New("core not initialized or profile not loaded")
	errAppFlowInvalidRequest = errors.New("invalid appflow listener request")
	errAppFlowTargetMissing  = errors.New("selected target proxy does not exist in active config")
	errAppFlowLimitReached   = errors.New("maximum concurrent appflow listeners reached")
)

type openAppFlowListenerRequest struct {
	SessionID   string `json:"sessionId"`
	TargetProxy string `json:"targetProxy"`
}

type closeAppFlowListenerRequest struct {
	SessionID string `json:"sessionId"`
	All       bool   `json:"all"`
}

type AppFlowListenerGrant struct {
	SessionID   string `json:"sessionId"`
	TargetProxy string `json:"targetProxy"`
	ListenAddr  string `json:"listenAddr"`
	PortV4      int    `json:"portV4"`
	PortV6      int    `json:"portV6"`
	Username    string `json:"username"`
	Password    string `json:"password"`
	ConfigEpoch uint64 `json:"configEpoch"`
}

type AppFlowListenerStatus struct {
	SessionID     string `json:"sessionId"`
	TargetProxy   string `json:"targetProxy"`
	PortV4        int    `json:"portV4"`
	PortV6        int    `json:"portV6"`
	Active        bool   `json:"active"`
	InvalidReason string `json:"invalidReason,omitempty"`
}

type AppFlowListenersSnapshot struct {
	CoreActive  bool                    `json:"coreActive"`
	ConfigEpoch uint64                  `json:"configEpoch"`
	Listeners   []AppFlowListenerStatus `json:"listeners"`
}

type activeAppFlowEntry struct {
	sessionID   string
	targetProxy string
	portV4      int
	portV6      int
	listenerV4  *inbound.Socks
	listenerV6  *inbound.Socks
}

type appFlowListenerManager struct {
	configEpoch uint64
	active      map[string]*activeAppFlowEntry
	invalidated map[string]AppFlowListenerStatus
}

var appFlowListeners = &appFlowListenerManager{
	active:      map[string]*activeAppFlowEntry{},
	invalidated: map[string]AppFlowListenerStatus{},
}

func generateAppFlowSecret(byteLen int) (string, error) {
	buf := make([]byte, byteLen)
	if _, err := rand.Read(buf); err != nil {
		return "", err
	}
	return hex.EncodeToString(buf), nil
}

func parseLoopbackBoundPort(rawAddr string, expectedHost string) (int, error) {
	host, portStr, err := net.SplitHostPort(rawAddr)
	if err != nil {
		return 0, err
	}
	parsedIP := net.ParseIP(host)
	expectedIP := net.ParseIP(expectedHost)
	if parsedIP == nil || expectedIP == nil || !parsedIP.Equal(expectedIP) || !parsedIP.IsLoopback() {
		return 0, fmt.Errorf("non-loopback bind address %q", host)
	}
	port, err := strconv.Atoi(portStr)
	if err != nil || port <= 0 || port > 65535 {
		return 0, fmt.Errorf("invalid bound port %q", portStr)
	}
	return port, nil
}

func (m *appFlowListenerManager) closeEntry(entry *activeAppFlowEntry) {
	if entry == nil {
		return
	}
	if entry.listenerV4 != nil {
		_ = entry.listenerV4.Close()
		entry.listenerV4 = nil
	}
	if entry.listenerV6 != nil {
		_ = entry.listenerV6.Close()
		entry.listenerV6 = nil
	}
}

func (m *appFlowListenerManager) resetAllLocked() {
	for id, entry := range m.active {
		m.closeEntry(entry)
		delete(m.active, id)
	}
	m.invalidated = map[string]AppFlowListenerStatus{}
	m.configEpoch++
}

func (m *appFlowListenerManager) reconcileAfterConfigReloadLocked() {
	m.configEpoch++
	proxies := tunnel.AllProxies()
	for id, entry := range m.active {
		if _, ok := proxies[entry.targetProxy]; ok {
			continue
		}
		// Selected target was removed in the reloaded profile: close private
		// listener immediately so hooked connections fail closed.
		m.closeEntry(entry)
		delete(m.active, id)
		m.invalidated[id] = AppFlowListenerStatus{
			SessionID:     id,
			TargetProxy:   entry.targetProxy,
			PortV4:        0,
			PortV6:        0,
			Active:        false,
			InvalidReason: "target_missing",
		}
	}
}

func decodeAppFlowActionPayload(raw any, out any) error {
	switch v := raw.(type) {
	case string:
		return json.Unmarshal([]byte(v), out)
	case []byte:
		return json.Unmarshal(v, out)
	default:
		buf, err := json.Marshal(raw)
		if err != nil {
			return err
		}
		return json.Unmarshal(buf, out)
	}
}

func reserveDualLoopbackPort(host string) (int, error) {
	for i := 0; i < 16; i++ {
		tcpLn, err := net.Listen("tcp", net.JoinHostPort(host, "0"))
		if err != nil {
			return 0, err
		}
		tcpAddr, ok := tcpLn.Addr().(*net.TCPAddr)
		if !ok || tcpAddr.Port <= 0 {
			_ = tcpLn.Close()
			continue
		}
		port := tcpAddr.Port
		udpConn, err := net.ListenPacket("udp", net.JoinHostPort(host, strconv.Itoa(port)))
		_ = tcpLn.Close()
		if err != nil {
			continue
		}
		_ = udpConn.Close()
		return port, nil
	}
	return 0, fmt.Errorf("failed to reserve free loopback tcp+udp port on %s", host)
}

func openLoopbackSocksListener(name string, host string, targetProxy string, users inbound.AuthUsers) (*inbound.Socks, int, error) {
	var lastErr error
	for attempt := 0; attempt < 6; attempt++ {
		candPort, err := reserveDualLoopbackPort(host)
		if err != nil {
			lastErr = err
			continue
		}
		opt := &inbound.SocksOption{
			BaseOption: inbound.BaseOption{
				NameStr:      name,
				Listen:       host,
				Port:         strconv.Itoa(candPort),
				SpecialProxy: targetProxy,
			},
			Users: users,
			UDP:   true,
		}
		l, err := inbound.NewSocks(opt)
		if err != nil {
			lastErr = err
			continue
		}
		if err := l.Listen(tunnel.Tunnel); err != nil {
			_ = l.Close()
			lastErr = err
			continue
		}
		boundPort, err := parseLoopbackBoundPort(l.Address(), host)
		if err != nil {
			_ = l.Close()
			lastErr = err
			continue
		}
		return l, boundPort, nil
	}
	if lastErr == nil {
		lastErr = fmt.Errorf("unable to open loopback socks listener on %s", host)
	}
	return nil, 0, lastErr
}

// handleOpenAppFlowListener validates the target against active Mihomo proxies
// and binds a private loopback-only SOCKS5 inbound (TCP + UDP ASSOCIATE) with
// random credentials.
func handleOpenAppFlowListener(rawData any) (*AppFlowListenerGrant, error) {
	var req openAppFlowListenerRequest
	if err := decodeAppFlowActionPayload(rawData, &req); err != nil {
		return nil, errAppFlowInvalidRequest
	}
	req.SessionID = strings.TrimSpace(req.SessionID)
	req.TargetProxy = strings.TrimSpace(req.TargetProxy)

	if !appFlowSessionIDPattern.MatchString(req.SessionID) ||
		req.TargetProxy == "" ||
		len(req.TargetProxy) > maxTargetProxyBytes {
		return nil, errAppFlowInvalidRequest
	}

	runLock.Lock()
	defer runLock.Unlock()

	if !isInit || currentConfig == nil {
		return nil, errAppFlowCoreInactive
	}

	proxies := tunnel.AllProxies()
	if _, ok := proxies[req.TargetProxy]; !ok {
		return nil, errAppFlowTargetMissing
	}

	if _, replacing := appFlowListeners.active[req.SessionID]; !replacing &&
		len(appFlowListeners.active) >= maxAppFlowListeners {
		return nil, errAppFlowLimitReached
	}

	username, err := generateAppFlowSecret(16)
	if err != nil {
		return nil, err
	}
	password, err := generateAppFlowSecret(16)
	if err != nil {
		return nil, err
	}

	users := inbound.AuthUsers{
		{
			Username: username,
			Password: password,
		},
	}

	// Required IPv4 loopback-only SOCKS5 listener (TCP + UDP ASSOCIATE on the
	// same loopback port) bound directly to SpecialProxy.
	l4, portV4, err := openLoopbackSocksListener(
		"qc-appflow-"+req.SessionID+"-v4",
		"127.0.0.1",
		req.TargetProxy,
		users,
	)
	if err != nil {
		return nil, err
	}

	// Best-effort IPv6 loopback listener so pure AF_INET6 TCP/UDP sockets can
	// route over [::1] without failing address-family checks.
	var l6 *inbound.Socks
	portV6 := 0
	if candV6, p6, err6 := openLoopbackSocksListener(
		"qc-appflow-"+req.SessionID+"-v6",
		"::1",
		req.TargetProxy,
		users,
	); err6 == nil {
		l6 = candV6
		portV6 = p6
	}

	// Close any previous listener under the same session ID now that new bind succeeded.
	if prev, ok := appFlowListeners.active[req.SessionID]; ok {
		appFlowListeners.closeEntry(prev)
	}
	delete(appFlowListeners.invalidated, req.SessionID)

	appFlowListeners.active[req.SessionID] = &activeAppFlowEntry{
		sessionID:   req.SessionID,
		targetProxy: req.TargetProxy,
		portV4:      portV4,
		portV6:      portV6,
		listenerV4:  l4,
		listenerV6:  l6,
	}

	return &AppFlowListenerGrant{
		SessionID:   req.SessionID,
		TargetProxy: req.TargetProxy,
		ListenAddr:  "127.0.0.1",
		PortV4:      portV4,
		PortV6:      portV6,
		Username:    username,
		Password:    password,
		ConfigEpoch: appFlowListeners.configEpoch,
	}, nil
}

func handleCloseAppFlowListener(rawData any) (bool, error) {
	var req closeAppFlowListenerRequest
	if err := decodeAppFlowActionPayload(rawData, &req); err != nil {
		return false, errAppFlowInvalidRequest
	}
	req.SessionID = strings.TrimSpace(req.SessionID)

	runLock.Lock()
	defer runLock.Unlock()

	if req.All {
		for id, entry := range appFlowListeners.active {
			appFlowListeners.closeEntry(entry)
			delete(appFlowListeners.active, id)
		}
		appFlowListeners.invalidated = map[string]AppFlowListenerStatus{}
		return true, nil
	}

	if !appFlowSessionIDPattern.MatchString(req.SessionID) {
		return false, errAppFlowInvalidRequest
	}

	delete(appFlowListeners.invalidated, req.SessionID)
	entry, ok := appFlowListeners.active[req.SessionID]
	if !ok {
		return false, nil
	}
	appFlowListeners.closeEntry(entry)
	delete(appFlowListeners.active, req.SessionID)
	return true, nil
}

func handleGetAppFlowListeners() *AppFlowListenersSnapshot {
	runLock.Lock()
	defer runLock.Unlock()

	list := make([]AppFlowListenerStatus, 0, len(appFlowListeners.active)+len(appFlowListeners.invalidated))
	for _, entry := range appFlowListeners.active {
		list = append(list, AppFlowListenerStatus{
			SessionID:   entry.sessionID,
			TargetProxy: entry.targetProxy,
			PortV4:      entry.portV4,
			PortV6:      entry.portV6,
			Active:      true,
		})
	}
	for _, inv := range appFlowListeners.invalidated {
		list = append(list, inv)
	}
	sort.Slice(list, func(i, j int) bool {
		return list[i].SessionID < list[j].SessionID
	})

	return &AppFlowListenersSnapshot{
		CoreActive:  isInit && currentConfig != nil,
		ConfigEpoch: appFlowListeners.configEpoch,
		Listeners:   list,
	}
}
