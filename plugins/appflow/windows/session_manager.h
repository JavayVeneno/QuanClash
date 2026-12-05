#pragma once

#include <windows.h>

#include <atomic>
#include <cstdint>
#include <memory>
#include <mutex>
#include <set>
#include <string>
#include <thread>
#include <unordered_map>
#include <vector>

#include "shared/appflow_protocol.h"

namespace appflow {

struct DiscoveredApp {
  std::string name;
  std::string executable_path;
  std::string publisher;
};

struct ExecutableInspection {
  bool exists = false;
  bool supported_x64 = false;
  std::string arch;  // "x64", "x86", "arm64", "unknown", "missing"
  std::string canonical_path;
  std::string display_name;
  std::string error_code;
};

struct StartSessionRequest {
  std::string session_id;
  std::string executable_path;
  std::string working_directory;
  std::string arguments;
  uint16_t socks_port_v4 = 0;
  uint16_t socks_port_v6 = 0;
  std::string username;
  std::string password;
  std::vector<uint32_t> excluded_pids;
};

struct DiagnosticEvent {
  uint64_t seq = 0;
  std::string level;  // "info", "warning", "error"
  std::string message;
};

struct SessionSnapshot {
  std::string session_id;
  std::string status;  // "active", "partial", "stopped", "failed"
  uint32_t root_pid = 0;
  bool root_alive = false;
  uint32_t managed_process_count = 0;
  int64_t proxied_tcp_count = 0;
  int64_t blocked_tcp_count = 0;
  int64_t uncovered_udp_count = 0;
  int64_t managed_child_count = 0;
  int64_t failed_child_count = 0;
  std::string coverage_note;
  std::string error_stage;
  std::string error_code;
  std::string error_message;
  bool exited_naturally = false;
  std::vector<DiagnosticEvent> recent_events;
};

struct StartSessionResult {
  bool ok = false;
  SessionSnapshot snapshot;
};

class AppFlowSessionManager {
 public:
  AppFlowSessionManager();
  ~AppFlowSessionManager();

  AppFlowSessionManager(const AppFlowSessionManager&) = delete;
  AppFlowSessionManager& operator=(const AppFlowSessionManager&) = delete;

  std::vector<DiscoveredApp> DiscoverInstalledApps() const;
  ExecutableInspection InspectExecutable(const std::string& utf8_path) const;
  std::vector<uint8_t> ExtractExecutableIconPng(
      const std::string& utf8_path) const;

  StartSessionResult StartSession(const StartSessionRequest& req);
  bool StopSession(const std::string& session_id);
  void StopAllSessions();

  bool GetSessionSnapshot(const std::string& session_id,
                          SessionSnapshot* out) const;
  std::vector<SessionSnapshot> GetAllSnapshots() const;

 private:
  struct Session {
    std::string session_id;
    std::wstring exe_path;
    std::wstring pipe_name;
    std::wstring stats_section_name;
    std::wstring hook_dll_path;
    std::string auth_token;
    uint16_t socks_port_v4 = 0;
    uint16_t socks_port_v6 = 0;
    std::string username;
    std::string password;
    std::vector<uint32_t> excluded_pids;

    HANDLE job_handle = nullptr;
    HANDLE iocp_handle = nullptr;
    HANDLE stats_mapping = nullptr;
    AppFlowStatsBlock* stats = nullptr;
    HANDLE fake_ip_mapping = nullptr;
    AppFlowFakeIpTable* fake_ip_table = nullptr;

    std::atomic<bool> closing{false};
    std::atomic<bool> exited_naturally{false};

    mutable std::mutex state_mu;
    uint32_t root_pid = 0;
    std::set<DWORD> alive_pids;
    std::set<DWORD> managed_pids;
    std::set<DWORD> hello_pids;
    std::string coverage_note;
    std::string error_stage;
    std::string error_code;
    std::string error_message;
    uint64_t next_event_seq = 1;
    std::vector<DiagnosticEvent> recent_events;

    std::thread iocp_thread;
    std::thread pipe_thread;
    std::mutex workers_mu;
    struct PipeWorker {
      std::thread thread;
      std::shared_ptr<std::atomic<bool>> done;
    };
    std::vector<PipeWorker> pipe_workers;
  };

  std::wstring ResolveHookDllPath() const;
  bool ResolveHookInitRva(const std::wstring& dll_path,
                          uintptr_t* out_rva) const;
  bool VerifyLoopbackSocks5(uint16_t port,
                            const std::string& username,
                            const std::string& password,
                            std::string* out_err_code) const;
  bool InjectAndInitializeProcess(const std::shared_ptr<Session>& session,
                                  HANDLE process_handle,
                                  DWORD pid,
                                  uintptr_t init_rva,
                                  std::string* out_stage,
                                  std::string* out_err_code,
                                  DWORD* out_win32_err) const;
  bool QueueApcInitializeProcess(const std::shared_ptr<Session>& session,
                                 HANDLE process_handle,
                                 HANDLE thread_handle,
                                 DWORD pid,
                                 std::string* out_stage,
                                 std::string* out_err_code,
                                 DWORD* out_win32_err) const;
  void RunIocpLoop(const std::shared_ptr<Session>& session);
  void RunPipeServerLoop(const std::shared_ptr<Session>& session,
                         uintptr_t init_rva);
  void HandlePipeClient(const std::shared_ptr<Session>& session,
                        HANDLE pipe_handle,
                        uintptr_t init_rva);
  void ShutdownSession(const std::shared_ptr<Session>& session,
                       bool terminate_tree);
  SessionSnapshot BuildSnapshotLocked(const Session& s) const;

  mutable std::mutex sessions_mu_;
  std::unordered_map<std::string, std::shared_ptr<Session>> sessions_;
};

}  // namespace appflow
