cmake_minimum_required(VERSION 3.14)
cmake_policy(SET CMP0091 NEW)

set(PROJECT_NAME "appflow")
project(${PROJECT_NAME} LANGUAGES CXX)

cmake_policy(VERSION 3.14...3.25)

set(PLUGIN_NAME "appflow_plugin")
set(HOOK_TARGET "QuanClashAppFlowHook64")

# ============================================================
# 1. Pure Win32 x64 user-mode Hook DLL (injected into managed app trees)
# ============================================================
add_library(${HOOK_TARGET} SHARED
  "shared/appflow_protocol.h"
  "hook/x64_detour.h"
  "hook/x64_detour.cpp"
  "hook/hook_main.cpp"
)

target_compile_features(${HOOK_TARGET} PUBLIC cxx_std_17)
# Link static CRT so QuanClashAppFlowHook64.dll only depends on KERNEL32.dll
# and WS2_32.dll (required for Chromium/Edge sandboxed child processes and
# machines without VC++ Debug/Release redistributables).
set_property(TARGET ${HOOK_TARGET} PROPERTY
  MSVC_RUNTIME_LIBRARY "MultiThreaded"
)
target_compile_options(${HOOK_TARGET} PRIVATE /W4 /wd4100 /EHsc /utf-8)
target_compile_definitions(${HOOK_TARGET} PRIVATE
  UNICODE
  _UNICODE
  NOMINMAX
  WIN32_LEAN_AND_MEAN
  _CRT_SECURE_NO_WARNINGS
)
target_include_directories(${HOOK_TARGET} PRIVATE
  "${CMAKE_CURRENT_SOURCE_DIR}"
)
target_link_libraries(${HOOK_TARGET} PRIVATE
  ws2_32
  advapi32
)

# ============================================================
# 2. Flutter Windows Plugin DLL (non-privileged session controller)
# ============================================================
list(APPEND PLUGIN_SOURCES
  "shared/appflow_protocol.h"
  "session_manager.h"
  "session_manager.cpp"
  "appflow_plugin.h"
  "appflow_plugin.cpp"
)

add_library(${PLUGIN_NAME} SHARED
  "include/appflow/appflow_plugin_c_api.h"
  "appflow_plugin_c_api.cpp"
  ${PLUGIN_SOURCES}
)

apply_standard_settings(${PLUGIN_NAME})
target_compile_options(${PLUGIN_NAME} PRIVATE /utf-8)

set_target_properties(${PLUGIN_NAME} PROPERTIES
  CXX_VISIBILITY_PRESET hidden
)
target_compile_definitions(${PLUGIN_NAME} PRIVATE
  FLUTTER_PLUGIN_IMPL
  NOMINMAX
  WIN32_LEAN_AND_MEAN
  _CRT_SECURE_NO_WARNINGS
)
target_include_directories(${PLUGIN_NAME} INTERFACE
  "${CMAKE_CURRENT_SOURCE_DIR}/include"
)
target_include_directories(${PLUGIN_NAME} PRIVATE
  "${CMAKE_CURRENT_SOURCE_DIR}"
)
target_link_libraries(${PLUGIN_NAME} PRIVATE
  flutter
  flutter_wrapper_plugin
  ws2_32
  advapi32
  bcrypt
  ole32
  shell32
  shlwapi
  psapi
  gdi32
  windowscodecs
  user32
  version
)

add_dependencies(${PLUGIN_NAME} ${HOOK_TARGET})

# Bundle QuanClashAppFlowHook64.dll next to QuanClash.exe automatically.
set(appflow_bundled_libraries
  "$<TARGET_FILE:${HOOK_TARGET}>"
  PARENT_SCOPE
)
