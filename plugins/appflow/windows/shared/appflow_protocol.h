#pragma once

#include <windows.h>
#include <cstdint>
#include <cwchar>

namespace appflow {

constexpr uint32_t kProtocolMagic = 0x51434146u;  // 'QCAF'
constexpr uint32_t kProtocolVersion = 4u;
constexpr uint32_t kInitAckMagic = 0x41434B32u;  // 'ACK2'

// Per-session Fake-IP DNS table (127.255.0.1 .. 127.255.15.255) shared across
// all managed processes in a session so getaddrinfo/GetAddrInfoW/GetAddrInfoExW
// return instant synthetic IPs without leaking local DNS or hitting GFW DNS
// poisoning, and connect/ConnectEx translate them to SOCKS5 ATYP=DOMAINNAME.
constexpr uint32_t kFakeIpPoolSize = 4095u;
constexpr size_t kMaxFakeDomainChars = 256u;

constexpr size_t kMaxSessionIdChars = 64;
constexpr size_t kMaxCredChars = 64;
constexpr size_t kMaxTokenChars = 64;
constexpr size_t kMaxPipeNameChars = 128;
constexpr size_t kMaxSectionNameChars = 128;
constexpr size_t kMaxPathChars = 520;
constexpr size_t kMaxExcludedPids = 8;
constexpr DWORD kMaxControlMessageBytes = 4096;

constexpr wchar_t kHookDllFileName[] = L"QuanClashAppFlowHook64.dll";
constexpr char kHookInitExportName[] = "AppFlowInitialize";

// Per-PID read-only configuration block placed in a current-user-DACL
// pagefile-backed mapping named Local\QuanClashAppFlowCfg_<pid>.
#pragma pack(push, 8)
struct AppFlowConfigBlock {
  uint32_t magic;
  uint32_t version;
  uint32_t controllerPid;
  uint32_t targetPid;
  uint16_t socksPortV4;
  uint16_t socksPortV6;
  uint32_t excludedPidCount;
  uint32_t excludedPids[kMaxExcludedPids];
  char sessionId[kMaxSessionIdChars];
  char username[kMaxCredChars];
  char password[kMaxCredChars];
  char authToken[kMaxTokenChars];
  wchar_t pipeName[kMaxPipeNameChars];
  wchar_t statsSectionName[kMaxSectionNameChars];
  wchar_t hookDllPath[kMaxPathChars];
  uint64_t duplicatedStatsHandle;
  uint64_t duplicatedFakeIpHandle;
  uint32_t initAckMagic;
  uint32_t reserved0;
};

struct AppFlowFakeIpEntry {
  char domain[kMaxFakeDomainChars];
};

struct AppFlowFakeIpTable {
  uint32_t magic;
  uint32_t version;
  volatile LONG nextSlot;  // 0-based counter; slot = (counter % kFakeIpPoolSize) + 1
  uint32_t reserved;
  AppFlowFakeIpEntry entries[kFakeIpPoolSize + 1];  // index 1..kFakeIpPoolSize
};

// Per-session shared telemetry counters mapped by the controller and every
// managed process in the session tree. Hot-path socket hooks only perform
// lock-free interlocked increments here.
struct AppFlowStatsBlock {
  uint32_t magic;
  uint32_t version;
  volatile LONG64 proxiedTcpCount;
  volatile LONG64 blockedTcpCount;
  volatile LONG64 uncoveredUdpCount;
  volatile LONG64 managedChildCount;
  volatile LONG64 failedChildCount;
};

enum class ControlMsgType : uint32_t {
  kHello = 1,
  kEnrollChild = 2,
  kReportEvent = 3,
  kEnrollChildApc = 4,
};

enum class ControlReplyStatus : uint32_t {
  kOk = 0,
  kDenied = 1,
  kUnsupportedArch = 2,
  kAccessDenied = 3,
  kHookFailed = 4,
  kExcluded = 5,
  kSessionClosing = 6,
  kChildExited = 7,
};

struct ControlRequest {
  uint32_t magic;
  uint32_t version;
  uint32_t type;
  uint32_t senderPid;
  uint32_t subjectPid;
  uint32_t win32Error;
  uint64_t childProcessHandle;
  uint64_t childThreadHandle;
  char authToken[kMaxTokenChars];
  wchar_t imagePath[kMaxPathChars];
};

struct ControlReply {
  uint32_t magic;
  uint32_t version;
  uint32_t status;
  uint32_t win32Error;
  char reasonCode[64];
};
#pragma pack(pop)

// Builds the per-PID config section name without depending on user32.dll.
inline void FormatPidConfigSectionName(
    DWORD pid,
    wchar_t* buffer,
    size_t count) {
  swprintf_s(buffer, count, L"Local\\QuanClashAppFlowCfg_%lu", pid);
}

}  // namespace appflow
