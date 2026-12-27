package main

import (
	"errors"
	"net/netip"
	"path"
	"path/filepath"
	"runtime"
	"sort"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	C "github.com/metacubex/mihomo/constant"
	"github.com/metacubex/mihomo/tunnel"
)

const (
	maxAppFlowRules       = 128
	maxAppFlowPathBytes   = 1024
	appFlowRouterPayload  = "QuanClash.AppFlow"
)

var (
	errAppFlowRulesLimitReached = errors.New("maximum appflow rules reached")

	// Injectable hook for deterministic unit tests across platforms.
	appFlowAncestryResolver = resolveSocketProcessAncestry
)

// AppFlowRuleSpec describes a single per-application dynamic routing rule
// evaluated at highest priority inside the Mihomo tunnel (primarily for macOS
// TUN/utun AppFlow with .app bundle prefix + child-process ancestry inheritance).
type AppFlowRuleSpec struct {
	SessionID       string `json:"sessionId"`
	AppName         string `json:"appName,omitempty"`
	BundlePath      string `json:"bundlePath,omitempty"`
	ExecutablePath  string `json:"executablePath"`
	TargetProxy     string `json:"targetProxy"`
	IncludeChildren bool   `json:"includeChildren"`
	Enabled         bool   `json:"enabled"`
}

type setAppFlowRulesRequest struct {
	Rules []AppFlowRuleSpec `json:"rules"`
}

type AppFlowRuleStatus struct {
	SessionID          string `json:"sessionId"`
	AppName            string `json:"appName,omitempty"`
	BundlePath         string `json:"bundlePath,omitempty"`
	ExecutablePath     string `json:"executablePath"`
	TargetProxy        string `json:"targetProxy"`
	IncludeChildren    bool   `json:"includeChildren"`
	Enabled            bool   `json:"enabled"`
	Active             bool   `json:"active"`
	InvalidReason      string `json:"invalidReason,omitempty"`
	MatchedTcpCount    int64  `json:"matchedTcpCount"`
	MatchedUdpCount    int64  `json:"matchedUdpCount"`
	LastMatchedUnixMs  int64  `json:"lastMatchedUnixMs"`
	LastMatchedProcess string `json:"lastMatchedProcess,omitempty"`
}

type AppFlowRulesSnapshot struct {
	CoreActive  bool                `json:"coreActive"`
	ConfigEpoch uint64              `json:"configEpoch"`
	Rules       []AppFlowRuleStatus `json:"rules"`
}

type appFlowRuleStats struct {
	tcpCount           atomic.Int64
	udpCount           atomic.Int64
	lastMatchedUnixMs  atomic.Int64
	lastMatchedProcess atomic.Value // stores string
}

func (s *appFlowRuleStats) record(network C.NetWork, matchedPath string) {
	if network == C.UDP {
		s.udpCount.Add(1)
	} else {
		s.tcpCount.Add(1)
	}
	s.lastMatchedUnixMs.Store(time.Now().UnixMilli())
	if matchedPath != "" {
		s.lastMatchedProcess.Store(filepath.Base(matchedPath))
	}
}

func (s *appFlowRuleStats) lastProcess() string {
	v, _ := s.lastMatchedProcess.Load().(string)
	return v
}

type compiledAppFlowEntry struct {
	spec           AppFlowRuleSpec
	exactPath      string // normalized canonical executable path
	bundlePrefix   string // normalized "/Applications/Foo.app/" prefix if applicable
	active         bool
	invalidReason  string
	stats          *appFlowRuleStats
}

type compiledAppFlowTable struct {
	entries         []*compiledAppFlowEntry
	byExactPath     map[string]*compiledAppFlowEntry
	bundleEntries   []*compiledAppFlowEntry
	hasChildRules   bool
}

type appFlowRuleManager struct {
	mu          sync.RWMutex
	configEpoch uint64
	specs       []AppFlowRuleSpec
	entries     []*compiledAppFlowEntry
	activeTable atomic.Pointer[compiledAppFlowTable]
}

var appFlowRules = &appFlowRuleManager{}

// appFlowProcessRouter is a single high-priority constant.Rule prepended to
// tunnel.Rules() so macOS AppFlow changes apply atomically in <1ms without
// reloading config.yaml or dropping existing connections.
type appFlowProcessRouter struct {
	manager *appFlowRuleManager
}

var globalAppFlowRouter C.Rule = &appFlowProcessRouter{manager: appFlowRules}

func (r *appFlowProcessRouter) RuleType() C.RuleType {
	return C.ProcessPath
}

func (r *appFlowProcessRouter) Adapter() string {
	return ""
}

func (r *appFlowProcessRouter) Payload() string {
	return appFlowRouterPayload
}

func (r *appFlowProcessRouter) ProviderNames() []string {
	return nil
}

func (r *appFlowProcessRouter) Match(metadata *C.Metadata, helper C.RuleMatchHelper) (bool, string) {
	table := r.manager.activeTable.Load()
	if table == nil || len(table.entries) == 0 {
		return false, ""
	}
	if metadata == nil || metadata.SpecialProxy != "" {
		return false, ""
	}

	if helper.FindProcess != nil && metadata.ProcessPath == "" {
		helper.FindProcess()
	}

	if metadata.ProcessPath != "" {
		if entry := table.matchPath(metadata.ProcessPath); entry != nil {
			entry.stats.record(metadata.NetWork, metadata.ProcessPath)
			return true, entry.spec.TargetProxy
		}
	}

	if table.hasChildRules || metadata.ProcessPath == "" {
		ancestors := appFlowAncestryResolver(metadata.NetWork.String(), metadata.SrcIP, int(metadata.SrcPort))
		for i, candidate := range ancestors {
			if candidate == "" {
				continue
			}
			// Index 0 is the leaf process itself; deeper indices require IncludeChildren.
			if entry := table.matchPathWithDepth(candidate, i > 0); entry != nil {
				if metadata.ProcessPath == "" && i == 0 {
					metadata.ProcessPath = candidate
					metadata.Process = filepath.Base(candidate)
				}
				entry.stats.record(metadata.NetWork, candidate)
				return true, entry.spec.TargetProxy
			}
		}
	}

	return false, ""
}

func (t *compiledAppFlowTable) matchPath(rawPath string) *compiledAppFlowEntry {
	return t.matchPathWithDepth(rawPath, false)
}

func (t *compiledAppFlowTable) matchPathWithDepth(rawPath string, isAncestor bool) *compiledAppFlowEntry {
	norm := normalizeAppFlowRulePath(rawPath)
	if norm == "" {
		return nil
	}
	if entry, ok := t.byExactPath[norm]; ok {
		if !isAncestor || entry.spec.IncludeChildren {
			return entry
		}
	}
	for _, entry := range t.bundleEntries {
		if isAncestor && !entry.spec.IncludeChildren {
			continue
		}
		if strings.HasPrefix(norm, entry.bundlePrefix) || norm == strings.TrimSuffix(entry.bundlePrefix, "/") {
			return entry
		}
	}
	return nil
}

func normalizeAppFlowRulePath(raw string) string {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return ""
	}
	if strings.HasPrefix(trimmed, "/") {
		return path.Clean(trimmed)
	}
	cleaned := filepath.Clean(trimmed)
	if runtime.GOOS == "windows" {
		return strings.ToLower(cleaned)
	}
	return cleaned
}

// extractMacAppBundlePrefix extracts the canonical "/.../Foo.app/" prefix from
// either a .app bundle path or an executable inside a .app bundle.
func extractMacAppBundlePrefix(raw string) string {
	norm := normalizeAppFlowRulePath(raw)
	if norm == "" {
		return ""
	}
	lower := strings.ToLower(norm)
	if strings.HasSuffix(lower, ".app") {
		return norm + "/"
	}
	if idx := strings.Index(lower, ".app/"); idx >= 0 {
		return norm[:idx+len(".app/")]
	}
	return ""
}

func (m *appFlowRuleManager) resetLocked() {
	m.mu.Lock()
	m.specs = nil
	m.entries = nil
	m.configEpoch++
	m.activeTable.Store(nil)
	m.mu.Unlock()
}

func (m *appFlowRuleManager) rebuildLocked(proxies map[string]C.Proxy) {
	m.mu.Lock()
	defer m.mu.Unlock()

	prevStats := make(map[string]*appFlowRuleStats, len(m.entries))
	for _, e := range m.entries {
		prevStats[e.spec.SessionID] = e.stats
	}

	nextEntries := make([]*compiledAppFlowEntry, 0, len(m.specs))
	activeEntries := make([]*compiledAppFlowEntry, 0, len(m.specs))
	byExact := make(map[string]*compiledAppFlowEntry, len(m.specs))
	bundles := make([]*compiledAppFlowEntry, 0, len(m.specs))
	hasChildRules := false

	for _, spec := range m.specs {
		stats := prevStats[spec.SessionID]
		if stats == nil {
			stats = &appFlowRuleStats{}
		}
		exact := normalizeAppFlowRulePath(spec.ExecutablePath)
		bundle := extractMacAppBundlePrefix(spec.BundlePath)
		if bundle == "" {
			bundle = extractMacAppBundlePrefix(spec.ExecutablePath)
		}

		entry := &compiledAppFlowEntry{
			spec:         spec,
			exactPath:    exact,
			bundlePrefix: bundle,
			stats:        stats,
		}

		if spec.Enabled {
			if _, ok := proxies[spec.TargetProxy]; ok {
				entry.active = true
				activeEntries = append(activeEntries, entry)
				if exact != "" {
					if _, exists := byExact[exact]; !exists {
						byExact[exact] = entry
					}
					if resolved, err := filepath.EvalSymlinks(exact); err == nil {
						resolvedNorm := normalizeAppFlowRulePath(resolved)
						if resolvedNorm != "" && resolvedNorm != exact {
							if _, exists := byExact[resolvedNorm]; !exists {
								byExact[resolvedNorm] = entry
							}
						}
					}
				}
				if bundle != "" {
					bundles = append(bundles, entry)
					if resolved, err := filepath.EvalSymlinks(strings.TrimSuffix(bundle, "/")); err == nil {
						resolvedBundle := extractMacAppBundlePrefix(resolved)
						if resolvedBundle != "" && resolvedBundle != bundle {
							bundles = append(bundles, &compiledAppFlowEntry{
								spec:         spec,
								exactPath:    exact,
								bundlePrefix: resolvedBundle,
								active:       true,
								stats:        stats,
							})
						}
					}
				}
				if spec.IncludeChildren {
					hasChildRules = true
				}
			} else {
				entry.active = false
				entry.invalidReason = "target_missing"
			}
		}

		nextEntries = append(nextEntries, entry)
	}

	m.entries = nextEntries
	if len(activeEntries) == 0 {
		m.activeTable.Store(nil)
	} else {
		m.activeTable.Store(&compiledAppFlowTable{
			entries:       activeEntries,
			byExactPath:   byExact,
			bundleEntries: bundles,
			hasChildRules: hasChildRules,
		})
	}
}

func (m *appFlowRuleManager) reconcileAfterConfigReloadLocked() {
	m.mu.Lock()
	m.configEpoch++
	m.mu.Unlock()
	m.rebuildLocked(tunnel.AllProxies())
	installAppFlowRouterLocked()
}

// installAppFlowRouterLocked ensures globalAppFlowRouter sits at index 0 of
// tunnel.Rules() ONLY when at least one active AppFlow rule is configured,
// leaving tunnel.Rules() completely untouched on platforms/sessions without
// dynamic AppFlow rules (e.g. Windows and Android).
func installAppFlowRouterLocked() {
	if currentConfig == nil {
		return
	}
	baseRules := currentConfig.Rules
	hasActiveRules := appFlowRules.activeTable.Load() != nil
	nextRules := make([]C.Rule, 0, len(baseRules)+1)
	if hasActiveRules {
		nextRules = append(nextRules, globalAppFlowRouter)
	}
	for _, r := range baseRules {
		if r == globalAppFlowRouter {
			continue
		}
		nextRules = append(nextRules, r)
	}
	tunnel.UpdateRules(nextRules, currentConfig.SubRules, currentConfig.RuleProviders)
}

func (m *appFlowRuleManager) snapshot(coreActive bool) *AppFlowRulesSnapshot {
	m.mu.RLock()
	defer m.mu.RUnlock()

	out := make([]AppFlowRuleStatus, 0, len(m.entries))
	for _, e := range m.entries {
		out = append(out, AppFlowRuleStatus{
			SessionID:          e.spec.SessionID,
			AppName:            e.spec.AppName,
			BundlePath:         e.spec.BundlePath,
			ExecutablePath:     e.spec.ExecutablePath,
			TargetProxy:        e.spec.TargetProxy,
			IncludeChildren:    e.spec.IncludeChildren,
			Enabled:            e.spec.Enabled,
			Active:             e.active,
			InvalidReason:      e.invalidReason,
			MatchedTcpCount:    e.stats.tcpCount.Load(),
			MatchedUdpCount:    e.stats.udpCount.Load(),
			LastMatchedUnixMs:  e.stats.lastMatchedUnixMs.Load(),
			LastMatchedProcess: e.stats.lastProcess(),
		})
	}
	sort.Slice(out, func(i, j int) bool {
		return out[i].SessionID < out[j].SessionID
	})
	return &AppFlowRulesSnapshot{
		CoreActive:  coreActive,
		ConfigEpoch: m.configEpoch,
		Rules:       out,
	}
}

func validateAndNormalizeAppFlowRuleSpec(raw AppFlowRuleSpec) (AppFlowRuleSpec, error) {
	spec := AppFlowRuleSpec{
		SessionID:       strings.TrimSpace(raw.SessionID),
		AppName:         strings.TrimSpace(raw.AppName),
		BundlePath:      strings.TrimSpace(raw.BundlePath),
		ExecutablePath:  strings.TrimSpace(raw.ExecutablePath),
		TargetProxy:     strings.TrimSpace(raw.TargetProxy),
		IncludeChildren: raw.IncludeChildren,
		Enabled:         raw.Enabled,
	}
	if !appFlowSessionIDPattern.MatchString(spec.SessionID) {
		return spec, errAppFlowInvalidRequest
	}
	if spec.TargetProxy == "" || len(spec.TargetProxy) > maxTargetProxyBytes {
		return spec, errAppFlowInvalidRequest
	}
	if spec.ExecutablePath == "" && spec.BundlePath == "" {
		return spec, errAppFlowInvalidRequest
	}
	if len(spec.ExecutablePath) > maxAppFlowPathBytes || len(spec.BundlePath) > maxAppFlowPathBytes {
		return spec, errAppFlowInvalidRequest
	}
	return spec, nil
}

func handleSetAppFlowRules(rawData any) (*AppFlowRulesSnapshot, error) {
	var req setAppFlowRulesRequest
	if err := decodeAppFlowActionPayload(rawData, &req); err != nil {
		return nil, errAppFlowInvalidRequest
	}
	if len(req.Rules) > maxAppFlowRules {
		return nil, errAppFlowRulesLimitReached
	}

	normalized := make([]AppFlowRuleSpec, 0, len(req.Rules))
	seen := make(map[string]struct{}, len(req.Rules))
	for _, raw := range req.Rules {
		spec, err := validateAndNormalizeAppFlowRuleSpec(raw)
		if err != nil {
			return nil, err
		}
		if _, dup := seen[spec.SessionID]; dup {
			return nil, errAppFlowInvalidRequest
		}
		seen[spec.SessionID] = struct{}{}
		normalized = append(normalized, spec)
	}

	runLock.Lock()
	defer runLock.Unlock()

	if !isInit || currentConfig == nil {
		return nil, errAppFlowCoreInactive
	}

	appFlowRules.mu.Lock()
	appFlowRules.specs = normalized
	appFlowRules.mu.Unlock()

	appFlowRules.rebuildLocked(tunnel.AllProxies())
	installAppFlowRouterLocked()

	return appFlowRules.snapshot(true), nil
}

func handleGetAppFlowRules() *AppFlowRulesSnapshot {
	runLock.Lock()
	coreActive := isInit && currentConfig != nil
	runLock.Unlock()
	return appFlowRules.snapshot(coreActive)
}

// Force reference netip so imports stay identical across build tags.
var _ = netip.Addr{}
