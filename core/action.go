package main

import (
	"encoding/json"
	"fmt"
	"runtime"
	"unsafe"
)

type Action struct {
	Id     string      `json:"id"`
	Method Method      `json:"method"`
	Data   interface{} `json:"data"`
}

type ActionResult struct {
	Id       string      `json:"id"`
	Method   Method      `json:"method"`
	Data     interface{} `json:"data"`
	Code     int         `json:"code"`
	callback unsafe.Pointer
}

func (result ActionResult) Json() ([]byte, error) {
	data, err := json.Marshal(result)
	return data, err
}

func (result ActionResult) success(data interface{}) {
	result.Code = 0
	result.Data = data
	result.send()
}

func (result ActionResult) error(data interface{}) {
	result.Code = -1
	result.Data = data
	result.send()
}

func handleAction(action *Action, result ActionResult) {
	defer func() {
		if r := recover(); r != nil {
			buf := make([]byte, 4096)
			n := runtime.Stack(buf, false)
			logError("panic in handleAction(%s): %v\n%s", action.Method, r, buf[:n])
			result.error(fmt.Sprintf("internal panic: %v", r))
		}
	}()
	switch action.Method {
	case initClashMethod:
		paramsString := action.Data.(string)
		result.success(handleInitClash(paramsString))
		return
	case getIsInitMethod:
		result.success(handleGetIsInit())
		return
	case forceGcMethod:
		handleForceGC()
		result.success(true)
		return
	case shutdownMethod:
		result.success(handleShutdown())
		return
	case validateConfigMethod:
		path := action.Data.(string)
		result.success(handleValidateConfig(path))
		return
	case updateConfigMethod:
		data := []byte(action.Data.(string))
		result.success(handleUpdateConfig(data))
		return
	case setupConfigMethod:
		data := []byte(action.Data.(string))
		result.success(handleSetupConfig(data))
		return
	case getProxiesMethod:
		result.success(handleGetProxies())
		return
	case getDNSDiagnosticMethod:
		result.success(handleGetDNSDiagnostic())
		return
	case changeProxyMethod:
		data := action.Data.(string)
		handleChangeProxy(data, func(value string) {
			result.success(value)
		})
		return
	case getTrafficMethod:
		data := action.Data.(bool)
		result.success(handleGetTraffic(data))
		return
	case getTotalTrafficMethod:
		data := action.Data.(bool)
		result.success(handleGetTotalTraffic(data))
		return
	case resetTrafficMethod:
		handleResetTraffic()
		result.success(true)
		return
	case asyncTestDelayMethod:
		data := action.Data.(string)
		handleAsyncTestDelay(data, func(value string) {
			result.success(value)
		})
		return
	case getConnectionsMethod:
		result.success(handleGetConnections())
		return
	case testNodeQualityMethod:
		quality, err := handleTestNodeQuality(action.Data)
		if err != nil {
			result.error("node quality unavailable or invalid request")
			return
		}
		result.success(quality)
		return
	case getConnectionUpdatesMethod:
		updates, err := handleGetConnectionUpdates(action.Data)
		if err != nil {
			result.error("connection updates unavailable or invalid request")
			return
		}
		result.success(updates)
		return
	case getTrafficClassStateMethod:
		state, err := handleGetTrafficClassState()
		if err != nil {
			result.error("traffic class state unavailable")
			return
		}
		result.success(state)
		return
	case setTrafficClassesMethod:
		state, err := handleSetTrafficClasses(action.Data)
		if err != nil {
			// Never send selectors or raw decoding errors to clients/logs.
			switch err {
			case errTrafficClassConflict:
				result.error("traffic class revision conflict")
			case errTrafficClassInactive:
				result.error("traffic class config inactive")
			default:
				result.error("traffic class request invalid or unavailable")
			}
			return
		}
		result.success(state)
		return
	case openAppFlowListenerMethod:
		grant, err := handleOpenAppFlowListener(action.Data)
		if err != nil {
			switch err {
			case errAppFlowCoreInactive:
				result.error("appflow core inactive")
			case errAppFlowTargetMissing:
				result.error("appflow target missing")
			case errAppFlowLimitReached:
				result.error("appflow listener limit reached")
			default:
				result.error(fmt.Sprintf("appflow listener open failed: %v", err))
			}
			return
		}
		result.success(grant)
		return
	case closeAppFlowListenerMethod:
		closed, err := handleCloseAppFlowListener(action.Data)
		if err != nil {
			result.error("appflow listener close failed")
			return
		}
		result.success(closed)
		return
	case getAppFlowListenersMethod:
		result.success(handleGetAppFlowListeners())
		return
	case setAppFlowRulesMethod:
		snapshot, err := handleSetAppFlowRules(action.Data)
		if err != nil {
			switch err {
			case errAppFlowCoreInactive:
				result.error("appflow core inactive")
			case errAppFlowRulesLimitReached:
				result.error("appflow rules limit reached")
			default:
				result.error(fmt.Sprintf("appflow rules update failed: %v", err))
			}
			return
		}
		result.success(snapshot)
		return
	case getAppFlowRulesMethod:
		result.success(handleGetAppFlowRules())
		return
	case closeConnectionsMethod:
		result.success(handleCloseConnections())
		return
	case resetConnectionsMethod:
		result.success(handleResetConnections())
		return
	case getConfigMethod:
		path := action.Data.(string)
		config, err := handleGetConfig(path)
		if err != nil {
			result.error(err)
			return
		}
		result.success(config)
		return
	case closeConnectionMethod:
		id := action.Data.(string)
		result.success(handleCloseConnection(id))
		return
	case getExternalProvidersMethod:
		result.success(handleGetExternalProviders())
		return
	case getExternalProviderMethod:
		externalProviderName := action.Data.(string)
		result.success(handleGetExternalProvider(externalProviderName))
		return
	case updateGeoDataMethod:
		geoType := action.Data.(string)
		handleUpdateGeoData(geoType)
		result.success("")
		return
	case updateExternalProviderMethod:
		providerName := action.Data.(string)
		handleUpdateExternalProvider(providerName, func(value string) {
			result.success(value)
		})
		return
	case sideLoadExternalProviderMethod:
		paramsString := action.Data.(string)
		var params = map[string]string{}
		err := json.Unmarshal([]byte(paramsString), &params)
		if err != nil {
			result.success(err.Error())
			return
		}
		providerName := params["providerName"]
		data := params["data"]
		handleSideLoadExternalProvider(providerName, []byte(data), func(value string) {
			result.success(value)
		})
		return
	case startLogMethod:
		handleStartLog()
		result.success(true)
		return
	case stopLogMethod:
		handleStopLog()
		result.success(true)
		return
	case startListenerMethod:
		result.success(handleStartListener())
		return
	case stopListenerMethod:
		result.success(handleStopListener())
		return
	case getCountryCodeMethod:
		ip := action.Data.(string)
		handleGetCountryCode(ip, func(value string) {
			result.success(value)
		})
		return
	case getMemoryMethod:
		handleGetMemory(func(value string) {
			result.success(value)
		})
		return
	case getVersionMethod:
		result.success(handleGetVersion())
		return
	case crashMethod:
		result.success(true)
		handleCrash()
	case deleteFile:
		path := action.Data.(string)
		handleDelFile(path, result)
		return
	default:
		nextHandle(action, result)
	}
}
