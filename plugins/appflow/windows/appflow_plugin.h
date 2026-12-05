#ifndef FLUTTER_PLUGIN_APPFLOW_PLUGIN_H_
#define FLUTTER_PLUGIN_APPFLOW_PLUGIN_H_

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>

#include <memory>

#include "session_manager.h"

namespace appflow {

class AppflowPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  AppflowPlugin();
  virtual ~AppflowPlugin();

  AppflowPlugin(const AppflowPlugin&) = delete;
  AppflowPlugin& operator=(const AppflowPlugin&) = delete;

 private:
  void HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue>& method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  AppFlowSessionManager manager_;
};

}  // namespace appflow

#endif  // FLUTTER_PLUGIN_APPFLOW_PLUGIN_H_
