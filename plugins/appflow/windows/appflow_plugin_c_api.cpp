#include "include/appflow/appflow_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

#include "appflow_plugin.h"

void AppflowPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  appflow::AppflowPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
