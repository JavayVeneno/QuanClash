#include "appflow_plugin.h"

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace appflow {
namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

std::string ReadStringArg(const EncodableMap& map, const char* key) {
  auto it = map.find(EncodableValue(key));
  if (it == map.end()) {
    return {};
  }
  if (const auto* s = std::get_if<std::string>(&it->second)) {
    return *s;
  }
  return {};
}

int64_t ReadIntArg(const EncodableMap& map, const char* key) {
  auto it = map.find(EncodableValue(key));
  if (it == map.end()) {
    return 0;
  }
  if (const auto* v32 = std::get_if<int32_t>(&it->second)) {
    return static_cast<int64_t>(*v32);
  }
  if (const auto* v64 = std::get_if<int64_t>(&it->second)) {
    return *v64;
  }
  return 0;
}

std::vector<uint32_t> ReadUint32ListArg(const EncodableMap& map,
                                        const char* key) {
  std::vector<uint32_t> out;
  auto it = map.find(EncodableValue(key));
  if (it == map.end()) {
    return out;
  }
  const auto* list = std::get_if<EncodableList>(&it->second);
  if (list == nullptr) {
    return out;
  }
  for (const auto& item : *list) {
    if (const auto* v32 = std::get_if<int32_t>(&item)) {
      if (*v32 > 0) out.push_back(static_cast<uint32_t>(*v32));
    } else if (const auto* v64 = std::get_if<int64_t>(&item)) {
      if (*v64 > 0) out.push_back(static_cast<uint32_t>(*v64));
    }
  }
  return out;
}

EncodableMap EncodeSnapshot(const SessionSnapshot& s) {
  EncodableMap m;
  m[EncodableValue("sessionId")] = EncodableValue(s.session_id);
  m[EncodableValue("status")] = EncodableValue(s.status);
  m[EncodableValue("rootPid")] = EncodableValue(static_cast<int64_t>(s.root_pid));
  m[EncodableValue("rootAlive")] = EncodableValue(s.root_alive);
  m[EncodableValue("managedProcessCount")] =
      EncodableValue(static_cast<int64_t>(s.managed_process_count));
  m[EncodableValue("proxiedTcpCount")] = EncodableValue(s.proxied_tcp_count);
  m[EncodableValue("blockedTcpCount")] = EncodableValue(s.blocked_tcp_count);
  m[EncodableValue("uncoveredUdpCount")] = EncodableValue(s.uncovered_udp_count);
  m[EncodableValue("managedChildCount")] = EncodableValue(s.managed_child_count);
  m[EncodableValue("failedChildCount")] = EncodableValue(s.failed_child_count);
  m[EncodableValue("coverageNote")] = EncodableValue(s.coverage_note);
  m[EncodableValue("errorStage")] = EncodableValue(s.error_stage);
  m[EncodableValue("errorCode")] = EncodableValue(s.error_code);
  m[EncodableValue("errorMessage")] = EncodableValue(s.error_message);
  m[EncodableValue("exitedNaturally")] = EncodableValue(s.exited_naturally);
  EncodableList events;
  events.reserve(s.recent_events.size());
  for (const auto& ev : s.recent_events) {
    EncodableMap em;
    em[EncodableValue("seq")] = EncodableValue(static_cast<int64_t>(ev.seq));
    em[EncodableValue("level")] = EncodableValue(ev.level);
    em[EncodableValue("message")] = EncodableValue(ev.message);
    events.push_back(EncodableValue(em));
  }
  m[EncodableValue("recentEvents")] = EncodableValue(events);
  return m;
}

}  // namespace

// static
void AppflowPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  auto channel = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      registrar->messenger(), "appflow",
      &flutter::StandardMethodCodec::GetInstance());

  auto plugin = std::make_unique<AppflowPlugin>();

  channel->SetMethodCallHandler(
      [plugin_pointer = plugin.get()](const auto& call, auto result) {
        plugin_pointer->HandleMethodCall(call, std::move(result));
      });

  registrar->AddPlugin(std::move(plugin));
}

AppflowPlugin::AppflowPlugin() = default;

AppflowPlugin::~AppflowPlugin() {
  manager_.StopAllSessions();
}

void AppflowPlugin::HandleMethodCall(
    const flutter::MethodCall<EncodableValue>& method_call,
    std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
  const std::string& method = method_call.method_name();

  if (method == "discoverInstalledApps") {
    const auto apps = manager_.DiscoverInstalledApps();
    EncodableList list;
    list.reserve(apps.size());
    for (const auto& app : apps) {
      EncodableMap item;
      item[EncodableValue("name")] = EncodableValue(app.name);
      item[EncodableValue("executablePath")] =
          EncodableValue(app.executable_path);
      item[EncodableValue("publisher")] = EncodableValue(app.publisher);
      list.push_back(EncodableValue(item));
    }
    result->Success(EncodableValue(list));
    return;
  }

  if (method == "inspectExecutable") {
    const auto* args = std::get_if<EncodableMap>(method_call.arguments());
    const std::string path = args ? ReadStringArg(*args, "path") : "";
    const auto info = manager_.InspectExecutable(path);
    EncodableMap out;
    out[EncodableValue("exists")] = EncodableValue(info.exists);
    out[EncodableValue("supportedX64")] = EncodableValue(info.supported_x64);
    out[EncodableValue("arch")] = EncodableValue(info.arch);
    out[EncodableValue("canonicalPath")] = EncodableValue(info.canonical_path);
    out[EncodableValue("displayName")] = EncodableValue(info.display_name);
    out[EncodableValue("errorCode")] = EncodableValue(info.error_code);
    result->Success(EncodableValue(out));
    return;
  }

  if (method == "getExecutableIcon") {
    const auto* args = std::get_if<EncodableMap>(method_call.arguments());
    const std::string path = args ? ReadStringArg(*args, "path") : "";
    const auto png = manager_.ExtractExecutableIconPng(path);
    if (png.empty()) {
      result->Success(EncodableValue());
    } else {
      result->Success(EncodableValue(png));
    }
    return;
  }

  if (method == "startSession") {
    const auto* args = std::get_if<EncodableMap>(method_call.arguments());
    if (args == nullptr) {
      result->Error("INVALID_ARGS", "Expected map arguments");
      return;
    }
    StartSessionRequest req;
    req.session_id = ReadStringArg(*args, "sessionId");
    req.executable_path = ReadStringArg(*args, "executablePath");
    req.working_directory = ReadStringArg(*args, "workingDirectory");
    req.arguments = ReadStringArg(*args, "arguments");
    const int64_t p4 = ReadIntArg(*args, "socksPortV4");
    const int64_t p6 = ReadIntArg(*args, "socksPortV6");
    req.socks_port_v4 =
        (p4 > 0 && p4 <= 65535) ? static_cast<uint16_t>(p4) : 0;
    req.socks_port_v6 =
        (p6 > 0 && p6 <= 65535) ? static_cast<uint16_t>(p6) : 0;
    req.username = ReadStringArg(*args, "username");
    req.password = ReadStringArg(*args, "password");
    req.excluded_pids = ReadUint32ListArg(*args, "excludedPids");

    const StartSessionResult start_res = manager_.StartSession(req);
    EncodableMap out;
    out[EncodableValue("ok")] = EncodableValue(start_res.ok);
    out[EncodableValue("snapshot")] =
        EncodableValue(EncodeSnapshot(start_res.snapshot));
    result->Success(EncodableValue(out));
    return;
  }

  if (method == "stopSession") {
    const auto* args = std::get_if<EncodableMap>(method_call.arguments());
    const std::string sid = args ? ReadStringArg(*args, "sessionId") : "";
    const bool stopped = manager_.StopSession(sid);
    result->Success(EncodableValue(stopped));
    return;
  }

  if (method == "stopAllSessions") {
    manager_.StopAllSessions();
    result->Success(EncodableValue(true));
    return;
  }

  if (method == "getSessionStatus") {
    const auto* args = std::get_if<EncodableMap>(method_call.arguments());
    const std::string sid = args ? ReadStringArg(*args, "sessionId") : "";
    SessionSnapshot snap;
    if (!manager_.GetSessionSnapshot(sid, &snap)) {
      result->Success(EncodableValue());
      return;
    }
    result->Success(EncodableValue(EncodeSnapshot(snap)));
    return;
  }

  if (method == "getAllSessions") {
    const auto snaps = manager_.GetAllSnapshots();
    EncodableList list;
    list.reserve(snaps.size());
    for (const auto& s : snaps) {
      list.push_back(EncodableValue(EncodeSnapshot(s)));
    }
    result->Success(EncodableValue(list));
    return;
  }

  result->NotImplemented();
}

}  // namespace appflow
