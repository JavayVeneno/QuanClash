#include <winsock2.h>
#include <ws2tcpip.h>
#include <mswsock.h>
#include <windows.h>

#include <algorithm>
#include <array>
#include <atomic>
#include <cstring>
#include <memory>
#include <mutex>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

#ifndef SO_UPDATE_CONNECT_CONTEXT
#define SO_UPDATE_CONNECT_CONTEXT 0x7010
#endif

#ifndef PROC_THREAD_ATTRIBUTE_MITIGATION_POLICY
#define PROC_THREAD_ATTRIBUTE_MITIGATION_POLICY 0x00020007
#endif

#ifndef PROCESS_CREATION_MITIGATION_POLICY_PROHIBIT_DYNAMIC_CODE_MASK
#define PROCESS_CREATION_MITIGATION_POLICY_PROHIBIT_DYNAMIC_CODE_MASK (0x00000003ui64 << 36)
#endif

#ifndef PROCESS_CREATION_MITIGATION_POLICY_BLOCK_NON_MICROSOFT_BINARIES_MASK
#define PROCESS_CREATION_MITIGATION_POLICY_BLOCK_NON_MICROSOFT_BINARIES_MASK (0x00000003ui64 << 44)
#endif

#ifndef PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_REMOTE_MASK
#define PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_REMOTE_MASK (0x00000003ui64 << 52)
#endif

#ifndef PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_LOW_LABEL_MASK
#define PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_LOW_LABEL_MASK (0x00000003ui64 << 56)
#endif

#ifndef PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_PREFER_SYSTEM32_MASK
#define PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_PREFER_SYSTEM32_MASK (0x00000003ui64 << 60)
#endif

#ifndef PROCESS_CREATION_MITIGATION_POLICY2_LOADER_INTEGRITY_CONTINUITY_MASK
#define PROCESS_CREATION_MITIGATION_POLICY2_LOADER_INTEGRITY_CONTINUITY_MASK (0x00000003ui64 << 4)
#endif

#ifndef PROCESS_CREATION_MITIGATION_POLICY2_BLOCK_NON_CET_BINARIES_MASK
#define PROCESS_CREATION_MITIGATION_POLICY2_BLOCK_NON_CET_BINARIES_MASK (0x00000003ui64 << 36)
#endif

struct AppFlowWinHttpCurrentUserIeProxyConfig {
  BOOL fAutoDetect;
  LPWSTR lpszAutoConfigUrl;
  LPWSTR lpszProxy;
  LPWSTR lpszProxyBypass;
};

#include "hook/x64_detour.h"
#include "shared/appflow_protocol.h"

namespace {

using appflow::AppFlowConfigBlock;
using appflow::AppFlowFakeIpTable;
using appflow::AppFlowStatsBlock;
using appflow::ControlMsgType;
using appflow::ControlReply;
using appflow::ControlReplyStatus;
using appflow::ControlRequest;
using appflow::X64Detour;

// Function pointer typedefs for hooked Win32/Winsock APIs.
using ConnectFn = int(WSAAPI*)(SOCKET, const sockaddr*, int);
using WsaConnectFn = int(WSAAPI*)(SOCKET,
                                  const sockaddr*,
                                  int,
                                  LPWSABUF,
                                  LPWSABUF,
                                  LPQOS,
                                  LPQOS);
using WsaIoctlFn = int(WSAAPI*)(SOCKET,
                                DWORD,
                                LPVOID,
                                DWORD,
                                LPVOID,
                                DWORD,
                                LPDWORD,
                                LPWSAOVERLAPPED,
                                LPWSAOVERLAPPED_COMPLETION_ROUTINE);
using SendFn = int(WSAAPI*)(SOCKET, const char*, int, int);
using WsaSendFn = int(WSAAPI*)(SOCKET,
                               LPWSABUF,
                               DWORD,
                               LPDWORD,
                               DWORD,
                               LPWSAOVERLAPPED,
                               LPWSAOVERLAPPED_COMPLETION_ROUTINE);
using RecvFn = int(WSAAPI*)(SOCKET, char*, int, int);
using RecvFromFn = int(WSAAPI*)(SOCKET, char*, int, int, sockaddr*, int*);
using WsaRecvFn = int(WSAAPI*)(SOCKET,
                               LPWSABUF,
                               DWORD,
                               LPDWORD,
                               LPDWORD,
                               LPWSAOVERLAPPED,
                               LPWSAOVERLAPPED_COMPLETION_ROUTINE);
using WsaRecvFromFn = int(WSAAPI*)(SOCKET,
                                   LPWSABUF,
                                   DWORD,
                                   LPDWORD,
                                   LPDWORD,
                                   sockaddr*,
                                   LPINT,
                                   LPWSAOVERLAPPED,
                                   LPWSAOVERLAPPED_COMPLETION_ROUTINE);
using WsaGetOverlappedResultFn =
    BOOL(WSAAPI*)(SOCKET, LPWSAOVERLAPPED, LPDWORD, BOOL, LPDWORD);
using SendToFn = int(WSAAPI*)(SOCKET, const char*, int, int, const sockaddr*, int);
using WsaSendToFn = int(WSAAPI*)(SOCKET,
                                 LPWSABUF,
                                 DWORD,
                                 LPDWORD,
                                 DWORD,
                                 const sockaddr*,
                                 int,
                                 LPWSAOVERLAPPED,
                                 LPWSAOVERLAPPED_COMPLETION_ROUTINE);

using CreateProcessInternalWFn = BOOL(WINAPI*)(HANDLE,
                                               LPCWSTR,
                                               LPWSTR,
                                               LPSECURITY_ATTRIBUTES,
                                               LPSECURITY_ATTRIBUTES,
                                               BOOL,
                                               DWORD,
                                               LPVOID,
                                               LPCWSTR,
                                               LPSTARTUPINFOW,
                                               LPPROCESS_INFORMATION,
                                               PHANDLE);

using CreateProcessWFn = BOOL(WINAPI*)(LPCWSTR,
                                       LPWSTR,
                                       LPSECURITY_ATTRIBUTES,
                                       LPSECURITY_ATTRIBUTES,
                                       BOOL,
                                       DWORD,
                                       LPVOID,
                                       LPCWSTR,
                                       LPSTARTUPINFOW,
                                       LPPROCESS_INFORMATION);

using GetPeerNameFn = int(WSAAPI*)(SOCKET, sockaddr*, int*);
using CloseSocketFn = int(WSAAPI*)(SOCKET);
using GetAddrInfoAFn = int(WSAAPI*)(PCSTR, PCSTR, const ADDRINFOA*, PADDRINFOA*);
using GetAddrInfoWFn = int(WSAAPI*)(PCWSTR, PCWSTR, const ADDRINFOW*, PADDRINFOW*);
using GetAddrInfoExWFn = int(WSAAPI*)(PCWSTR,
                                      PCWSTR,
                                      DWORD,
                                      LPGUID,
                                      const ADDRINFOEXW*,
                                      PADDRINFOEXW*,
                                      timeval*,
                                      LPOVERLAPPED,
                                      LPLOOKUPSERVICE_COMPLETION_ROUTINE,
                                      LPHANDLE);
using ResumeThreadFn = DWORD(WINAPI*)(HANDLE);
using NtResumeThreadFn = LONG(NTAPI*)(HANDLE, PULONG);
using NtResumeProcessFn = LONG(NTAPI*)(HANDLE);
using CompareObjectHandlesFn = BOOL(WINAPI*)(HANDLE, HANDLE);
using UpdateProcThreadAttributeFn = BOOL(WINAPI*)(LPPROC_THREAD_ATTRIBUTE_LIST,
                                                  DWORD,
                                                  DWORD_PTR,
                                                  PVOID,
                                                  SIZE_T,
                                                  PVOID,
                                                  PSIZE_T);
using WinHttpGetIeProxyConfigFn =
    BOOL(WINAPI*)(AppFlowWinHttpCurrentUserIeProxyConfig*);

HMODULE g_self_module = nullptr;
std::atomic<bool> g_initialized{false};
AppFlowConfigBlock g_config = {};
HANDLE g_stats_mapping = nullptr;
AppFlowStatsBlock* g_stats = nullptr;
HANDLE g_fake_ip_mapping = nullptr;
AppFlowFakeIpTable* g_fake_ip_table = nullptr;

X64Detour g_detour_connect;
X64Detour g_detour_wsaconnect;
X64Detour g_detour_wsaioctl;
X64Detour g_detour_send;
X64Detour g_detour_wsasend;
X64Detour g_detour_recv;
X64Detour g_detour_recvfrom;
X64Detour g_detour_wsarecv;
X64Detour g_detour_wsarecvfrom;
X64Detour g_detour_wsagetoverlappedresult;
X64Detour g_detour_sendto;
X64Detour g_detour_wsasendto;
X64Detour g_detour_getpeername;
X64Detour g_detour_closesocket;
X64Detour g_detour_getaddrinfo_a;
X64Detour g_detour_getaddrinfo_w;
X64Detour g_detour_getaddrinfo_ex_w;
X64Detour g_detour_create_process_internal_w;
X64Detour g_detour_create_process_w;
X64Detour g_detour_resume_thread;
X64Detour g_detour_nt_resume_thread;
X64Detour g_detour_nt_resume_process;
X64Detour g_detour_update_proc_thread_attribute;
X64Detour g_detour_winhttp_ie_proxy;

ConnectFn g_orig_connect = nullptr;
WsaConnectFn g_orig_wsaconnect = nullptr;
WsaIoctlFn g_orig_wsaioctl = nullptr;
SendFn g_orig_send = nullptr;
WsaSendFn g_orig_wsasend = nullptr;
RecvFn g_orig_recv = nullptr;
RecvFromFn g_orig_recvfrom = nullptr;
WsaRecvFn g_orig_wsarecv = nullptr;
WsaRecvFromFn g_orig_wsarecvfrom = nullptr;
WsaGetOverlappedResultFn g_orig_wsagetoverlappedresult = nullptr;
SendToFn g_orig_sendto = nullptr;
WsaSendToFn g_orig_wsasendto = nullptr;
GetPeerNameFn g_orig_getpeername = nullptr;
CloseSocketFn g_orig_closesocket = nullptr;
GetAddrInfoAFn g_orig_getaddrinfo_a = nullptr;
GetAddrInfoWFn g_orig_getaddrinfo_w = nullptr;
GetAddrInfoExWFn g_orig_getaddrinfo_ex_w = nullptr;
CreateProcessInternalWFn g_orig_create_process_internal_w = nullptr;
CreateProcessWFn g_orig_create_process_w = nullptr;
ResumeThreadFn g_orig_resume_thread = nullptr;
NtResumeThreadFn g_orig_nt_resume_thread = nullptr;
NtResumeProcessFn g_orig_nt_resume_process = nullptr;
CompareObjectHandlesFn g_compare_object_handles = nullptr;
UpdateProcThreadAttributeFn g_orig_update_proc_thread_attribute = nullptr;
WinHttpGetIeProxyConfigFn g_orig_winhttp_ie_proxy = nullptr;

std::mutex g_connectex_mu;
LPFN_CONNECTEX g_orig_connectex = nullptr;

// Original remote peer addresses for proxied sockets so getpeername() returns
// the real remote endpoint rather than 127.0.0.1:<socksPort>.
struct StoredPeerAddr {
  sockaddr_storage addr;
  int len;
};
std::mutex g_peers_mu;
std::unordered_map<SOCKET, StoredPeerAddr> g_proxied_peers;

// Recently resolved IP -> hostname mapping from getaddrinfo/GetAddrInfoW so
// SOCKS5 CONNECT can send ATYP=DOMAINNAME (defeating local DNS poisoning when
// TUN/System Proxy are disabled and showing real hostnames in Mihomo).
struct DnsCacheEntry {
  std::string host;
  ULONGLONG expires_ms;
};
std::mutex g_dns_mu;
std::unordered_map<std::string, DnsCacheEntry> g_dns_cache;

// Suspended child processes created by callers that explicitly passed
// CREATE_SUSPENDED (such as Chromium/Edge/Antigravity sandbox brokers). We
// defer APC enrollment until ResumeThread / NtResumeThread / NtResumeProcess
// so the parent finishes SetThreadToken(initial_token) and Job setup first.
// Holding both duplicated hProcess and hThread pins both PID and TID in the
// Windows kernel until enrollment or cleanup completes, preventing TID-reuse
// collisions with internal threads created later in the parent process.
enum class PendingEnrollState {
  kPending,
  kDone,
  kFailed,
};

struct PendingSuspendedChild {
  DWORD pid = 0;
  DWORD tid = 0;
  HANDLE hProcess = nullptr;
  HANDLE hThread = nullptr;
  std::wstring imagePath;

  std::mutex enroll_mu;
  PendingEnrollState state = PendingEnrollState::kPending;
  DWORD failure_win32_error = ERROR_ACCESS_DENIED;

  ~PendingSuspendedChild() {
    if (hThread != nullptr) {
      CloseHandle(hThread);
      hThread = nullptr;
    }
    if (hProcess != nullptr) {
      CloseHandle(hProcess);
      hProcess = nullptr;
    }
  }
};
std::mutex g_pending_children_mu;
std::atomic<size_t> g_pending_children_count{0};
std::unordered_map<DWORD, std::shared_ptr<PendingSuspendedChild>>
    g_pending_suspended_children;
thread_local bool t_in_resume_hook = false;

std::string IpKeyFromSockaddr(const sockaddr* addr) {
  if (addr == nullptr) return {};
  if (addr->sa_family == AF_INET) {
    const auto* sin = reinterpret_cast<const sockaddr_in*>(addr);
    return std::string("4:") +
           std::string(reinterpret_cast<const char*>(&sin->sin_addr), 4);
  }
  if (addr->sa_family == AF_INET6) {
    const auto* sin6 = reinterpret_cast<const sockaddr_in6*>(addr);
    if (IN6_IS_ADDR_V4MAPPED(&sin6->sin6_addr)) {
      return std::string("4:") +
             std::string(
                 reinterpret_cast<const char*>(sin6->sin6_addr.u.Byte + 12), 4);
    }
    return std::string("6:") +
           std::string(reinterpret_cast<const char*>(&sin6->sin6_addr), 16);
  }
  return {};
}

bool IsLikelyDomainName(const std::string& host) {
  if (host.empty() || host.size() > 253) return false;
  in_addr v4 = {};
  in6_addr v6 = {};
  if (inet_pton(AF_INET, host.c_str(), &v4) == 1 ||
      inet_pton(AF_INET6, host.c_str(), &v6) == 1) {
    return false;
  }
  return host.find('.') != std::string::npos;
}

std::string NormalizeDomainLower(const std::string& raw) {
  std::string out;
  out.reserve(raw.size());
  for (char ch : raw) {
    if (ch >= 'A' && ch <= 'Z') {
      out.push_back(static_cast<char>(ch - 'A' + 'a'));
    } else {
      out.push_back(ch);
    }
  }
  while (!out.empty() && out.back() == '.') {
    out.pop_back();
  }
  return out;
}

bool ShouldAssignFakeIp(const std::string& raw_host, std::string* norm_out) {
  const std::string host = NormalizeDomainLower(raw_host);
  if (!IsLikelyDomainName(host)) return false;
  auto ends_with = [&](const char* suffix) {
    const size_t slen = strlen(suffix);
    return host.size() >= slen &&
           host.compare(host.size() - slen, slen, suffix) == 0;
  };
  if (host == "localhost" || ends_with(".localhost") || ends_with(".local") ||
      ends_with(".lan") || ends_with(".internal") || ends_with(".home.arpa") ||
      ends_with(".in-addr.arpa") || ends_with(".ip6.arpa")) {
    return false;
  }
  *norm_out = host;
  return true;
}

bool IsAppFlowFakeIpv4HostOrder(uint32_t ip_host_order) {
  if ((ip_host_order & 0xFFFF0000u) != 0x7FFF0000u) {
    return false;
  }
  const uint32_t slot = ip_host_order & 0xFFFFu;
  return slot >= 1u && slot <= appflow::kFakeIpPoolSize;
}

// Allocates or reuses a synthetic 127.255.x.y Fake-IP in the per-session shared
// table so every process in the session resolves domains instantly with zero
// local DNS leak and translates Fake-IP -> domain in RunSocks5Handshake.
bool AllocateFakeIpForDomain(const std::string& domain,
                             uint32_t* out_ipv4_host_order) {
  if (g_fake_ip_table == nullptr ||
      g_fake_ip_table->magic != appflow::kProtocolMagic ||
      domain.empty() || domain.size() >= appflow::kMaxFakeDomainChars) {
    return false;
  }

  std::lock_guard<std::mutex> lock(g_dns_mu);
  const LONG count = g_fake_ip_table->nextSlot;
  const uint32_t scan_limit =
      (count <= 0)
          ? 0u
          : static_cast<uint32_t>(
                count > static_cast<LONG>(appflow::kFakeIpPoolSize)
                    ? static_cast<LONG>(appflow::kFakeIpPoolSize)
                    : count);
  for (uint32_t i = 1; i <= scan_limit; ++i) {
    if (_stricmp(g_fake_ip_table->entries[i].domain, domain.c_str()) == 0) {
      *out_ipv4_host_order = 0x7FFF0000u | i;
      return true;
    }
  }

  const LONG seq = InterlockedIncrement(&g_fake_ip_table->nextSlot);
  const uint32_t slot =
      (static_cast<uint32_t>(seq - 1) % appflow::kFakeIpPoolSize) + 1u;
  strncpy_s(g_fake_ip_table->entries[slot].domain, appflow::kMaxFakeDomainChars,
            domain.c_str(), _TRUNCATE);
  *out_ipv4_host_order = 0x7FFF0000u | slot;
  return true;
}

std::string LookupFakeIpDomain(const sockaddr* addr) {
  if (addr == nullptr || g_fake_ip_table == nullptr ||
      g_fake_ip_table->magic != appflow::kProtocolMagic) {
    return {};
  }
  uint32_t ip_host = 0;
  if (addr->sa_family == AF_INET) {
    ip_host = ntohl(reinterpret_cast<const sockaddr_in*>(addr)->sin_addr.s_addr);
  } else if (addr->sa_family == AF_INET6) {
    const auto* sin6 = reinterpret_cast<const sockaddr_in6*>(addr);
    if (!IN6_IS_ADDR_V4MAPPED(&sin6->sin6_addr)) {
      return {};
    }
    const uint8_t* b = sin6->sin6_addr.u.Byte;
    ip_host = (static_cast<uint32_t>(b[12]) << 24) |
              (static_cast<uint32_t>(b[13]) << 16) |
              (static_cast<uint32_t>(b[14]) << 8) |
              static_cast<uint32_t>(b[15]);
  } else {
    return {};
  }
  if (!IsAppFlowFakeIpv4HostOrder(ip_host)) {
    return {};
  }
  const uint32_t slot = ip_host & 0xFFFFu;
  const char* dom = g_fake_ip_table->entries[slot].domain;
  if (dom[0] == '\0') {
    return {};
  }
  return std::string(dom, strnlen(dom, appflow::kMaxFakeDomainChars - 1));
}

void FormatIpv4HostOrderA(uint32_t ip, char* buf, size_t len) {
  snprintf(buf, len, "%u.%u.%u.%u", (ip >> 24) & 0xFFu, (ip >> 16) & 0xFFu,
           (ip >> 8) & 0xFFu, ip & 0xFFu);
}

void FormatIpv4HostOrderW(uint32_t ip, wchar_t* buf, size_t len) {
  swprintf_s(buf, len, L"%u.%u.%u.%u", (ip >> 24) & 0xFFu, (ip >> 16) & 0xFFu,
             (ip >> 8) & 0xFFu, ip & 0xFFu);
}

void RecordDnsResolution(const std::string& host, const sockaddr* addr) {
  if (!IsLikelyDomainName(host)) return;
  const std::string key = IpKeyFromSockaddr(addr);
  if (key.empty()) return;
  const ULONGLONG now = GetTickCount64();
  std::lock_guard<std::mutex> lock(g_dns_mu);
  if (g_dns_cache.size() > 1024) {
    for (auto it = g_dns_cache.begin(); it != g_dns_cache.end();) {
      if (it->second.expires_ms <= now) {
        it = g_dns_cache.erase(it);
      } else {
        ++it;
      }
    }
    if (g_dns_cache.size() > 1024) {
      g_dns_cache.clear();
    }
  }
  g_dns_cache[key] = DnsCacheEntry{host, now + 120000ULL};
}

std::string LookupDnsDomain(const sockaddr* addr) {
  const std::string fake_dom = LookupFakeIpDomain(addr);
  if (!fake_dom.empty()) {
    return fake_dom;
  }
  const std::string key = IpKeyFromSockaddr(addr);
  if (key.empty()) return {};
  const ULONGLONG now = GetTickCount64();
  std::lock_guard<std::mutex> lock(g_dns_mu);
  auto it = g_dns_cache.find(key);
  if (it == g_dns_cache.end() || it->second.expires_ms <= now) {
    return {};
  }
  return it->second.host;
}

uint16_t GetSockaddrPortHostOrder(const sockaddr* addr, int addr_len) {
  if (addr == nullptr) return 0;
  if (addr->sa_family == AF_INET &&
      addr_len >= static_cast<int>(sizeof(sockaddr_in))) {
    return ntohs(reinterpret_cast<const sockaddr_in*>(addr)->sin_port);
  }
  if (addr->sa_family == AF_INET6 &&
      addr_len >= static_cast<int>(sizeof(sockaddr_in6))) {
    return ntohs(reinterpret_cast<const sockaddr_in6*>(addr)->sin6_port);
  }
  return 0;
}

// Persistent ring buffer for sanitized mitigation policy values passed to
// UpdateProcThreadAttribute (Windows requires lpValue to remain valid until
// DeleteProcThreadAttributeList).
std::mutex g_mitigation_mu;
constexpr size_t kMitigationRingSize = 512;
constexpr size_t kMaxMitigationQwords = 4;
std::array<std::array<uint64_t, kMaxMitigationQwords>, kMitigationRingSize>
    g_mitigation_ring = {};
size_t g_mitigation_ring_idx = 0;

// Per-process SOCKS5 UDP ASSOCIATE control sockets & proxied UDP state.
struct ProxiedUdpSocket {
  bool connected = false;
  sockaddr_storage orig_remote = {};
  int orig_remote_len = 0;
  bool is_ipv6 = false;
  // Maps remote UDP port (network byte order) -> last Fake-IPv4 (host order)
  // sent on an unconnected UDP socket so replies arriving with resolved real
  // IPv4 from Mihomo map back to the Fake-IP the caller expects.
  std::unordered_map<uint16_t, uint32_t> fake_ip_by_port;
};

struct PendingUdpOverlapped {
  SOCKET sock = INVALID_SOCKET;
  bool is_recv = false;
  bool is_connected_udp = false;
  sockaddr_storage connected_remote = {};
  int connected_remote_len = 0;
  std::vector<uint8_t> staging;
  WSABUF staging_buf = {};
  std::vector<WSABUF> caller_bufs;
  sockaddr* caller_from = nullptr;
  LPINT caller_from_len = nullptr;
  sockaddr_storage relay_from = {};
  int relay_from_len = sizeof(sockaddr_storage);
  size_t send_header_len = 0;
};

std::mutex g_udp_mu;
std::atomic<uint32_t> g_udp_socket_count{0};
std::unordered_map<SOCKET, ProxiedUdpSocket> g_udp_sockets;
std::unordered_map<LPOVERLAPPED, std::unique_ptr<PendingUdpOverlapped>>
    g_pending_udp_ov;

std::mutex g_udp_assoc_mu;
SOCKET g_udp_assoc_ctrl_v4 = INVALID_SOCKET;
uint16_t g_udp_relay_port_v4 = 0;
SOCKET g_udp_assoc_ctrl_v6 = INVALID_SOCKET;
uint16_t g_udp_relay_port_v6 = 0;

void RememberProxiedPeer(SOCKET s, const sockaddr* addr, int len) {
  if (addr == nullptr || len <= 0 ||
      len > static_cast<int>(sizeof(sockaddr_storage))) {
    return;
  }
  StoredPeerAddr entry = {};
  std::memcpy(&entry.addr, addr, static_cast<size_t>(len));
  entry.len = len;
  std::lock_guard<std::mutex> lock(g_peers_mu);
  g_proxied_peers[s] = entry;
}

void ForgetProxiedPeer(SOCKET s) {
  {
    std::lock_guard<std::mutex> lock(g_peers_mu);
    g_proxied_peers.erase(s);
  }
  if (g_udp_socket_count.load(std::memory_order_relaxed) > 0) {
    std::lock_guard<std::mutex> ulock(g_udp_mu);
    if (g_udp_sockets.erase(s) > 0) {
      g_udp_socket_count.store(static_cast<uint32_t>(g_udp_sockets.size()),
                               std::memory_order_release);
    }
    for (auto it = g_pending_udp_ov.begin(); it != g_pending_udp_ov.end();) {
      if (it->second && it->second->sock == s) {
        it = g_pending_udp_ov.erase(it);
      } else {
        ++it;
      }
    }
  }
}

bool IsLoopbackOrUnspecified(const sockaddr* addr, int addr_len);

bool IsLocalOrMulticastUdpAddr(const sockaddr* addr, int addr_len) {
  if (IsLoopbackOrUnspecified(addr, addr_len)) {
    return true;
  }
  if (addr->sa_family == AF_INET &&
      addr_len >= static_cast<int>(sizeof(sockaddr_in))) {
    const uint32_t ip =
        ntohl(reinterpret_cast<const sockaddr_in*>(addr)->sin_addr.s_addr);
    // Multicast (224.0.0.0/4: mDNS 224.0.0.251, SSDP 239.255.255.250),
    // broadcast (255.255.255.255), link-local (169.254.0.0/16), and local
    // subnet broadcast (.255 on private RFC1918 ranges).
    if ((ip & 0xF0000000u) == 0xE0000000u || ip == 0xFFFFFFFFu ||
        (ip & 0xFFFF0000u) == 0xA9FE0000u) {
      return true;
    }
    const bool is_rfc1918 = (ip & 0xFF000000u) == 0x0A000000u ||
                            (ip & 0xFFF00000u) == 0xAC100000u ||
                            (ip & 0xFFFF0000u) == 0xC0A80000u;
    if (is_rfc1918 && (ip & 0xFFu) == 0xFFu) {
      return true;
    }
    return false;
  }
  if (addr->sa_family == AF_INET6 &&
      addr_len >= static_cast<int>(sizeof(sockaddr_in6))) {
    const auto* sin6 = reinterpret_cast<const sockaddr_in6*>(addr);
    const uint8_t* b = sin6->sin6_addr.u.Byte;
    if (IN6_IS_ADDR_V4MAPPED(&sin6->sin6_addr)) {
      const uint32_t ip = (static_cast<uint32_t>(b[12]) << 24) |
                          (static_cast<uint32_t>(b[13]) << 16) |
                          (static_cast<uint32_t>(b[14]) << 8) |
                          static_cast<uint32_t>(b[15]);
      if ((ip & 0xF0000000u) == 0xE0000000u || ip == 0xFFFFFFFFu ||
          (ip & 0xFFFF0000u) == 0xA9FE0000u) {
        return true;
      }
      return false;
    }
    // IPv6 multicast (ff00::/8) and link-local (fe80::/10).
    if (b[0] == 0xFF || (b[0] == 0xFE && (b[1] & 0xC0) == 0x80)) {
      return true;
    }
    return false;
  }
  return true;
}

thread_local bool t_in_socket_hook = false;
thread_local bool t_in_process_hook = false;

void IncProxiedTcp() {
  if (g_stats != nullptr) {
    InterlockedIncrement64(&g_stats->proxiedTcpCount);
  }
}

void IncBlockedTcp() {
  if (g_stats != nullptr) {
    InterlockedIncrement64(&g_stats->blockedTcpCount);
  }
}

void IncUncoveredUdp() {
  if (g_stats != nullptr) {
    InterlockedIncrement64(&g_stats->uncoveredUdpCount);
  }
}

bool IsExcludedPid(DWORD pid) {
  if (pid == g_config.controllerPid) {
    return true;
  }
  const uint32_t count =
      (g_config.excludedPidCount <= appflow::kMaxExcludedPids)
          ? g_config.excludedPidCount
          : static_cast<uint32_t>(appflow::kMaxExcludedPids);
  for (uint32_t i = 0; i < count; ++i) {
    if (g_config.excludedPids[i] == pid) {
      return true;
    }
  }
  return false;
}

bool IsLoopbackOrUnspecified(const sockaddr* addr, int addr_len) {
  if (addr == nullptr) {
    return true;
  }
  if (addr->sa_family == AF_INET &&
      addr_len >= static_cast<int>(sizeof(sockaddr_in))) {
    const auto* sin = reinterpret_cast<const sockaddr_in*>(addr);
    const uint32_t ip = ntohl(sin->sin_addr.s_addr);
    // 127.255.0.1..127.255.15.255 is our synthetic Fake-IP pool and MUST be
    // intercepted and translated to SOCKS5 ATYP=DOMAINNAME, NOT bypassed!
    if (IsAppFlowFakeIpv4HostOrder(ip)) {
      return false;
    }
    if (ip == 0 || (ip & 0xFF000000u) == 0x7F000000u) {
      return true;
    }
    return false;
  }
  if (addr->sa_family == AF_INET6 &&
      addr_len >= static_cast<int>(sizeof(sockaddr_in6))) {
    const auto* sin6 = reinterpret_cast<const sockaddr_in6*>(addr);
    if (IN6_IS_ADDR_LOOPBACK(&sin6->sin6_addr) ||
        IN6_IS_ADDR_UNSPECIFIED(&sin6->sin6_addr)) {
      return true;
    }
    if (IN6_IS_ADDR_V4MAPPED(&sin6->sin6_addr)) {
      const uint8_t* b = sin6->sin6_addr.u.Byte;
      const uint32_t ip = (static_cast<uint32_t>(b[12]) << 24) |
                          (static_cast<uint32_t>(b[13]) << 16) |
                          (static_cast<uint32_t>(b[14]) << 8) |
                          static_cast<uint32_t>(b[15]);
      if (IsAppFlowFakeIpv4HostOrder(ip)) {
        return false;
      }
      if (b[12] == 127 || (b[12] == 0 && b[13] == 0 && b[14] == 0 && b[15] == 0)) {
        return true;
      }
    }
    return false;
  }
  return true;
}

bool GetSocketType(SOCKET s, int* out_type) {
  int opt_len = sizeof(int);
  return getsockopt(s, SOL_SOCKET, SO_TYPE,
                    reinterpret_cast<char*>(out_type), &opt_len) == 0;
}

bool BuildLoopbackProxyAddr(const sockaddr* orig_addr,
                            sockaddr_storage* out_proxy,
                            int* out_len) {
  std::memset(out_proxy, 0, sizeof(*out_proxy));
  if (orig_addr->sa_family == AF_INET) {
    if (g_config.socksPortV4 == 0) {
      return false;
    }
    auto* sin = reinterpret_cast<sockaddr_in*>(out_proxy);
    sin->sin_family = AF_INET;
    sin->sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    sin->sin_port = htons(g_config.socksPortV4);
    *out_len = sizeof(sockaddr_in);
    return true;
  }
  if (orig_addr->sa_family == AF_INET6) {
    const auto* orig6 = reinterpret_cast<const sockaddr_in6*>(orig_addr);
    auto* sin6 = reinterpret_cast<sockaddr_in6*>(out_proxy);
    sin6->sin6_family = AF_INET6;
    if (IN6_IS_ADDR_V4MAPPED(&orig6->sin6_addr) && g_config.socksPortV4 != 0) {
      // Connect via IPv4-mapped loopback on a dual-stack AF_INET6 socket.
      sin6->sin6_addr.u.Byte[10] = 0xFF;
      sin6->sin6_addr.u.Byte[11] = 0xFF;
      sin6->sin6_addr.u.Byte[12] = 127;
      sin6->sin6_addr.u.Byte[13] = 0;
      sin6->sin6_addr.u.Byte[14] = 0;
      sin6->sin6_addr.u.Byte[15] = 1;
      sin6->sin6_port = htons(g_config.socksPortV4);
      *out_len = sizeof(sockaddr_in6);
      return true;
    }
    if (g_config.socksPortV6 != 0) {
      sin6->sin6_addr = in6addr_loopback;
      sin6->sin6_port = htons(g_config.socksPortV6);
      *out_len = sizeof(sockaddr_in6);
      return true;
    }
    return false;
  }
  return false;
}

// Wait for socket readability or writability with bounded timeout.
bool WaitSocketReady(SOCKET s, bool for_write, int timeout_ms) {
  fd_set fds;
  fd_set err_fds;
  FD_ZERO(&fds);
  FD_ZERO(&err_fds);
  FD_SET(s, &fds);
  FD_SET(s, &err_fds);

  timeval tv = {};
  tv.tv_sec = timeout_ms / 1000;
  tv.tv_usec = (timeout_ms % 1000) * 1000;

  const int rc =
      select(0, for_write ? nullptr : &fds, for_write ? &fds : nullptr, &err_fds, &tv);
  if (rc <= 0 || FD_ISSET(s, &err_fds)) {
    return false;
  }
  return FD_ISSET(s, &fds) != 0;
}

bool SendAllSelect(SOCKET s, const uint8_t* data, size_t len, int timeout_ms) {
  size_t sent = 0;
  const ULONGLONG deadline = GetTickCount64() + static_cast<ULONGLONG>(timeout_ms);
  while (sent < len) {
    const int rc = send(s, reinterpret_cast<const char*>(data + sent),
                        static_cast<int>(len - sent), 0);
    if (rc > 0) {
      sent += static_cast<size_t>(rc);
      continue;
    }
    const int err = WSAGetLastError();
    if (err == WSAEWOULDBLOCK) {
      const ULONGLONG now = GetTickCount64();
      if (now >= deadline) {
        return false;
      }
      if (!WaitSocketReady(s, true, static_cast<int>(deadline - now))) {
        return false;
      }
      continue;
    }
    return false;
  }
  return true;
}

bool RecvAllSelect(SOCKET s, uint8_t* data, size_t len, int timeout_ms) {
  size_t got = 0;
  const ULONGLONG deadline = GetTickCount64() + static_cast<ULONGLONG>(timeout_ms);
  while (got < len) {
    const int rc = recv(s, reinterpret_cast<char*>(data + got),
                        static_cast<int>(len - got), 0);
    if (rc > 0) {
      got += static_cast<size_t>(rc);
      continue;
    }
    if (rc == 0) {
      return false;
    }
    const int err = WSAGetLastError();
    if (err == WSAEWOULDBLOCK) {
      const ULONGLONG now = GetTickCount64();
      if (now >= deadline) {
        return false;
      }
      if (!WaitSocketReady(s, false, static_cast<int>(deadline - now))) {
        return false;
      }
      continue;
    }
    return false;
  }
  return true;
}

// Overlapped I/O helper that sets bit 0 of hEvent so completions do NOT post
// spurious packets to an application's IOCP associated with the socket.
bool SendAllOverlappedSilent(SOCKET s,
                             const uint8_t* data,
                             size_t len,
                             DWORD timeout_ms) {
  HANDLE ev = CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (ev == nullptr) {
    return false;
  }
  bool ok = true;
  size_t sent = 0;
  while (sent < len) {
    ResetEvent(ev);
    WSAOVERLAPPED ov = {};
    ov.hEvent = reinterpret_cast<HANDLE>(reinterpret_cast<uintptr_t>(ev) | 1u);
    WSABUF buf = {};
    buf.buf = const_cast<char*>(reinterpret_cast<const char*>(data + sent));
    buf.len = static_cast<ULONG>(len - sent);
    DWORD xfer = 0;
    const int rc = WSASend(s, &buf, 1, &xfer, 0, &ov, nullptr);
    if (rc == SOCKET_ERROR) {
      if (WSAGetLastError() != WSA_IO_PENDING) {
        ok = false;
        break;
      }
      if (WaitForSingleObject(ev, timeout_ms) != WAIT_OBJECT_0) {
        CancelIoEx(reinterpret_cast<HANDLE>(s), &ov);
        ok = false;
        break;
      }
      DWORD flags = 0;
      if (!WSAGetOverlappedResult(s, &ov, &xfer, FALSE, &flags) || xfer == 0) {
        ok = false;
        break;
      }
    }
    if (xfer == 0) {
      ok = false;
      break;
    }
    sent += xfer;
  }
  CloseHandle(ev);
  return ok;
}

bool RecvAllOverlappedSilent(SOCKET s,
                             uint8_t* data,
                             size_t len,
                             DWORD timeout_ms) {
  HANDLE ev = CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (ev == nullptr) {
    return false;
  }
  bool ok = true;
  size_t got = 0;
  while (got < len) {
    ResetEvent(ev);
    WSAOVERLAPPED ov = {};
    ov.hEvent = reinterpret_cast<HANDLE>(reinterpret_cast<uintptr_t>(ev) | 1u);
    WSABUF buf = {};
    buf.buf = reinterpret_cast<char*>(data + got);
    buf.len = static_cast<ULONG>(len - got);
    DWORD xfer = 0;
    DWORD flags = 0;
    const int rc = WSARecv(s, &buf, 1, &xfer, &flags, &ov, nullptr);
    if (rc == SOCKET_ERROR) {
      if (WSAGetLastError() != WSA_IO_PENDING) {
        ok = false;
        break;
      }
      if (WaitForSingleObject(ev, timeout_ms) != WAIT_OBJECT_0) {
        CancelIoEx(reinterpret_cast<HANDLE>(s), &ov);
        ok = false;
        break;
      }
      if (!WSAGetOverlappedResult(s, &ov, &xfer, FALSE, &flags) || xfer == 0) {
        ok = false;
        break;
      }
    }
    if (xfer == 0) {
      ok = false;
      break;
    }
    got += xfer;
  }
  CloseHandle(ev);
  return ok;
}

int MapSocks5ReplyToWsaError(uint8_t rep) {
  switch (rep) {
    case 0x02:
      return WSAEACCES;
    case 0x03:
      return WSAENETUNREACH;
    case 0x04:
      return WSAEHOSTUNREACH;
    case 0x05:
      return WSAECONNREFUSED;
    case 0x06:
      return WSAETIMEDOUT;
    default:
      return WSAECONNREFUSED;
  }
}

// Performs RFC 1928 + RFC 1929 SOCKS5 handshake on an already-connected
// loopback socket to the session's private Mihomo inbound.
bool RunSocks5Handshake(SOCKET s,
                        const sockaddr* orig_addr,
                        bool overlapped_silent,
                        int* out_wsa_error) {
  auto send_fn = [&](const uint8_t* p, size_t n, int timeout_ms) -> bool {
    return overlapped_silent
               ? SendAllOverlappedSilent(s, p, n, static_cast<DWORD>(timeout_ms))
               : SendAllSelect(s, p, n, timeout_ms);
  };
  auto recv_fn = [&](uint8_t* p, size_t n, int timeout_ms) -> bool {
    return overlapped_silent
               ? RecvAllOverlappedSilent(s, p, n, static_cast<DWORD>(timeout_ms))
               : RecvAllSelect(s, p, n, timeout_ms);
  };

  // 1. Method negotiation: username/password auth (0x02) required.
  const uint8_t greeting[3] = {0x05, 0x01, 0x02};
  if (!send_fn(greeting, sizeof(greeting), 3000)) {
    *out_wsa_error = WSAECONNREFUSED;
    return false;
  }
  uint8_t choice[2] = {};
  if (!recv_fn(choice, sizeof(choice), 3000) || choice[0] != 0x05 ||
      choice[1] != 0x02) {
    *out_wsa_error = WSAEACCES;
    return false;
  }

  // 2. Username/password subnegotiation (RFC 1929).
  const size_t ulen = strnlen(g_config.username, appflow::kMaxCredChars - 1);
  const size_t plen = strnlen(g_config.password, appflow::kMaxCredChars - 1);
  uint8_t auth_pkt[3 + appflow::kMaxCredChars * 2] = {};
  size_t auth_len = 0;
  auth_pkt[auth_len++] = 0x01;
  auth_pkt[auth_len++] = static_cast<uint8_t>(ulen);
  std::memcpy(auth_pkt + auth_len, g_config.username, ulen);
  auth_len += ulen;
  auth_pkt[auth_len++] = static_cast<uint8_t>(plen);
  std::memcpy(auth_pkt + auth_len, g_config.password, plen);
  auth_len += plen;

  if (!send_fn(auth_pkt, auth_len, 3000)) {
    *out_wsa_error = WSAECONNREFUSED;
    return false;
  }
  uint8_t auth_reply[2] = {};
  if (!recv_fn(auth_reply, sizeof(auth_reply), 3000) || auth_reply[1] != 0x00) {
    *out_wsa_error = WSAEACCES;
    return false;
  }

  // 3. CONNECT request: prefer cached domain name (ATYP=0x03) so Mihomo
  // performs remote DNS resolution through SpecialProxy (immune to local DNS
  // poisoning even when TUN/System Proxy are off), falling back to raw IP.
  uint8_t req[4 + 256 + 2] = {};
  size_t req_len = 0;
  req[req_len++] = 0x05;
  req[req_len++] = 0x01;  // CONNECT
  req[req_len++] = 0x00;

  const std::string domain = LookupDnsDomain(orig_addr);
  if (!domain.empty() && domain.size() <= 253 &&
      (orig_addr->sa_family == AF_INET || orig_addr->sa_family == AF_INET6)) {
    const uint16_t port_net =
        (orig_addr->sa_family == AF_INET)
            ? reinterpret_cast<const sockaddr_in*>(orig_addr)->sin_port
            : reinterpret_cast<const sockaddr_in6*>(orig_addr)->sin6_port;
    req[req_len++] = 0x03;  // DOMAINNAME
    req[req_len++] = static_cast<uint8_t>(domain.size());
    std::memcpy(req + req_len, domain.data(), domain.size());
    req_len += domain.size();
    std::memcpy(req + req_len, &port_net, 2);
    req_len += 2;
  } else if (orig_addr->sa_family == AF_INET) {
    const auto* sin = reinterpret_cast<const sockaddr_in*>(orig_addr);
    req[req_len++] = 0x01;  // IPv4
    std::memcpy(req + req_len, &sin->sin_addr, 4);
    req_len += 4;
    std::memcpy(req + req_len, &sin->sin_port, 2);
    req_len += 2;
  } else if (orig_addr->sa_family == AF_INET6) {
    const auto* sin6 = reinterpret_cast<const sockaddr_in6*>(orig_addr);
    if (IN6_IS_ADDR_V4MAPPED(&sin6->sin6_addr)) {
      req[req_len++] = 0x01;  // Unwrap IPv4-mapped IPv6 to clean IPv4 target.
      std::memcpy(req + req_len, sin6->sin6_addr.u.Byte + 12, 4);
      req_len += 4;
    } else {
      req[req_len++] = 0x04;  // IPv6
      std::memcpy(req + req_len, &sin6->sin6_addr, 16);
      req_len += 16;
    }
    std::memcpy(req + req_len, &sin6->sin6_port, 2);
    req_len += 2;
  } else {
    *out_wsa_error = WSAEAFNOSUPPORT;
    return false;
  }

  if (!send_fn(req, req_len, 5000)) {
    *out_wsa_error = WSAECONNREFUSED;
    return false;
  }

  uint8_t hdr[4] = {};
  if (!recv_fn(hdr, sizeof(hdr), 15000) || hdr[0] != 0x05) {
    *out_wsa_error = WSAECONNREFUSED;
    return false;
  }

  size_t tail_len = 0;
  if (hdr[3] == 0x01) {
    tail_len = 4 + 2;
  } else if (hdr[3] == 0x04) {
    tail_len = 16 + 2;
  } else if (hdr[3] == 0x03) {
    uint8_t dlen = 0;
    if (!recv_fn(&dlen, 1, 3000)) {
      *out_wsa_error = WSAECONNREFUSED;
      return false;
    }
    tail_len = static_cast<size_t>(dlen) + 2;
  } else {
    *out_wsa_error = WSAECONNREFUSED;
    return false;
  }

  uint8_t discard[260] = {};
  if (tail_len > sizeof(discard) || !recv_fn(discard, tail_len, 3000)) {
    *out_wsa_error = WSAECONNREFUSED;
    return false;
  }

  if (hdr[1] != 0x00) {
    *out_wsa_error = MapSocks5ReplyToWsaError(hdr[1]);
    return false;
  }
  return true;
}

// Establishes (or reuses) a per-process authenticated SOCKS5 UDP ASSOCIATE
// control channel to Mihomo's private loopback listener.
bool EnsureUdpAssociateReady(bool ipv6, uint16_t* out_relay_port) {
  if (g_orig_connect == nullptr || g_orig_send == nullptr ||
      g_orig_recv == nullptr || g_orig_closesocket == nullptr) {
    return false;
  }
  std::lock_guard<std::mutex> lock(g_udp_assoc_mu);
  SOCKET& ctrl = ipv6 ? g_udp_assoc_ctrl_v6 : g_udp_assoc_ctrl_v4;
  uint16_t& relay_port = ipv6 ? g_udp_relay_port_v6 : g_udp_relay_port_v4;
  const uint16_t target_port =
      ipv6 ? g_config.socksPortV6 : g_config.socksPortV4;
  if (target_port == 0) {
    return false;
  }
  if (ctrl != INVALID_SOCKET && relay_port != 0) {
    // Verify control socket is still open (non-blocking peek).
    u_long nb = 1;
    ioctlsocket(ctrl, FIONBIO, &nb);
    char peek_b = 0;
    const int prc = g_orig_recv(ctrl, &peek_b, 1, MSG_PEEK);
    if (prc > 0 || (prc == SOCKET_ERROR && WSAGetLastError() == WSAEWOULDBLOCK)) {
      *out_relay_port = relay_port;
      return true;
    }
    g_orig_closesocket(ctrl);
    ctrl = INVALID_SOCKET;
    relay_port = 0;
  }

  SOCKET s = socket(ipv6 ? AF_INET6 : AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if (s == INVALID_SOCKET) {
    return false;
  }
  const DWORD to_ms = 3000;
  setsockopt(s, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&to_ms),
             sizeof(to_ms));
  setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, reinterpret_cast<const char*>(&to_ms),
             sizeof(to_ms));

  sockaddr_storage proxy_addr = {};
  int proxy_len = 0;
  if (ipv6) {
    auto* sin6 = reinterpret_cast<sockaddr_in6*>(&proxy_addr);
    sin6->sin6_family = AF_INET6;
    sin6->sin6_addr = in6addr_loopback;
    sin6->sin6_port = htons(target_port);
    proxy_len = sizeof(sockaddr_in6);
  } else {
    auto* sin = reinterpret_cast<sockaddr_in*>(&proxy_addr);
    sin->sin_family = AF_INET;
    sin->sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    sin->sin_port = htons(target_port);
    proxy_len = sizeof(sockaddr_in);
  }

  auto raw_send = [&](const uint8_t* data, size_t len) -> bool {
    size_t sent = 0;
    while (sent < len) {
      const int rc = g_orig_send(s, reinterpret_cast<const char*>(data + sent),
                                 static_cast<int>(len - sent), 0);
      if (rc <= 0) return false;
      sent += static_cast<size_t>(rc);
    }
    return true;
  };
  auto raw_recv = [&](uint8_t* data, size_t len) -> bool {
    size_t got = 0;
    while (got < len) {
      const int rc = g_orig_recv(s, reinterpret_cast<char*>(data + got),
                                 static_cast<int>(len - got), 0);
      if (rc <= 0) return false;
      got += static_cast<size_t>(rc);
    }
    return true;
  };

  if (g_orig_connect(s, reinterpret_cast<const sockaddr*>(&proxy_addr),
                     proxy_len) != 0) {
    g_orig_closesocket(s);
    return false;
  }

  const uint8_t greeting[3] = {0x05, 0x01, 0x02};
  uint8_t choice[2] = {};
  if (!raw_send(greeting, sizeof(greeting)) ||
      !raw_recv(choice, sizeof(choice)) || choice[0] != 0x05 ||
      choice[1] != 0x02) {
    g_orig_closesocket(s);
    return false;
  }

  const size_t ulen = strnlen(g_config.username, appflow::kMaxCredChars - 1);
  const size_t plen = strnlen(g_config.password, appflow::kMaxCredChars - 1);
  uint8_t auth_pkt[3 + appflow::kMaxCredChars * 2] = {};
  size_t auth_len = 0;
  auth_pkt[auth_len++] = 0x01;
  auth_pkt[auth_len++] = static_cast<uint8_t>(ulen);
  std::memcpy(auth_pkt + auth_len, g_config.username, ulen);
  auth_len += ulen;
  auth_pkt[auth_len++] = static_cast<uint8_t>(plen);
  std::memcpy(auth_pkt + auth_len, g_config.password, plen);
  auth_len += plen;
  uint8_t auth_rep[2] = {};
  if (!raw_send(auth_pkt, auth_len) || !raw_recv(auth_rep, sizeof(auth_rep)) ||
      auth_rep[1] != 0x00) {
    g_orig_closesocket(s);
    return false;
  }

  // CMD = 0x03 (UDP ASSOCIATE) with 0.0.0.0:0 (or [::]:0).
  uint8_t req[22] = {};
  size_t req_len = 0;
  req[req_len++] = 0x05;
  req[req_len++] = 0x03;  // UDP ASSOCIATE
  req[req_len++] = 0x00;
  if (ipv6) {
    req[req_len++] = 0x04;
    req_len += 18;
  } else {
    req[req_len++] = 0x01;
    req_len += 6;
  }
  uint8_t hdr[4] = {};
  if (!raw_send(req, req_len) || !raw_recv(hdr, sizeof(hdr)) ||
      hdr[0] != 0x05 || hdr[1] != 0x00) {
    g_orig_closesocket(s);
    return false;
  }
  uint16_t bound_port = target_port;
  if (hdr[3] == 0x01) {
    uint8_t tail[6] = {};
    if (!raw_recv(tail, sizeof(tail))) {
      g_orig_closesocket(s);
      return false;
    }
    const uint16_t p = static_cast<uint16_t>((tail[4] << 8) | tail[5]);
    if (p != 0) bound_port = p;
  } else if (hdr[3] == 0x04) {
    uint8_t tail[18] = {};
    if (!raw_recv(tail, sizeof(tail))) {
      g_orig_closesocket(s);
      return false;
    }
    const uint16_t p = static_cast<uint16_t>((tail[16] << 8) | tail[17]);
    if (p != 0) bound_port = p;
  } else {
    g_orig_closesocket(s);
    return false;
  }

  ctrl = s;
  relay_port = bound_port;
  *out_relay_port = relay_port;
  return true;
}

bool BuildLoopbackUdpRelayAddr(const sockaddr* orig_dst,
                               sockaddr_storage* out_relay,
                               int* out_len) {
  std::memset(out_relay, 0, sizeof(*out_relay));
  if (orig_dst->sa_family == AF_INET) {
    uint16_t port = 0;
    if (!EnsureUdpAssociateReady(false, &port)) {
      return false;
    }
    auto* sin = reinterpret_cast<sockaddr_in*>(out_relay);
    sin->sin_family = AF_INET;
    sin->sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    sin->sin_port = htons(port);
    *out_len = sizeof(sockaddr_in);
    return true;
  }
  if (orig_dst->sa_family == AF_INET6) {
    const auto* orig6 = reinterpret_cast<const sockaddr_in6*>(orig_dst);
    auto* sin6 = reinterpret_cast<sockaddr_in6*>(out_relay);
    sin6->sin6_family = AF_INET6;
    if (IN6_IS_ADDR_V4MAPPED(&orig6->sin6_addr)) {
      uint16_t port = 0;
      if (!EnsureUdpAssociateReady(false, &port)) {
        return false;
      }
      sin6->sin6_addr.u.Byte[10] = 0xFF;
      sin6->sin6_addr.u.Byte[11] = 0xFF;
      sin6->sin6_addr.u.Byte[12] = 127;
      sin6->sin6_addr.u.Byte[13] = 0;
      sin6->sin6_addr.u.Byte[14] = 0;
      sin6->sin6_addr.u.Byte[15] = 1;
      sin6->sin6_port = htons(port);
      *out_len = sizeof(sockaddr_in6);
      return true;
    }
    uint16_t port6 = 0;
    if (!EnsureUdpAssociateReady(true, &port6)) {
      return false;
    }
    sin6->sin6_addr = in6addr_loopback;
    sin6->sin6_port = htons(port6);
    *out_len = sizeof(sockaddr_in6);
    return true;
  }
  return false;
}

bool BuildSocks5UdpHeader(const sockaddr* dst,
                          int dst_len,
                          uint8_t* out_hdr,
                          size_t* out_len) {
  if (dst == nullptr || out_hdr == nullptr || out_len == nullptr) {
    return false;
  }
  size_t pos = 0;
  out_hdr[pos++] = 0x00;
  out_hdr[pos++] = 0x00;
  out_hdr[pos++] = 0x00;  // FRAG = 0

  const std::string domain = LookupDnsDomain(dst);
  if (!domain.empty() && domain.size() <= 253 &&
      (dst->sa_family == AF_INET || dst->sa_family == AF_INET6)) {
    const uint16_t port_net =
        (dst->sa_family == AF_INET)
            ? reinterpret_cast<const sockaddr_in*>(dst)->sin_port
            : reinterpret_cast<const sockaddr_in6*>(dst)->sin6_port;
    out_hdr[pos++] = 0x03;  // DOMAINNAME
    out_hdr[pos++] = static_cast<uint8_t>(domain.size());
    std::memcpy(out_hdr + pos, domain.data(), domain.size());
    pos += domain.size();
    std::memcpy(out_hdr + pos, &port_net, 2);
    pos += 2;
    *out_len = pos;
    return true;
  }
  if (dst->sa_family == AF_INET &&
      dst_len >= static_cast<int>(sizeof(sockaddr_in))) {
    const auto* sin = reinterpret_cast<const sockaddr_in*>(dst);
    out_hdr[pos++] = 0x01;
    std::memcpy(out_hdr + pos, &sin->sin_addr, 4);
    pos += 4;
    std::memcpy(out_hdr + pos, &sin->sin_port, 2);
    pos += 2;
    *out_len = pos;
    return true;
  }
  if (dst->sa_family == AF_INET6 &&
      dst_len >= static_cast<int>(sizeof(sockaddr_in6))) {
    const auto* sin6 = reinterpret_cast<const sockaddr_in6*>(dst);
    if (IN6_IS_ADDR_V4MAPPED(&sin6->sin6_addr)) {
      out_hdr[pos++] = 0x01;
      std::memcpy(out_hdr + pos, sin6->sin6_addr.u.Byte + 12, 4);
      pos += 4;
    } else {
      out_hdr[pos++] = 0x04;
      std::memcpy(out_hdr + pos, &sin6->sin6_addr, 16);
      pos += 16;
    }
    std::memcpy(out_hdr + pos, &sin6->sin6_port, 2);
    pos += 2;
    *out_len = pos;
    return true;
  }
  return false;
}

bool ParseSocks5UdpHeader(const uint8_t* pkt,
                          size_t pkt_len,
                          size_t* out_hdr_len,
                          sockaddr_storage* out_src,
                          int* out_src_len) {
  if (pkt == nullptr || pkt_len < 10 || pkt[0] != 0x00 || pkt[1] != 0x00) {
    return false;
  }
  const uint8_t atyp = pkt[3];
  std::memset(out_src, 0, sizeof(*out_src));
  if (atyp == 0x01) {
    if (pkt_len < 10) return false;
    auto* sin = reinterpret_cast<sockaddr_in*>(out_src);
    sin->sin_family = AF_INET;
    std::memcpy(&sin->sin_addr, pkt + 4, 4);
    std::memcpy(&sin->sin_port, pkt + 8, 2);
    *out_src_len = sizeof(sockaddr_in);
    *out_hdr_len = 10;
    return true;
  }
  if (atyp == 0x04) {
    if (pkt_len < 22) return false;
    auto* sin6 = reinterpret_cast<sockaddr_in6*>(out_src);
    sin6->sin6_family = AF_INET6;
    std::memcpy(&sin6->sin6_addr, pkt + 4, 16);
    std::memcpy(&sin6->sin6_port, pkt + 20, 2);
    *out_src_len = sizeof(sockaddr_in6);
    *out_hdr_len = 22;
    return true;
  }
  if (atyp == 0x03) {
    if (pkt_len < 7) return false;
    const size_t dlen = pkt[4];
    if (pkt_len < 5 + dlen + 2) return false;
    std::string dom(reinterpret_cast<const char*>(pkt + 5), dlen);
    uint32_t fake_ip = 0;
    auto* sin = reinterpret_cast<sockaddr_in*>(out_src);
    sin->sin_family = AF_INET;
    if (AllocateFakeIpForDomain(NormalizeDomainLower(dom), &fake_ip)) {
      sin->sin_addr.s_addr = htonl(fake_ip);
    } else {
      sin->sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    }
    std::memcpy(&sin->sin_port, pkt + 5 + dlen, 2);
    *out_src_len = sizeof(sockaddr_in);
    *out_hdr_len = 5 + dlen + 2;
    return true;
  }
  return false;
}

void CopyPayloadToWsaBufs(const uint8_t* payload,
                          size_t payload_len,
                          const std::vector<WSABUF>& bufs) {
  size_t copied = 0;
  for (const auto& b : bufs) {
    if (copied >= payload_len) break;
    if (b.buf == nullptr || b.len == 0) continue;
    const size_t chunk = std::min<size_t>(b.len, payload_len - copied);
    std::memcpy(b.buf, payload + copied, chunk);
    copied += chunk;
  }
}

void CopyAddrToCaller(const sockaddr_storage& src,
                      int src_len,
                      sockaddr* dst,
                      LPINT dst_len) {
  if (dst == nullptr || dst_len == nullptr || *dst_len <= 0) {
    return;
  }
  const int to_copy = std::min<int>(*dst_len, src_len);
  std::memcpy(dst, &src, static_cast<size_t>(to_copy));
  *dst_len = src_len;
}

bool TryGetProxiedUdpSocket(SOCKET s, ProxiedUdpSocket* out) {
  if (g_udp_socket_count.load(std::memory_order_relaxed) == 0) {
    return false;
  }
  std::lock_guard<std::mutex> lock(g_udp_mu);
  auto it = g_udp_sockets.find(s);
  if (it == g_udp_sockets.end()) {
    return false;
  }
  *out = it->second;
  return true;
}

void RecordUnconnectedFakeIpDest(SOCKET s, const sockaddr* to, int tolen) {
  if (to == nullptr || to->sa_family != AF_INET ||
      tolen < static_cast<int>(sizeof(sockaddr_in))) {
    return;
  }
  const auto* sin = reinterpret_cast<const sockaddr_in*>(to);
  const uint32_t ip_host = ntohl(sin->sin_addr.s_addr);
  if (!IsAppFlowFakeIpv4HostOrder(ip_host)) {
    return;
  }
  std::lock_guard<std::mutex> lock(g_udp_mu);
  auto it = g_udp_sockets.find(s);
  if (it != g_udp_sockets.end()) {
    it->second.fake_ip_by_port[sin->sin_port] = ip_host;
  }
}

void RemapFakeIpUdpReplySource(SOCKET s,
                               const ProxiedUdpSocket* known_info,
                               sockaddr_storage* src,
                               int* src_len) {
  if (known_info != nullptr && known_info->connected &&
      known_info->orig_remote_len > 0) {
    *src = known_info->orig_remote;
    *src_len = known_info->orig_remote_len;
    return;
  }
  if (src->ss_family != AF_INET) {
    return;
  }
  auto* sin = reinterpret_cast<sockaddr_in*>(src);
  std::lock_guard<std::mutex> lock(g_udp_mu);
  auto it = g_udp_sockets.find(s);
  if (it == g_udp_sockets.end()) {
    return;
  }
  if (it->second.connected && it->second.orig_remote_len > 0) {
    *src = it->second.orig_remote;
    *src_len = it->second.orig_remote_len;
    return;
  }
  auto pit = it->second.fake_ip_by_port.find(sin->sin_port);
  if (pit != it->second.fake_ip_by_port.end()) {
    sin->sin_addr.s_addr = htonl(pit->second);
  }
}

void RegisterProxiedUdpSocket(SOCKET s, const ProxiedUdpSocket& info) {
  std::lock_guard<std::mutex> lock(g_udp_mu);
  g_udp_sockets[s] = info;
  g_udp_socket_count.store(static_cast<uint32_t>(g_udp_sockets.size()),
                           std::memory_order_release);
}

int RouteUdpConnect(SOCKET s,
                    const sockaddr* name,
                    int namelen,
                    bool via_wsa_connect,
                    LPWSABUF caller_data,
                    LPWSABUF callee_data,
                    LPQOS sqos,
                    LPQOS gqos) {
  if (IsLocalOrMulticastUdpAddr(name, namelen)) {
    return via_wsa_connect
               ? g_orig_wsaconnect(s, name, namelen, caller_data, callee_data,
                                   sqos, gqos)
               : g_orig_connect(s, name, namelen);
  }
  const uint16_t dst_port = GetSockaddrPortHostOrder(name, namelen);
  if (dst_port == 53) {
    // Force raw UDP:53 DNS clients (e.g. Chromium DnsClient) to fall back to
    // GetAddrInfoW -> our shared Fake-IP DNS (127.255.x.x) -> Mihomo remote DNS.
    WSASetLastError(WSAECONNREFUSED);
    return SOCKET_ERROR;
  }

  sockaddr_storage relay_addr = {};
  int relay_len = 0;
  if (!BuildLoopbackUdpRelayAddr(name, &relay_addr, &relay_len)) {
    IncUncoveredUdp();
    WSASetLastError(WSAECONNREFUSED);
    return SOCKET_ERROR;
  }

  const int rc = via_wsa_connect
                     ? g_orig_wsaconnect(
                           s, reinterpret_cast<const sockaddr*>(&relay_addr),
                           relay_len, caller_data, callee_data, sqos, gqos)
                     : g_orig_connect(
                           s, reinterpret_cast<const sockaddr*>(&relay_addr),
                           relay_len);
  if (rc == 0) {
    ProxiedUdpSocket info = {};
    info.connected = true;
    info.orig_remote_len =
        std::min<int>(namelen, static_cast<int>(sizeof(sockaddr_storage)));
    std::memcpy(&info.orig_remote, name,
                static_cast<size_t>(info.orig_remote_len));
    info.is_ipv6 = (name->sa_family == AF_INET6);
    RegisterProxiedUdpSocket(s, info);
    RememberProxiedPeer(s, name, namelen);
  }
  return rc;
}

bool CallControlPipe(ControlMsgType type,
                     DWORD subject_pid,
                     uint64_t child_process_handle,
                     uint64_t child_thread_handle,
                     const wchar_t* image_path,
                     DWORD win32_error,
                     ControlReply* reply_out) {
  ControlRequest req = {};
  req.magic = appflow::kProtocolMagic;
  req.version = appflow::kProtocolVersion;
  req.type = static_cast<uint32_t>(type);
  req.senderPid = GetCurrentProcessId();
  req.subjectPid = subject_pid;
  req.win32Error = win32_error;
  req.childProcessHandle = child_process_handle;
  req.childThreadHandle = child_thread_handle;
  std::memcpy(req.authToken, g_config.authToken, sizeof(req.authToken));
  if (image_path != nullptr) {
    wcsncpy_s(req.imagePath, appflow::kMaxPathChars, image_path, _TRUNCATE);
  }

  ControlReply reply = {};
  DWORD bytes_read = 0;

  // Retry briefly if pipe instances are transiently busy under concurrent spawns.
  for (int attempt = 0; attempt < 20; ++attempt) {
    if (CallNamedPipeW(g_config.pipeName,
                       &req,
                       sizeof(req),
                       &reply,
                       sizeof(reply),
                       &bytes_read,
                       10000)) {
      if (bytes_read == sizeof(reply) &&
          reply.magic == appflow::kProtocolMagic &&
          reply.version == appflow::kProtocolVersion) {
        if (reply_out != nullptr) {
          *reply_out = reply;
        }
        return true;
      }
      return false;
    }
    const DWORD err = GetLastError();
    if (err == ERROR_PIPE_BUSY) {
      WaitNamedPipeW(g_config.pipeName, 500);
      continue;
    }
    return false;
  }
  return false;
}

int RouteTcpConnect(SOCKET s,
                    const sockaddr* name,
                    int namelen,
                    bool via_wsa_connect,
                    LPWSABUF caller_data,
                    LPWSABUF callee_data,
                    LPQOS sqos,
                    LPQOS gqos) {
  sockaddr_storage proxy_addr = {};
  int proxy_len = 0;
  if (!BuildLoopbackProxyAddr(name, &proxy_addr, &proxy_len)) {
    IncBlockedTcp();
    WSASetLastError(WSAEAFNOSUPPORT);
    return SOCKET_ERROR;
  }

  int rc = via_wsa_connect
               ? g_orig_wsaconnect(s,
                                   reinterpret_cast<const sockaddr*>(&proxy_addr),
                                   proxy_len,
                                   caller_data,
                                   callee_data,
                                   sqos,
                                   gqos)
               : g_orig_connect(s,
                                reinterpret_cast<const sockaddr*>(&proxy_addr),
                                proxy_len);
  bool was_nonblocking = false;
  if (rc == SOCKET_ERROR) {
    const int err = WSAGetLastError();
    if (err != WSAEWOULDBLOCK) {
      IncBlockedTcp();
      WSASetLastError(WSAECONNREFUSED);
      return SOCKET_ERROR;
    }
    was_nonblocking = true;
    // Wait for local loopback TCP handshake to finish (<1ms normally).
    if (!WaitSocketReady(s, true, 3000)) {
      IncBlockedTcp();
      WSASetLastError(WSAECONNREFUSED);
      return SOCKET_ERROR;
    }
    int so_err = 0;
    int so_len = sizeof(so_err);
    if (getsockopt(s, SOL_SOCKET, SO_ERROR, reinterpret_cast<char*>(&so_err),
                   &so_len) != 0 ||
        so_err != 0) {
      IncBlockedTcp();
      WSASetLastError(WSAECONNREFUSED);
      return SOCKET_ERROR;
    }
  }

  int wsa_err = WSAECONNREFUSED;
  if (!RunSocks5Handshake(s, name, false, &wsa_err)) {
    shutdown(s, SD_BOTH);
    IncBlockedTcp();
    WSASetLastError(wsa_err);
    return SOCKET_ERROR;
  }

  RememberProxiedPeer(s, name, namelen);
  IncProxiedTcp();
  if (was_nonblocking) {
    // Non-blocking sockets (notably Chromium/Edge TCPSocketWin which calls
    // WSAEventSelect(..., FD_CONNECT) and hits NOTREACHED() if connect()
    // returns 0!) expect SOCKET_ERROR + WSAEWOULDBLOCK. The loopback TCP
    // connect has already signaled FD_CONNECT / writability with SO_ERROR==0.
    WSASetLastError(WSAEWOULDBLOCK);
    return SOCKET_ERROR;
  }
  return 0;
}

int WSAAPI HookedConnect(SOCKET s, const sockaddr* name, int namelen) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook) {
    return g_orig_connect(s, name, namelen);
  }
  if (IsLoopbackOrUnspecified(name, namelen)) {
    ForgetProxiedPeer(s);
    return g_orig_connect(s, name, namelen);
  }

  int sock_type = 0;
  if (!GetSocketType(s, &sock_type)) {
    return g_orig_connect(s, name, namelen);
  }
  if (sock_type == SOCK_DGRAM) {
    t_in_socket_hook = true;
    const int rc = RouteUdpConnect(
        s, name, namelen, false, nullptr, nullptr, nullptr, nullptr);
    t_in_socket_hook = false;
    return rc;
  }
  if (sock_type != SOCK_STREAM) {
    return g_orig_connect(s, name, namelen);
  }

  t_in_socket_hook = true;
  const int rc = RouteTcpConnect(
      s, name, namelen, false, nullptr, nullptr, nullptr, nullptr);
  t_in_socket_hook = false;
  return rc;
}

int WSAAPI HookedWsaConnect(SOCKET s,
                            const sockaddr* name,
                            int namelen,
                            LPWSABUF lpCallerData,
                            LPWSABUF lpCalleeData,
                            LPQOS lpSQOS,
                            LPQOS lpGQOS) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook) {
    return g_orig_wsaconnect(
        s, name, namelen, lpCallerData, lpCalleeData, lpSQOS, lpGQOS);
  }
  if (IsLoopbackOrUnspecified(name, namelen)) {
    ForgetProxiedPeer(s);
    return g_orig_wsaconnect(
        s, name, namelen, lpCallerData, lpCalleeData, lpSQOS, lpGQOS);
  }

  int sock_type = 0;
  if (!GetSocketType(s, &sock_type)) {
    return g_orig_wsaconnect(
        s, name, namelen, lpCallerData, lpCalleeData, lpSQOS, lpGQOS);
  }
  if (sock_type == SOCK_DGRAM) {
    t_in_socket_hook = true;
    const int rc = RouteUdpConnect(
        s, name, namelen, true, lpCallerData, lpCalleeData, lpSQOS, lpGQOS);
    t_in_socket_hook = false;
    return rc;
  }
  if (sock_type != SOCK_STREAM) {
    return g_orig_wsaconnect(
        s, name, namelen, lpCallerData, lpCalleeData, lpSQOS, lpGQOS);
  }

  t_in_socket_hook = true;
  const int rc = RouteTcpConnect(
      s, name, namelen, true, lpCallerData, lpCalleeData, lpSQOS, lpGQOS);
  t_in_socket_hook = false;
  return rc;
}

BOOL PASCAL HookedConnectEx(SOCKET s,
                            const sockaddr* name,
                            int namelen,
                            PVOID lpSendBuffer,
                            DWORD dwSendDataLength,
                            LPDWORD lpdwBytesSent,
                            LPOVERLAPPED lpOverlapped) {
  LPFN_CONNECTEX orig_fn = nullptr;
  {
    std::lock_guard<std::mutex> lock(g_connectex_mu);
    orig_fn = g_orig_connectex;
  }
  if (orig_fn == nullptr) {
    WSASetLastError(WSAEOPNOTSUPP);
    return FALSE;
  }

  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      IsLoopbackOrUnspecified(name, namelen)) {
    return orig_fn(s, name, namelen, lpSendBuffer, dwSendDataLength,
                   lpdwBytesSent, lpOverlapped);
  }

  int sock_type = 0;
  if (!GetSocketType(s, &sock_type) || sock_type != SOCK_STREAM) {
    return orig_fn(s, name, namelen, lpSendBuffer, dwSendDataLength,
                   lpdwBytesSent, lpOverlapped);
  }

  sockaddr_storage proxy_addr = {};
  int proxy_len = 0;
  if (!BuildLoopbackProxyAddr(name, &proxy_addr, &proxy_len)) {
    IncBlockedTcp();
    WSASetLastError(WSAEAFNOSUPPORT);
    return FALSE;
  }

  t_in_socket_hook = true;

  // Step 1: Connect to the loopback Mihomo inbound using a silent internal
  // OVERLAPPED (bit 0 set on hEvent so IOCP does not see our internal phase).
  HANDLE ev = CreateEventW(nullptr, TRUE, FALSE, nullptr);
  if (ev == nullptr) {
    t_in_socket_hook = false;
    IncBlockedTcp();
    WSASetLastError(WSAECONNREFUSED);
    return FALSE;
  }

  WSAOVERLAPPED internal_ov = {};
  internal_ov.hEvent =
      reinterpret_cast<HANDLE>(reinterpret_cast<uintptr_t>(ev) | 1u);
  DWORD dummy_sent = 0;
  BOOL conn_ok = orig_fn(s,
                         reinterpret_cast<const sockaddr*>(&proxy_addr),
                         proxy_len,
                         nullptr,
                         0,
                         &dummy_sent,
                         &internal_ov);
  if (!conn_ok) {
    if (WSAGetLastError() != WSA_IO_PENDING ||
        WaitForSingleObject(ev, 3000) != WAIT_OBJECT_0) {
      CancelIoEx(reinterpret_cast<HANDLE>(s), &internal_ov);
      CloseHandle(ev);
      t_in_socket_hook = false;
      IncBlockedTcp();
      WSASetLastError(WSAECONNREFUSED);
      return FALSE;
    }
    DWORD flags = 0;
    if (!WSAGetOverlappedResult(s, &internal_ov, &dummy_sent, FALSE, &flags)) {
      CloseHandle(ev);
      t_in_socket_hook = false;
      IncBlockedTcp();
      WSASetLastError(WSAECONNREFUSED);
      return FALSE;
    }
  }
  CloseHandle(ev);

  // Step 2: Run RFC 1928 + RFC 1929 SOCKS5 handshake silently on the socket.
  int wsa_err = WSAECONNREFUSED;
  if (!RunSocks5Handshake(s, name, true, &wsa_err)) {
    shutdown(s, SD_BOTH);
    t_in_socket_hook = false;
    IncBlockedTcp();
    WSASetLastError(wsa_err);
    return FALSE;
  }

  // Mirror ConnectEx semantics so getpeername/getsockname report the proxied
  // peer instead of failing with WSAENOTCONN.
  setsockopt(s, SOL_SOCKET, SO_UPDATE_CONNECT_CONTEXT, nullptr, 0);

  RememberProxiedPeer(s, name, namelen);
  IncProxiedTcp();

  // Step 3: Deliver native overlapped/IOCP completion to the caller via WSASend
  // (sending initial buffer if supplied, or a 0-byte send otherwise).
  WSABUF final_buf = {};
  final_buf.buf =
      (lpSendBuffer != nullptr && dwSendDataLength > 0)
          ? reinterpret_cast<char*>(lpSendBuffer)
          : reinterpret_cast<char*>(&final_buf);
  final_buf.len =
      (lpSendBuffer != nullptr && dwSendDataLength > 0) ? dwSendDataLength : 0;

  DWORD sent_bytes = 0;
  const int send_rc =
      WSASend(s, &final_buf, 1, &sent_bytes, 0, lpOverlapped, nullptr);
  t_in_socket_hook = false;

  if (lpdwBytesSent != nullptr) {
    *lpdwBytesSent = sent_bytes;
  }
  if (send_rc == 0) {
    return TRUE;
  }
  // WSA_IO_PENDING is the standard async return for ConnectEx (FALSE + pending).
  return FALSE;
}

int WSAAPI HookedWsaIoctl(SOCKET s,
                          DWORD dwIoControlCode,
                          LPVOID lpvInBuffer,
                          DWORD cbInBuffer,
                          LPVOID lpvOutBuffer,
                          DWORD cbOutBuffer,
                          LPDWORD lpcbBytesReturned,
                          LPWSAOVERLAPPED lpOverlapped,
                          LPWSAOVERLAPPED_COMPLETION_ROUTINE lpCompletionRoutine) {
  const int rc = g_orig_wsaioctl(s,
                                 dwIoControlCode,
                                 lpvInBuffer,
                                 cbInBuffer,
                                 lpvOutBuffer,
                                 cbOutBuffer,
                                 lpcbBytesReturned,
                                 lpOverlapped,
                                 lpCompletionRoutine);
  if (rc == 0 && dwIoControlCode == SIO_GET_EXTENSION_FUNCTION_POINTER &&
      lpvInBuffer != nullptr && cbInBuffer >= sizeof(GUID) &&
      lpvOutBuffer != nullptr && cbOutBuffer >= sizeof(LPFN_CONNECTEX)) {
    static const GUID kGuidConnectEx = WSAID_CONNECTEX;
    if (std::memcmp(lpvInBuffer, &kGuidConnectEx, sizeof(GUID)) == 0) {
      auto* fn_slot = reinterpret_cast<LPFN_CONNECTEX*>(lpvOutBuffer);
      if (*fn_slot != nullptr && *fn_slot != &HookedConnectEx) {
        {
          std::lock_guard<std::mutex> lock(g_connectex_mu);
          if (g_orig_connectex == nullptr) {
            g_orig_connectex = *fn_slot;
          }
        }
        *fn_slot = &HookedConnectEx;
      }
    }
  }
  return rc;
}

int WSAAPI HookedSend(SOCKET s, const char* buf, int len, int flags) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      buf == nullptr || len < 0) {
    return g_orig_send(s, buf, len, flags);
  }
  ProxiedUdpSocket uinfo;
  if (!TryGetProxiedUdpSocket(s, &uinfo) || !uinfo.connected) {
    return g_orig_send(s, buf, len, flags);
  }

  uint8_t hdr[300] = {};
  size_t hdr_len = 0;
  if (!BuildSocks5UdpHeader(
          reinterpret_cast<const sockaddr*>(&uinfo.orig_remote),
          uinfo.orig_remote_len, hdr, &hdr_len)) {
    WSASetLastError(WSAEAFNOSUPPORT);
    return SOCKET_ERROR;
  }
  std::vector<uint8_t> pkt(hdr_len + static_cast<size_t>(len));
  std::memcpy(pkt.data(), hdr, hdr_len);
  if (len > 0) {
    std::memcpy(pkt.data() + hdr_len, buf, static_cast<size_t>(len));
  }
  t_in_socket_hook = true;
  const int rc = g_orig_send(s, reinterpret_cast<const char*>(pkt.data()),
                             static_cast<int>(pkt.size()), flags);
  t_in_socket_hook = false;
  if (rc == SOCKET_ERROR) {
    return SOCKET_ERROR;
  }
  return len;
}

int WSAAPI HookedWsaSend(SOCKET s,
                         LPWSABUF lpBuffers,
                         DWORD dwBufferCount,
                         LPDWORD lpNumberOfBytesSent,
                         DWORD dwFlags,
                         LPWSAOVERLAPPED lpOverlapped,
                         LPWSAOVERLAPPED_COMPLETION_ROUTINE lpCompletionRoutine) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      lpBuffers == nullptr || dwBufferCount == 0 ||
      lpCompletionRoutine != nullptr) {
    return g_orig_wsasend(s, lpBuffers, dwBufferCount, lpNumberOfBytesSent,
                          dwFlags, lpOverlapped, lpCompletionRoutine);
  }
  ProxiedUdpSocket uinfo;
  if (!TryGetProxiedUdpSocket(s, &uinfo) || !uinfo.connected) {
    return g_orig_wsasend(s, lpBuffers, dwBufferCount, lpNumberOfBytesSent,
                          dwFlags, lpOverlapped, lpCompletionRoutine);
  }

  uint8_t hdr[300] = {};
  size_t hdr_len = 0;
  if (!BuildSocks5UdpHeader(
          reinterpret_cast<const sockaddr*>(&uinfo.orig_remote),
          uinfo.orig_remote_len, hdr, &hdr_len)) {
    WSASetLastError(WSAEAFNOSUPPORT);
    return SOCKET_ERROR;
  }
  size_t payload_len = 0;
  for (DWORD i = 0; i < dwBufferCount; ++i) {
    payload_len += lpBuffers[i].len;
  }
  auto op = std::make_unique<PendingUdpOverlapped>();
  op->sock = s;
  op->is_recv = false;
  op->send_header_len = hdr_len;
  op->staging.resize(hdr_len + payload_len);
  std::memcpy(op->staging.data(), hdr, hdr_len);
  size_t off = hdr_len;
  for (DWORD i = 0; i < dwBufferCount; ++i) {
    if (lpBuffers[i].buf != nullptr && lpBuffers[i].len > 0) {
      std::memcpy(op->staging.data() + off, lpBuffers[i].buf, lpBuffers[i].len);
      off += lpBuffers[i].len;
    }
  }
  op->staging_buf.buf = reinterpret_cast<char*>(op->staging.data());
  op->staging_buf.len = static_cast<ULONG>(op->staging.size());

  DWORD raw_sent = 0;
  t_in_socket_hook = true;
  const int rc = g_orig_wsasend(s, &op->staging_buf, 1, &raw_sent, dwFlags,
                                lpOverlapped, nullptr);
  const int err = (rc == SOCKET_ERROR) ? WSAGetLastError() : 0;
  t_in_socket_hook = false;

  if (rc == 0) {
    if (lpNumberOfBytesSent != nullptr) {
      *lpNumberOfBytesSent = static_cast<DWORD>(payload_len);
    }
    return 0;
  }
  if (err == WSA_IO_PENDING && lpOverlapped != nullptr) {
    std::lock_guard<std::mutex> lock(g_udp_mu);
    g_pending_udp_ov[lpOverlapped] = std::move(op);
    WSASetLastError(WSA_IO_PENDING);
    return SOCKET_ERROR;
  }
  WSASetLastError(err);
  return SOCKET_ERROR;
}

int WSAAPI HookedRecv(SOCKET s, char* buf, int len, int flags) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      buf == nullptr || len <= 0) {
    return g_orig_recv(s, buf, len, flags);
  }
  ProxiedUdpSocket uinfo;
  if (!TryGetProxiedUdpSocket(s, &uinfo)) {
    return g_orig_recv(s, buf, len, flags);
  }

  std::vector<uint8_t> tmp(static_cast<size_t>(len) + 300);
  t_in_socket_hook = true;
  const int rc = g_orig_recv(s, reinterpret_cast<char*>(tmp.data()),
                             static_cast<int>(tmp.size()), flags);
  t_in_socket_hook = false;
  if (rc <= 0) {
    return rc;
  }
  size_t hdr_len = 0;
  sockaddr_storage src = {};
  int src_len = 0;
  if (!ParseSocks5UdpHeader(tmp.data(), static_cast<size_t>(rc), &hdr_len,
                            &src, &src_len)) {
    const int n = std::min<int>(rc, len);
    std::memcpy(buf, tmp.data(), static_cast<size_t>(n));
    return n;
  }
  const int payload_len =
      std::min<int>(static_cast<int>(static_cast<size_t>(rc) - hdr_len), len);
  if (payload_len > 0) {
    std::memcpy(buf, tmp.data() + hdr_len, static_cast<size_t>(payload_len));
  }
  return payload_len;
}

int WSAAPI HookedRecvFrom(SOCKET s,
                          char* buf,
                          int len,
                          int flags,
                          sockaddr* from,
                          int* fromlen) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      buf == nullptr || len <= 0) {
    return g_orig_recvfrom(s, buf, len, flags, from, fromlen);
  }
  ProxiedUdpSocket uinfo;
  if (!TryGetProxiedUdpSocket(s, &uinfo)) {
    return g_orig_recvfrom(s, buf, len, flags, from, fromlen);
  }

  std::vector<uint8_t> tmp(static_cast<size_t>(len) + 300);
  sockaddr_storage relay_from = {};
  int relay_from_len = sizeof(relay_from);
  t_in_socket_hook = true;
  const int rc = g_orig_recvfrom(s, reinterpret_cast<char*>(tmp.data()),
                                 static_cast<int>(tmp.size()), flags,
                                 reinterpret_cast<sockaddr*>(&relay_from),
                                 &relay_from_len);
  t_in_socket_hook = false;
  if (rc <= 0) {
    return rc;
  }
  size_t hdr_len = 0;
  sockaddr_storage src = {};
  int src_len = 0;
  if (!ParseSocks5UdpHeader(tmp.data(), static_cast<size_t>(rc), &hdr_len,
                            &src, &src_len)) {
    CopyAddrToCaller(relay_from, relay_from_len, from, fromlen);
    const int n = std::min<int>(rc, len);
    std::memcpy(buf, tmp.data(), static_cast<size_t>(n));
    return n;
  }
  RemapFakeIpUdpReplySource(s, &uinfo, &src, &src_len);
  CopyAddrToCaller(src, src_len, from, fromlen);
  const int payload_len =
      std::min<int>(static_cast<int>(static_cast<size_t>(rc) - hdr_len), len);
  if (payload_len > 0) {
    std::memcpy(buf, tmp.data() + hdr_len, static_cast<size_t>(payload_len));
  }
  return payload_len;
}

int WSAAPI HookedWsaRecv(SOCKET s,
                         LPWSABUF lpBuffers,
                         DWORD dwBufferCount,
                         LPDWORD lpNumberOfBytesRecvd,
                         LPDWORD lpFlags,
                         LPWSAOVERLAPPED lpOverlapped,
                         LPWSAOVERLAPPED_COMPLETION_ROUTINE lpCompletionRoutine) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      lpBuffers == nullptr || dwBufferCount == 0 ||
      lpCompletionRoutine != nullptr) {
    return g_orig_wsarecv(s, lpBuffers, dwBufferCount, lpNumberOfBytesRecvd,
                          lpFlags, lpOverlapped, lpCompletionRoutine);
  }
  ProxiedUdpSocket uinfo;
  if (!TryGetProxiedUdpSocket(s, &uinfo)) {
    return g_orig_wsarecv(s, lpBuffers, dwBufferCount, lpNumberOfBytesRecvd,
                          lpFlags, lpOverlapped, lpCompletionRoutine);
  }

  size_t total_len = 0;
  for (DWORD i = 0; i < dwBufferCount; ++i) {
    total_len += lpBuffers[i].len;
  }
  auto op = std::make_unique<PendingUdpOverlapped>();
  op->sock = s;
  op->is_recv = true;
  op->caller_bufs.assign(lpBuffers, lpBuffers + dwBufferCount);
  op->staging.resize(total_len + 300);
  op->staging_buf.buf = reinterpret_cast<char*>(op->staging.data());
  op->staging_buf.len = static_cast<ULONG>(op->staging.size());

  DWORD raw_recvd = 0;
  t_in_socket_hook = true;
  const int rc = g_orig_wsarecv(s, &op->staging_buf, 1, &raw_recvd, lpFlags,
                                lpOverlapped, nullptr);
  const int err = (rc == SOCKET_ERROR) ? WSAGetLastError() : 0;
  t_in_socket_hook = false;

  if (rc == 0) {
    size_t hdr_len = 0;
    sockaddr_storage src = {};
    int src_len = 0;
    size_t payload_len = raw_recvd;
    const uint8_t* payload_ptr = op->staging.data();
    if (ParseSocks5UdpHeader(op->staging.data(), raw_recvd, &hdr_len, &src,
                             &src_len)) {
      payload_ptr = op->staging.data() + hdr_len;
      payload_len = raw_recvd - hdr_len;
    }
    const size_t copied = std::min<size_t>(payload_len, total_len);
    CopyPayloadToWsaBufs(payload_ptr, copied, op->caller_bufs);
    if (lpNumberOfBytesRecvd != nullptr) {
      *lpNumberOfBytesRecvd = static_cast<DWORD>(copied);
    }
    return 0;
  }
  if (err == WSA_IO_PENDING && lpOverlapped != nullptr) {
    std::lock_guard<std::mutex> lock(g_udp_mu);
    g_pending_udp_ov[lpOverlapped] = std::move(op);
    WSASetLastError(WSA_IO_PENDING);
    return SOCKET_ERROR;
  }
  WSASetLastError(err);
  return SOCKET_ERROR;
}

int WSAAPI HookedWsaRecvFrom(
    SOCKET s,
    LPWSABUF lpBuffers,
    DWORD dwBufferCount,
    LPDWORD lpNumberOfBytesRecvd,
    LPDWORD lpFlags,
    sockaddr* lpFrom,
    LPINT lpFromlen,
    LPWSAOVERLAPPED lpOverlapped,
    LPWSAOVERLAPPED_COMPLETION_ROUTINE lpCompletionRoutine) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      lpBuffers == nullptr || dwBufferCount == 0 ||
      lpCompletionRoutine != nullptr) {
    return g_orig_wsarecvfrom(s, lpBuffers, dwBufferCount, lpNumberOfBytesRecvd,
                              lpFlags, lpFrom, lpFromlen, lpOverlapped,
                              lpCompletionRoutine);
  }
  ProxiedUdpSocket uinfo;
  if (!TryGetProxiedUdpSocket(s, &uinfo)) {
    return g_orig_wsarecvfrom(s, lpBuffers, dwBufferCount, lpNumberOfBytesRecvd,
                              lpFlags, lpFrom, lpFromlen, lpOverlapped,
                              lpCompletionRoutine);
  }

  size_t total_len = 0;
  for (DWORD i = 0; i < dwBufferCount; ++i) {
    total_len += lpBuffers[i].len;
  }
  auto op = std::make_unique<PendingUdpOverlapped>();
  op->sock = s;
  op->is_recv = true;
  op->is_connected_udp = uinfo.connected;
  if (uinfo.connected) {
    op->connected_remote = uinfo.orig_remote;
    op->connected_remote_len = uinfo.orig_remote_len;
  }
  op->caller_bufs.assign(lpBuffers, lpBuffers + dwBufferCount);
  op->caller_from = lpFrom;
  op->caller_from_len = lpFromlen;
  op->staging.resize(total_len + 300);
  op->staging_buf.buf = reinterpret_cast<char*>(op->staging.data());
  op->staging_buf.len = static_cast<ULONG>(op->staging.size());

  DWORD raw_recvd = 0;
  t_in_socket_hook = true;
  const int rc = g_orig_wsarecvfrom(
      s, &op->staging_buf, 1, &raw_recvd, lpFlags,
      lpFrom != nullptr ? reinterpret_cast<sockaddr*>(&op->relay_from) : nullptr,
      lpFrom != nullptr ? &op->relay_from_len : nullptr, lpOverlapped, nullptr);
  const int err = (rc == SOCKET_ERROR) ? WSAGetLastError() : 0;
  t_in_socket_hook = false;

  if (rc == 0) {
    size_t hdr_len = 0;
    sockaddr_storage src = {};
    int src_len = 0;
    size_t payload_len = raw_recvd;
    const uint8_t* payload_ptr = op->staging.data();
    if (ParseSocks5UdpHeader(op->staging.data(), raw_recvd, &hdr_len, &src,
                             &src_len)) {
      payload_ptr = op->staging.data() + hdr_len;
      payload_len = raw_recvd - hdr_len;
      RemapFakeIpUdpReplySource(s, &uinfo, &src, &src_len);
      CopyAddrToCaller(src, src_len, lpFrom, lpFromlen);
    } else if (lpFrom != nullptr) {
      CopyAddrToCaller(op->relay_from, op->relay_from_len, lpFrom, lpFromlen);
    }
    const size_t copied = std::min<size_t>(payload_len, total_len);
    CopyPayloadToWsaBufs(payload_ptr, copied, op->caller_bufs);
    if (lpNumberOfBytesRecvd != nullptr) {
      *lpNumberOfBytesRecvd = static_cast<DWORD>(copied);
    }
    return 0;
  }
  if (err == WSA_IO_PENDING && lpOverlapped != nullptr) {
    std::lock_guard<std::mutex> lock(g_udp_mu);
    g_pending_udp_ov[lpOverlapped] = std::move(op);
    WSASetLastError(WSA_IO_PENDING);
    return SOCKET_ERROR;
  }
  WSASetLastError(err);
  return SOCKET_ERROR;
}

BOOL WSAAPI HookedWsaGetOverlappedResult(SOCKET s,
                                         LPWSAOVERLAPPED lpOverlapped,
                                         LPDWORD lpcbTransfer,
                                         BOOL fWait,
                                         LPDWORD lpdwFlags) {
  const BOOL ok = g_orig_wsagetoverlappedresult(s, lpOverlapped, lpcbTransfer,
                                                fWait, lpdwFlags);
  if (lpOverlapped == nullptr ||
      g_udp_socket_count.load(std::memory_order_relaxed) == 0) {
    return ok;
  }
  const int err = ok ? 0 : WSAGetLastError();
  if (!ok && err == WSA_IO_INCOMPLETE) {
    return FALSE;
  }

  std::unique_ptr<PendingUdpOverlapped> op;
  {
    std::lock_guard<std::mutex> lock(g_udp_mu);
    auto it = g_pending_udp_ov.find(lpOverlapped);
    if (it != g_pending_udp_ov.end()) {
      op = std::move(it->second);
      g_pending_udp_ov.erase(it);
    }
  }
  if (!op) {
    if (!ok) WSASetLastError(err);
    return ok;
  }
  if (!ok) {
    WSASetLastError(err);
    return FALSE;
  }
  if (lpcbTransfer != nullptr) {
    if (op->is_recv) {
      const size_t raw_len = *lpcbTransfer;
      size_t hdr_len = 0;
      sockaddr_storage src = {};
      int src_len = 0;
      size_t payload_len = raw_len;
      const uint8_t* payload_ptr = op->staging.data();
      if (ParseSocks5UdpHeader(op->staging.data(), raw_len, &hdr_len, &src,
                               &src_len)) {
        payload_ptr = op->staging.data() + hdr_len;
        payload_len = raw_len - hdr_len;
        if (op->is_connected_udp && op->connected_remote_len > 0) {
          src = op->connected_remote;
          src_len = op->connected_remote_len;
        } else {
          RemapFakeIpUdpReplySource(op->sock, nullptr, &src, &src_len);
        }
        CopyAddrToCaller(src, src_len, op->caller_from, op->caller_from_len);
      } else if (op->caller_from != nullptr) {
        CopyAddrToCaller(op->relay_from, op->relay_from_len, op->caller_from,
                         op->caller_from_len);
      }
      size_t cap = 0;
      for (const auto& b : op->caller_bufs) cap += b.len;
      const size_t copied = std::min<size_t>(payload_len, cap);
      CopyPayloadToWsaBufs(payload_ptr, copied, op->caller_bufs);
      *lpcbTransfer = static_cast<DWORD>(copied);
    } else if (*lpcbTransfer >= op->send_header_len) {
      *lpcbTransfer =
          static_cast<DWORD>(*lpcbTransfer - op->send_header_len);
    }
  }
  return TRUE;
}

int WSAAPI HookedSendTo(SOCKET s,
                        const char* buf,
                        int len,
                        int flags,
                        const sockaddr* to,
                        int tolen) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook) {
    return g_orig_sendto(s, buf, len, flags, to, tolen);
  }
  if (to == nullptr || tolen <= 0) {
    ProxiedUdpSocket uinfo;
    if (TryGetProxiedUdpSocket(s, &uinfo) && uinfo.connected) {
      return HookedSend(s, buf, len, flags);
    }
    return g_orig_sendto(s, buf, len, flags, to, tolen);
  }
  if (IsLocalOrMulticastUdpAddr(to, tolen)) {
    return g_orig_sendto(s, buf, len, flags, to, tolen);
  }
  int sock_type = 0;
  if (!GetSocketType(s, &sock_type) || sock_type != SOCK_DGRAM) {
    return g_orig_sendto(s, buf, len, flags, to, tolen);
  }
  const uint16_t dst_port = GetSockaddrPortHostOrder(to, tolen);
  if (dst_port == 53) {
    WSASetLastError(WSAECONNREFUSED);
    return SOCKET_ERROR;
  }

  t_in_socket_hook = true;
  sockaddr_storage relay_addr = {};
  int relay_len = 0;
  if (!BuildLoopbackUdpRelayAddr(to, &relay_addr, &relay_len)) {
    t_in_socket_hook = false;
    IncUncoveredUdp();
    WSASetLastError(WSAECONNREFUSED);
    return SOCKET_ERROR;
  }
  uint8_t hdr[300] = {};
  size_t hdr_len = 0;
  if (!BuildSocks5UdpHeader(to, tolen, hdr, &hdr_len)) {
    t_in_socket_hook = false;
    IncUncoveredUdp();
    WSASetLastError(WSAEAFNOSUPPORT);
    return SOCKET_ERROR;
  }
  ProxiedUdpSocket existing;
  if (!TryGetProxiedUdpSocket(s, &existing)) {
    ProxiedUdpSocket info = {};
    info.connected = false;
    info.is_ipv6 = (to->sa_family == AF_INET6);
    RegisterProxiedUdpSocket(s, info);
  }
  RecordUnconnectedFakeIpDest(s, to, tolen);
  const size_t plen = (len > 0 && buf != nullptr) ? static_cast<size_t>(len) : 0;
  std::vector<uint8_t> pkt(hdr_len + plen);
  std::memcpy(pkt.data(), hdr, hdr_len);
  if (plen > 0) {
    std::memcpy(pkt.data() + hdr_len, buf, plen);
  }
  const int rc = g_orig_sendto(
      s, reinterpret_cast<const char*>(pkt.data()),
      static_cast<int>(pkt.size()), flags,
      reinterpret_cast<const sockaddr*>(&relay_addr), relay_len);
  t_in_socket_hook = false;
  if (rc == SOCKET_ERROR) {
    return SOCKET_ERROR;
  }
  return len;
}

int WSAAPI HookedWsaSendTo(
    SOCKET s,
    LPWSABUF lpBuffers,
    DWORD dwBufferCount,
    LPDWORD lpNumberOfBytesSent,
    DWORD dwFlags,
    const sockaddr* lpTo,
    int iToLen,
    LPWSAOVERLAPPED lpOverlapped,
    LPWSAOVERLAPPED_COMPLETION_ROUTINE lpCompletionRoutine) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_socket_hook ||
      lpBuffers == nullptr || dwBufferCount == 0 ||
      lpCompletionRoutine != nullptr) {
    return g_orig_wsasendto(s, lpBuffers, dwBufferCount, lpNumberOfBytesSent,
                            dwFlags, lpTo, iToLen, lpOverlapped,
                            lpCompletionRoutine);
  }
  if (lpTo == nullptr || iToLen <= 0) {
    ProxiedUdpSocket uinfo;
    if (TryGetProxiedUdpSocket(s, &uinfo) && uinfo.connected) {
      return HookedWsaSend(s, lpBuffers, dwBufferCount, lpNumberOfBytesSent,
                           dwFlags, lpOverlapped, lpCompletionRoutine);
    }
    return g_orig_wsasendto(s, lpBuffers, dwBufferCount, lpNumberOfBytesSent,
                            dwFlags, lpTo, iToLen, lpOverlapped,
                            lpCompletionRoutine);
  }
  if (IsLocalOrMulticastUdpAddr(lpTo, iToLen)) {
    return g_orig_wsasendto(s, lpBuffers, dwBufferCount, lpNumberOfBytesSent,
                            dwFlags, lpTo, iToLen, lpOverlapped,
                            lpCompletionRoutine);
  }
  int sock_type = 0;
  if (!GetSocketType(s, &sock_type) || sock_type != SOCK_DGRAM) {
    return g_orig_wsasendto(s, lpBuffers, dwBufferCount, lpNumberOfBytesSent,
                            dwFlags, lpTo, iToLen, lpOverlapped,
                            lpCompletionRoutine);
  }
  const uint16_t dst_port = GetSockaddrPortHostOrder(lpTo, iToLen);
  if (dst_port == 53) {
    WSASetLastError(WSAECONNREFUSED);
    return SOCKET_ERROR;
  }

  t_in_socket_hook = true;
  sockaddr_storage relay_addr = {};
  int relay_len = 0;
  if (!BuildLoopbackUdpRelayAddr(lpTo, &relay_addr, &relay_len)) {
    t_in_socket_hook = false;
    IncUncoveredUdp();
    WSASetLastError(WSAECONNREFUSED);
    return SOCKET_ERROR;
  }
  uint8_t hdr[300] = {};
  size_t hdr_len = 0;
  if (!BuildSocks5UdpHeader(lpTo, iToLen, hdr, &hdr_len)) {
    t_in_socket_hook = false;
    IncUncoveredUdp();
    WSASetLastError(WSAEAFNOSUPPORT);
    return SOCKET_ERROR;
  }
  ProxiedUdpSocket existing;
  if (!TryGetProxiedUdpSocket(s, &existing)) {
    ProxiedUdpSocket info = {};
    info.connected = false;
    info.is_ipv6 = (lpTo->sa_family == AF_INET6);
    RegisterProxiedUdpSocket(s, info);
  }
  RecordUnconnectedFakeIpDest(s, lpTo, iToLen);

  size_t payload_len = 0;
  for (DWORD i = 0; i < dwBufferCount; ++i) {
    payload_len += lpBuffers[i].len;
  }
  auto op = std::make_unique<PendingUdpOverlapped>();
  op->sock = s;
  op->is_recv = false;
  op->send_header_len = hdr_len;
  op->staging.resize(hdr_len + payload_len);
  std::memcpy(op->staging.data(), hdr, hdr_len);
  size_t off = hdr_len;
  for (DWORD i = 0; i < dwBufferCount; ++i) {
    if (lpBuffers[i].buf != nullptr && lpBuffers[i].len > 0) {
      std::memcpy(op->staging.data() + off, lpBuffers[i].buf, lpBuffers[i].len);
      off += lpBuffers[i].len;
    }
  }
  op->staging_buf.buf = reinterpret_cast<char*>(op->staging.data());
  op->staging_buf.len = static_cast<ULONG>(op->staging.size());

  DWORD raw_sent = 0;
  const int rc = g_orig_wsasendto(
      s, &op->staging_buf, 1, &raw_sent, dwFlags,
      reinterpret_cast<const sockaddr*>(&relay_addr), relay_len, lpOverlapped,
      nullptr);
  const int err = (rc == SOCKET_ERROR) ? WSAGetLastError() : 0;
  t_in_socket_hook = false;

  if (rc == 0) {
    if (lpNumberOfBytesSent != nullptr) {
      *lpNumberOfBytesSent = static_cast<DWORD>(payload_len);
    }
    return 0;
  }
  if (err == WSA_IO_PENDING && lpOverlapped != nullptr) {
    std::lock_guard<std::mutex> lock(g_udp_mu);
    g_pending_udp_ov[lpOverlapped] = std::move(op);
    WSASetLastError(WSA_IO_PENDING);
    return SOCKET_ERROR;
  }
  WSASetLastError(err);
  return SOCKET_ERROR;
}

int WSAAPI HookedGetAddrInfoA(PCSTR pNodeName,
                              PCSTR pServiceName,
                              const ADDRINFOA* pHints,
                              PADDRINFOA* ppResult) {
  if (g_initialized.load(std::memory_order_acquire) && pNodeName != nullptr &&
      ppResult != nullptr &&
      (pHints == nullptr || (pHints->ai_flags & AI_NUMERICHOST) == 0)) {
    std::string norm;
    if (ShouldAssignFakeIp(pNodeName, &norm)) {
      if (pHints != nullptr && pHints->ai_family == AF_INET6) {
        return WSAHOST_NOT_FOUND;
      }
      uint32_t fake_ip = 0;
      if (AllocateFakeIpForDomain(norm, &fake_ip)) {
        char ip_str[32] = {};
        FormatIpv4HostOrderA(fake_ip, ip_str, sizeof(ip_str));
        ADDRINFOA num_hints = {};
        if (pHints != nullptr) {
          num_hints = *pHints;
        }
        num_hints.ai_family = AF_INET;
        num_hints.ai_flags = (num_hints.ai_flags & ~AI_CANONNAME) | AI_NUMERICHOST;
        return g_orig_getaddrinfo_a(ip_str, pServiceName, &num_hints, ppResult);
      }
    }
  }
  const int rc = g_orig_getaddrinfo_a(pNodeName, pServiceName, pHints, ppResult);
  if (rc == 0 && g_initialized.load(std::memory_order_acquire) &&
      pNodeName != nullptr && ppResult != nullptr && *ppResult != nullptr) {
    const std::string host(pNodeName);
    for (ADDRINFOA* cur = *ppResult; cur != nullptr; cur = cur->ai_next) {
      if (cur->ai_addr != nullptr) {
        RecordDnsResolution(host, cur->ai_addr);
      }
    }
  }
  return rc;
}

int WSAAPI HookedGetAddrInfoW(PCWSTR pNodeName,
                              PCWSTR pServiceName,
                              const ADDRINFOW* pHints,
                              PADDRINFOW* ppResult) {
  if (g_initialized.load(std::memory_order_acquire) && pNodeName != nullptr &&
      ppResult != nullptr &&
      (pHints == nullptr || (pHints->ai_flags & AI_NUMERICHOST) == 0)) {
    const int n = WideCharToMultiByte(CP_UTF8, 0, pNodeName, -1, nullptr, 0,
                                      nullptr, nullptr);
    if (n > 1) {
      std::string host(static_cast<size_t>(n - 1), '\0');
      WideCharToMultiByte(CP_UTF8, 0, pNodeName, -1, host.data(), n, nullptr,
                          nullptr);
      std::string norm;
      if (ShouldAssignFakeIp(host, &norm)) {
        if (pHints != nullptr && pHints->ai_family == AF_INET6) {
          return WSAHOST_NOT_FOUND;
        }
        uint32_t fake_ip = 0;
        if (AllocateFakeIpForDomain(norm, &fake_ip)) {
          wchar_t ip_str[32] = {};
          FormatIpv4HostOrderW(fake_ip, ip_str, std::size(ip_str));
          ADDRINFOW num_hints = {};
          if (pHints != nullptr) {
            num_hints = *pHints;
          }
          num_hints.ai_family = AF_INET;
          num_hints.ai_flags =
              (num_hints.ai_flags & ~AI_CANONNAME) | AI_NUMERICHOST;
          return g_orig_getaddrinfo_w(ip_str, pServiceName, &num_hints,
                                      ppResult);
        }
      }
    }
  }
  const int rc = g_orig_getaddrinfo_w(pNodeName, pServiceName, pHints, ppResult);
  if (rc == 0 && g_initialized.load(std::memory_order_acquire) &&
      pNodeName != nullptr && ppResult != nullptr && *ppResult != nullptr) {
    const int n = WideCharToMultiByte(CP_UTF8, 0, pNodeName, -1, nullptr, 0,
                                      nullptr, nullptr);
    if (n > 1) {
      std::string host(static_cast<size_t>(n - 1), '\0');
      WideCharToMultiByte(CP_UTF8, 0, pNodeName, -1, host.data(), n, nullptr,
                          nullptr);
      for (ADDRINFOW* cur = *ppResult; cur != nullptr; cur = cur->ai_next) {
        if (cur->ai_addr != nullptr) {
          RecordDnsResolution(host, cur->ai_addr);
        }
      }
    }
  }
  return rc;
}

int WSAAPI HookedGetAddrInfoExW(PCWSTR pName,
                                PCWSTR pServiceName,
                                DWORD dwNameSpace,
                                LPGUID lpNspId,
                                const ADDRINFOEXW* hints,
                                PADDRINFOEXW* ppResult,
                                timeval* timeout,
                                LPOVERLAPPED lpOverlapped,
                                LPLOOKUPSERVICE_COMPLETION_ROUTINE lpCompletionRoutine,
                                LPHANDLE lpHandle) {
  if (g_initialized.load(std::memory_order_acquire) && pName != nullptr &&
      ppResult != nullptr &&
      (hints == nullptr || (hints->ai_flags & AI_NUMERICHOST) == 0)) {
    const int n = WideCharToMultiByte(CP_UTF8, 0, pName, -1, nullptr, 0,
                                      nullptr, nullptr);
    if (n > 1) {
      std::string host(static_cast<size_t>(n - 1), '\0');
      WideCharToMultiByte(CP_UTF8, 0, pName, -1, host.data(), n, nullptr,
                          nullptr);
      std::string norm;
      if (ShouldAssignFakeIp(host, &norm)) {
        if (hints != nullptr && hints->ai_family == AF_INET6) {
          return WSAHOST_NOT_FOUND;
        }
        uint32_t fake_ip = 0;
        if (AllocateFakeIpForDomain(norm, &fake_ip)) {
          wchar_t ip_str[32] = {};
          FormatIpv4HostOrderW(fake_ip, ip_str, std::size(ip_str));
          ADDRINFOEXW num_hints = {};
          if (hints != nullptr) {
            num_hints = *hints;
          }
          num_hints.ai_family = AF_INET;
          num_hints.ai_flags =
              (num_hints.ai_flags & ~AI_CANONNAME) | AI_NUMERICHOST;
          return g_orig_getaddrinfo_ex_w(ip_str, pServiceName, dwNameSpace,
                                         lpNspId, &num_hints, ppResult, timeout,
                                         lpOverlapped, lpCompletionRoutine,
                                         lpHandle);
        }
      }
    }
  }
  return g_orig_getaddrinfo_ex_w(pName, pServiceName, dwNameSpace, lpNspId,
                                 hints, ppResult, timeout, lpOverlapped,
                                 lpCompletionRoutine, lpHandle);
}

int WSAAPI HookedGetPeerName(SOCKET s, sockaddr* name, int* namelen) {
  if (g_initialized.load(std::memory_order_acquire) && name != nullptr &&
      namelen != nullptr) {
    std::lock_guard<std::mutex> lock(g_peers_mu);
    auto it = g_proxied_peers.find(s);
    if (it != g_proxied_peers.end()) {
      if (*namelen < it->second.len) {
        *namelen = it->second.len;
        WSASetLastError(WSAEFAULT);
        return SOCKET_ERROR;
      }
      std::memcpy(name, &it->second.addr, static_cast<size_t>(it->second.len));
      *namelen = it->second.len;
      return 0;
    }
  }
  return g_orig_getpeername(s, name, namelen);
}

int WSAAPI HookedCloseSocket(SOCKET s) {
  ForgetProxiedPeer(s);
  return g_orig_closesocket(s);
}

BOOL WINAPI HookedUpdateProcThreadAttribute(
    LPPROC_THREAD_ATTRIBUTE_LIST lpAttributeList,
    DWORD dwFlags,
    DWORD_PTR Attribute,
    PVOID lpValue,
    SIZE_T cbSize,
    PVOID lpPreviousValue,
    PSIZE_T lpReturnSize) {
  if (g_initialized.load(std::memory_order_acquire) &&
      Attribute == PROC_THREAD_ATTRIBUTE_MITIGATION_POLICY &&
      lpValue != nullptr && cbSize >= sizeof(uint64_t) &&
      cbSize <= sizeof(uint64_t) * kMaxMitigationQwords &&
      (cbSize % sizeof(uint64_t)) == 0) {
    std::array<uint64_t, kMaxMitigationQwords> sanitized = {};
    std::memcpy(sanitized.data(), lpValue, cbSize);
    // Strip CIG (non-Microsoft binary blocking) and ACG (dynamic code
    // prohibition) so Chromium/Edge/Electron NetworkService and child processes
    // can load QuanClashAppFlowHook64.dll and install Winsock detours.
    sanitized[0] &=
        ~PROCESS_CREATION_MITIGATION_POLICY_BLOCK_NON_MICROSOFT_BINARIES_MASK;
    sanitized[0] &=
        ~PROCESS_CREATION_MITIGATION_POLICY_PROHIBIT_DYNAMIC_CODE_MASK;
    sanitized[0] &=
        ~PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_REMOTE_MASK;
    sanitized[0] &=
        ~PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_NO_LOW_LABEL_MASK;
    sanitized[0] &=
        ~PROCESS_CREATION_MITIGATION_POLICY_IMAGE_LOAD_PREFER_SYSTEM32_MASK;
    if (cbSize >= sizeof(uint64_t) * 2) {
      sanitized[1] &=
          ~PROCESS_CREATION_MITIGATION_POLICY2_LOADER_INTEGRITY_CONTINUITY_MASK;
      sanitized[1] &=
          ~PROCESS_CREATION_MITIGATION_POLICY2_BLOCK_NON_CET_BINARIES_MASK;
    }
    void* slot_ptr = nullptr;
    {
      std::lock_guard<std::mutex> lock(g_mitigation_mu);
      g_mitigation_ring[g_mitigation_ring_idx] = sanitized;
      slot_ptr = g_mitigation_ring[g_mitigation_ring_idx].data();
      g_mitigation_ring_idx = (g_mitigation_ring_idx + 1) % kMitigationRingSize;
    }
    return g_orig_update_proc_thread_attribute(
        lpAttributeList, dwFlags, Attribute, slot_ptr, cbSize, lpPreviousValue,
        lpReturnSize);
  }
  return g_orig_update_proc_thread_attribute(
      lpAttributeList, dwFlags, Attribute, lpValue, cbSize, lpPreviousValue,
      lpReturnSize);
}

BOOL WINAPI HookedWinHttpGetIeProxyConfig(
    AppFlowWinHttpCurrentUserIeProxyConfig* pProxyConfig) {
  if (g_initialized.load(std::memory_order_acquire) && pProxyConfig != nullptr) {
    // Report direct/no-system-proxy ONLY for this AppFlow-managed process tree
    // so Chrome/Edge/WinHTTP connect directly via Winsock and get routed
    // through this app's selected Mihomo egress even when host System Proxy is ON.
    pProxyConfig->fAutoDetect = FALSE;
    pProxyConfig->lpszAutoConfigUrl = nullptr;
    pProxyConfig->lpszProxy = nullptr;
    pProxyConfig->lpszProxyBypass = nullptr;
    return TRUE;
  }
  return g_orig_winhttp_ie_proxy(pProxyConfig);
}

void PruneExitedPendingChildrenLocked() {
  for (auto it = g_pending_suspended_children.begin();
       it != g_pending_suspended_children.end();) {
    const auto& entry = it->second;
    if (entry == nullptr ||
        (entry->state == PendingEnrollState::kPending &&
         entry->hProcess != nullptr &&
         WaitForSingleObject(entry->hProcess, 0) == WAIT_OBJECT_0)) {
      it = g_pending_suspended_children.erase(it);
    } else {
      ++it;
    }
  }
  g_pending_children_count.store(g_pending_suspended_children.size(),
                                 std::memory_order_release);
}

void RemovePendingChildEntry(
    const std::shared_ptr<PendingSuspendedChild>& entry) {
  if (entry == nullptr) {
    return;
  }
  std::lock_guard<std::mutex> lock(g_pending_children_mu);
  auto it = g_pending_suspended_children.find(entry->tid);
  if (it != g_pending_suspended_children.end() && it->second == entry) {
    g_pending_suspended_children.erase(it);
    g_pending_children_count.store(g_pending_suspended_children.size(),
                                   std::memory_order_release);
  }
}

std::shared_ptr<PendingSuspendedChild> LookupPendingChildForThread(
    HANDLE hThread) {
  if (hThread == nullptr ||
      g_pending_children_count.load(std::memory_order_acquire) == 0) {
    return nullptr;
  }
  const DWORD tid = GetThreadId(hThread);
  const DWORD owner_pid = GetProcessIdOfThread(hThread);

  std::lock_guard<std::mutex> lock(g_pending_children_mu);
  if (tid != 0) {
    auto it = g_pending_suspended_children.find(tid);
    if (it == g_pending_suspended_children.end() || it->second == nullptr) {
      return nullptr;
    }
    const auto& entry = it->second;
    if (g_compare_object_handles != nullptr && entry->hThread != nullptr) {
      if (!g_compare_object_handles(hThread, entry->hThread)) {
        return nullptr;
      }
      return entry;
    }
    if (owner_pid != 0 && owner_pid != entry->pid) {
      return nullptr;
    }
    if (owner_pid == 0 && entry->pid == GetCurrentProcessId()) {
      return nullptr;
    }
    return entry;
  }

  // Fallback for restricted thread handles lacking THREAD_QUERY_LIMITED_INFORMATION
  // (where GetThreadId returns 0): match exact kernel ETHREAD pointer only.
  if (g_compare_object_handles != nullptr) {
    for (const auto& kv : g_pending_suspended_children) {
      if (kv.second != nullptr && kv.second->hThread != nullptr &&
          g_compare_object_handles(hThread, kv.second->hThread)) {
        return kv.second;
      }
    }
  }
  return nullptr;
}

std::shared_ptr<PendingSuspendedChild> LookupPendingChildForProcess(
    HANDLE hProcess) {
  if (hProcess == nullptr ||
      g_pending_children_count.load(std::memory_order_acquire) == 0) {
    return nullptr;
  }
  const DWORD pid = GetProcessId(hProcess);
  if (pid == GetCurrentProcessId()) {
    return nullptr;
  }

  std::lock_guard<std::mutex> lock(g_pending_children_mu);
  for (const auto& kv : g_pending_suspended_children) {
    const auto& entry = kv.second;
    if (entry == nullptr) {
      continue;
    }
    if (g_compare_object_handles != nullptr && entry->hProcess != nullptr) {
      if (g_compare_object_handles(hProcess, entry->hProcess)) {
        return entry;
      }
    } else if (pid != 0 && entry->pid == pid) {
      return entry;
    }
  }
  return nullptr;
}

bool EnsurePendingChildEnrolled(
    const std::shared_ptr<PendingSuspendedChild>& entry,
    DWORD* out_win32_error) {
  if (entry == nullptr) {
    return true;
  }
  std::lock_guard<std::mutex> elock(entry->enroll_mu);
  if (entry->state == PendingEnrollState::kDone) {
    return true;
  }
  if (entry->state == PendingEnrollState::kFailed) {
    const DWORD err = entry->failure_win32_error;
    const bool already_dead =
        entry->hProcess != nullptr &&
        WaitForSingleObject(entry->hProcess, 0) == WAIT_OBJECT_0;
    const bool killed =
        entry->hProcess != nullptr && TerminateProcess(entry->hProcess, err);
    if (already_dead || killed) {
      RemovePendingChildEntry(entry);
    }
    if (out_win32_error != nullptr) {
      *out_win32_error = err;
    }
    return false;
  }

  // If the suspended child was already terminated/cancelled before ever being
  // resumed, clean up silently without reporting an unmanaged-child failure.
  if (entry->hProcess != nullptr &&
      WaitForSingleObject(entry->hProcess, 0) == WAIT_OBJECT_0) {
    entry->state = PendingEnrollState::kDone;
    RemovePendingChildEntry(entry);
    return true;
  }

  ControlReply reply = {};
  const bool rpc_ok = CallControlPipe(
      ControlMsgType::kEnrollChildApc, entry->pid,
      reinterpret_cast<uint64_t>(entry->hProcess),
      reinterpret_cast<uint64_t>(entry->hThread), entry->imagePath.c_str(), 0,
      &reply);
  const bool ok =
      rpc_ok &&
      (reply.status == static_cast<uint32_t>(ControlReplyStatus::kOk) ||
       reply.status == static_cast<uint32_t>(ControlReplyStatus::kExcluded) ||
       reply.status == static_cast<uint32_t>(ControlReplyStatus::kChildExited));
  if (ok) {
    entry->state = PendingEnrollState::kDone;
    RemovePendingChildEntry(entry);
    return true;
  }

  const DWORD err = (rpc_ok && reply.win32Error != 0) ? reply.win32Error
                                                      : ERROR_ACCESS_DENIED;
  const bool already_dead =
      entry->hProcess != nullptr &&
      WaitForSingleObject(entry->hProcess, 0) == WAIT_OBJECT_0;
  if (already_dead) {
    // Child died concurrently while suspended; zero instructions ever ran.
    entry->state = PendingEnrollState::kDone;
    RemovePendingChildEntry(entry);
    return true;
  }

  // Alive child failed hook enrollment: fail closed and terminate before resume.
  const bool killed =
      entry->hProcess != nullptr && TerminateProcess(entry->hProcess, err);
  entry->state = PendingEnrollState::kFailed;
  entry->failure_win32_error = err;
  if (killed) {
    RemovePendingChildEntry(entry);
  }
  if (out_win32_error != nullptr) {
    *out_win32_error = err;
  }
  return false;
}

bool EnrollCreatedChild(LPPROCESS_INFORMATION pi,
                        LPCWSTR app_name,
                        bool caller_wanted_suspended) {
  if (pi == nullptr || pi->dwProcessId == 0 || pi->hProcess == nullptr) {
    return true;
  }

  wchar_t child_path[appflow::kMaxPathChars] = {};
  DWORD path_len = static_cast<DWORD>(appflow::kMaxPathChars);
  if (!QueryFullProcessImageNameW(pi->hProcess, 0, child_path, &path_len) &&
      app_name != nullptr) {
    wcsncpy_s(child_path, appflow::kMaxPathChars, app_name, _TRUNCATE);
  }

  const bool has_resume_hook =
      (g_orig_nt_resume_thread != nullptr || g_orig_resume_thread != nullptr);
  if (caller_wanted_suspended && has_resume_hook && pi->dwThreadId != 0 &&
      pi->hThread != nullptr) {
    // Caller explicitly requested CREATE_SUSPENDED (e.g. Chromium/Edge/sandbox
    // brokers calling SetThreadToken(initial_token) before ResumeThread).
    // Duplicate BOTH hProcess and hThread (preserving full creation-time access
    // rights and pinning both PID and TID in the kernel) and defer APC
    // enrollment to ResumeThread / NtResumeThread / NtResumeProcess.
    HANDLE dup_proc = nullptr;
    HANDLE dup_thread = nullptr;
    const BOOL proc_dup_ok =
        DuplicateHandle(GetCurrentProcess(), pi->hProcess, GetCurrentProcess(),
                        &dup_proc, 0, FALSE, DUPLICATE_SAME_ACCESS);
    const BOOL thread_dup_ok =
        DuplicateHandle(GetCurrentProcess(), pi->hThread, GetCurrentProcess(),
                        &dup_thread, 0, FALSE, DUPLICATE_SAME_ACCESS);
    if (proc_dup_ok && dup_proc != nullptr && thread_dup_ok &&
        dup_thread != nullptr) {
      auto pending = std::make_shared<PendingSuspendedChild>();
      pending->pid = pi->dwProcessId;
      pending->tid = pi->dwThreadId;
      pending->hProcess = dup_proc;
      pending->hThread = dup_thread;
      pending->imagePath = child_path;
      std::lock_guard<std::mutex> lock(g_pending_children_mu);
      PruneExitedPendingChildrenLocked();
      g_pending_suspended_children[pi->dwThreadId] = std::move(pending);
      g_pending_children_count.store(g_pending_suspended_children.size(),
                                     std::memory_order_release);
      return true;
    }
    if (dup_thread != nullptr) {
      CloseHandle(dup_thread);
    }
    if (dup_proc != nullptr) {
      CloseHandle(dup_proc);
    }
  }

  ControlReply reply = {};
  const bool rpc_ok = CallControlPipe(
      ControlMsgType::kEnrollChild, pi->dwProcessId,
      reinterpret_cast<uint64_t>(pi->hProcess),
      reinterpret_cast<uint64_t>(pi->hThread), child_path, 0, &reply);

  if (rpc_ok &&
      (reply.status == static_cast<uint32_t>(ControlReplyStatus::kOk) ||
       reply.status == static_cast<uint32_t>(ControlReplyStatus::kExcluded) ||
       reply.status ==
           static_cast<uint32_t>(ControlReplyStatus::kChildExited))) {
    if (!caller_wanted_suspended && pi->hThread != nullptr) {
      if (g_orig_resume_thread != nullptr) {
        t_in_resume_hook = true;
        g_orig_resume_thread(pi->hThread);
        t_in_resume_hook = false;
      } else if (g_orig_nt_resume_thread != nullptr) {
        ULONG prev_count = 0;
        g_orig_nt_resume_thread(pi->hThread, &prev_count);
      } else {
        ResumeThread(pi->hThread);
      }
    }
    return true;
  }

  // Fail-closed: never resume a child process whose capture enrollment failed.
  TerminateProcess(pi->hProcess, ERROR_ACCESS_DENIED);
  if (pi->hThread != nullptr) {
    CloseHandle(pi->hThread);
    pi->hThread = nullptr;
  }
  if (pi->hProcess != nullptr) {
    CloseHandle(pi->hProcess);
    pi->hProcess = nullptr;
  }
  pi->dwProcessId = 0;
  pi->dwThreadId = 0;

  const DWORD err = (rpc_ok && reply.win32Error != 0) ? reply.win32Error
                                                      : ERROR_ACCESS_DENIED;
  SetLastError(err);
  return false;
}

DWORD WINAPI HookedResumeThread(HANDLE hThread) {
  if (g_initialized.load(std::memory_order_acquire) && !t_in_resume_hook &&
      hThread != nullptr &&
      g_pending_children_count.load(std::memory_order_acquire) > 0) {
    auto pending = LookupPendingChildForThread(hThread);
    if (pending != nullptr) {
      t_in_resume_hook = true;
      DWORD enroll_err = ERROR_ACCESS_DENIED;
      const bool ok = EnsurePendingChildEnrolled(pending, &enroll_err);
      if (!ok) {
        t_in_resume_hook = false;
        SetLastError(enroll_err);
        return static_cast<DWORD>(-1);
      }
      const DWORD prev = g_orig_resume_thread(hThread);
      t_in_resume_hook = false;
      return prev;
    }
  }
  return g_orig_resume_thread(hThread);
}

LONG NTAPI HookedNtResumeThread(HANDLE ThreadHandle, PULONG SuspendCount) {
  if (g_initialized.load(std::memory_order_acquire) && !t_in_resume_hook &&
      ThreadHandle != nullptr &&
      g_pending_children_count.load(std::memory_order_acquire) > 0) {
    auto pending = LookupPendingChildForThread(ThreadHandle);
    if (pending != nullptr) {
      t_in_resume_hook = true;
      DWORD enroll_err = ERROR_ACCESS_DENIED;
      const bool ok = EnsurePendingChildEnrolled(pending, &enroll_err);
      t_in_resume_hook = false;
      if (!ok) {
        return static_cast<LONG>(0xC0000022L);  // STATUS_ACCESS_DENIED
      }
    }
  }
  return g_orig_nt_resume_thread(ThreadHandle, SuspendCount);
}

LONG NTAPI HookedNtResumeProcess(HANDLE ProcessHandle) {
  if (g_initialized.load(std::memory_order_acquire) && !t_in_resume_hook &&
      ProcessHandle != nullptr &&
      g_pending_children_count.load(std::memory_order_acquire) > 0) {
    auto pending = LookupPendingChildForProcess(ProcessHandle);
    if (pending != nullptr) {
      t_in_resume_hook = true;
      DWORD enroll_err = ERROR_ACCESS_DENIED;
      const bool ok = EnsurePendingChildEnrolled(pending, &enroll_err);
      t_in_resume_hook = false;
      if (!ok) {
        return static_cast<LONG>(0xC0000022L);  // STATUS_ACCESS_DENIED
      }
    }
  }
  return g_orig_nt_resume_process(ProcessHandle);
}

BOOL WINAPI HookedCreateProcessInternalW(
    HANDLE hToken,
    LPCWSTR lpApplicationName,
    LPWSTR lpCommandLine,
    LPSECURITY_ATTRIBUTES lpProcessAttributes,
    LPSECURITY_ATTRIBUTES lpThreadAttributes,
    BOOL bInheritHandles,
    DWORD dwCreationFlags,
    LPVOID lpEnvironment,
    LPCWSTR lpCurrentDirectory,
    LPSTARTUPINFOW lpStartupInfo,
    LPPROCESS_INFORMATION lpProcessInformation,
    PHANDLE hNewToken) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_process_hook) {
    return g_orig_create_process_internal_w(
        hToken, lpApplicationName, lpCommandLine, lpProcessAttributes,
        lpThreadAttributes, bInheritHandles, dwCreationFlags, lpEnvironment,
        lpCurrentDirectory, lpStartupInfo, lpProcessInformation, hNewToken);
  }

  t_in_process_hook = true;
  const bool caller_wanted_suspended = (dwCreationFlags & CREATE_SUSPENDED) != 0;
  // Strip CREATE_BREAKAWAY_FROM_JOB so child creation stays inside our nested
  // Job Object instead of failing with ERROR_ACCESS_DENIED.
  const DWORD forced_flags =
      (dwCreationFlags | CREATE_SUSPENDED) & ~CREATE_BREAKAWAY_FROM_JOB;

  const BOOL ok = g_orig_create_process_internal_w(
      hToken, lpApplicationName, lpCommandLine, lpProcessAttributes,
      lpThreadAttributes, bInheritHandles, forced_flags, lpEnvironment,
      lpCurrentDirectory, lpStartupInfo, lpProcessInformation, hNewToken);
  const DWORD last_err = GetLastError();

  if (!ok) {
    t_in_process_hook = false;
    SetLastError(last_err);
    return FALSE;
  }

  const bool enrolled =
      EnrollCreatedChild(lpProcessInformation, lpApplicationName,
                         caller_wanted_suspended);
  const DWORD enroll_err = GetLastError();
  t_in_process_hook = false;
  if (!enrolled) {
    SetLastError(enroll_err);
    return FALSE;
  }
  return TRUE;
}

BOOL WINAPI HookedCreateProcessW(
    LPCWSTR lpApplicationName,
    LPWSTR lpCommandLine,
    LPSECURITY_ATTRIBUTES lpProcessAttributes,
    LPSECURITY_ATTRIBUTES lpThreadAttributes,
    BOOL bInheritHandles,
    DWORD dwCreationFlags,
    LPVOID lpEnvironment,
    LPCWSTR lpCurrentDirectory,
    LPSTARTUPINFOW lpStartupInfo,
    LPPROCESS_INFORMATION lpProcessInformation) {
  if (!g_initialized.load(std::memory_order_acquire) || t_in_process_hook) {
    return g_orig_create_process_w(
        lpApplicationName, lpCommandLine, lpProcessAttributes,
        lpThreadAttributes, bInheritHandles, dwCreationFlags, lpEnvironment,
        lpCurrentDirectory, lpStartupInfo, lpProcessInformation);
  }

  t_in_process_hook = true;
  const bool caller_wanted_suspended = (dwCreationFlags & CREATE_SUSPENDED) != 0;
  const DWORD forced_flags =
      (dwCreationFlags | CREATE_SUSPENDED) & ~CREATE_BREAKAWAY_FROM_JOB;

  const BOOL ok = g_orig_create_process_w(
      lpApplicationName, lpCommandLine, lpProcessAttributes,
      lpThreadAttributes, bInheritHandles, forced_flags, lpEnvironment,
      lpCurrentDirectory, lpStartupInfo, lpProcessInformation);
  const DWORD last_err = GetLastError();

  if (!ok) {
    t_in_process_hook = false;
    SetLastError(last_err);
    return FALSE;
  }

  const bool enrolled =
      EnrollCreatedChild(lpProcessInformation, lpApplicationName,
                         caller_wanted_suspended);
  const DWORD enroll_err = GetLastError();
  t_in_process_hook = false;
  if (!enrolled) {
    SetLastError(enroll_err);
    return FALSE;
  }
  return TRUE;
}

void UninstallAllHooks() {
  g_initialized.store(false, std::memory_order_release);
  g_detour_winhttp_ie_proxy.Uninstall();
  g_detour_update_proc_thread_attribute.Uninstall();
  g_detour_nt_resume_process.Uninstall();
  g_detour_nt_resume_thread.Uninstall();
  g_detour_resume_thread.Uninstall();
  g_detour_create_process_internal_w.Uninstall();
  g_detour_create_process_w.Uninstall();
  g_detour_getaddrinfo_ex_w.Uninstall();
  g_detour_getaddrinfo_w.Uninstall();
  g_detour_getaddrinfo_a.Uninstall();
  g_detour_closesocket.Uninstall();
  g_detour_getpeername.Uninstall();
  g_detour_wsagetoverlappedresult.Uninstall();
  g_detour_wsarecvfrom.Uninstall();
  g_detour_wsarecv.Uninstall();
  g_detour_recvfrom.Uninstall();
  g_detour_recv.Uninstall();
  g_detour_wsasend.Uninstall();
  g_detour_send.Uninstall();
  g_detour_wsasendto.Uninstall();
  g_detour_sendto.Uninstall();
  g_detour_wsaioctl.Uninstall();
  g_detour_wsaconnect.Uninstall();
  g_detour_connect.Uninstall();
  {
    std::lock_guard<std::mutex> lock(g_udp_assoc_mu);
    if (g_udp_assoc_ctrl_v4 != INVALID_SOCKET) {
      closesocket(g_udp_assoc_ctrl_v4);
      g_udp_assoc_ctrl_v4 = INVALID_SOCKET;
      g_udp_relay_port_v4 = 0;
    }
    if (g_udp_assoc_ctrl_v6 != INVALID_SOCKET) {
      closesocket(g_udp_assoc_ctrl_v6);
      g_udp_assoc_ctrl_v6 = INVALID_SOCKET;
      g_udp_relay_port_v6 = 0;
    }
  }
  if (g_fake_ip_table != nullptr) {
    UnmapViewOfFile(g_fake_ip_table);
    g_fake_ip_table = nullptr;
  }
  if (g_fake_ip_mapping != nullptr) {
    CloseHandle(g_fake_ip_mapping);
    g_fake_ip_mapping = nullptr;
  }
  if (g_stats != nullptr) {
    UnmapViewOfFile(g_stats);
    g_stats = nullptr;
  }
  if (g_stats_mapping != nullptr) {
    CloseHandle(g_stats_mapping);
    g_stats_mapping = nullptr;
  }
}

}  // namespace

// Called via CreateRemoteThread OUTSIDE Loader Lock while the target process's
// main thread is still suspended. Returns 0 on full capture readiness, or a
// non-zero error code (triggering fail-closed termination in the controller).
extern "C" __declspec(dllexport) DWORD WINAPI AppFlowInitialize(LPVOID param) {
  if (g_initialized.load(std::memory_order_acquire)) {
    return 0;
  }

  const DWORD pid = GetCurrentProcessId();
  auto* remote_cfg = reinterpret_cast<AppFlowConfigBlock*>(param);
  if (remote_cfg != nullptr) {
    std::memcpy(&g_config, remote_cfg, sizeof(AppFlowConfigBlock));
  } else {
    wchar_t cfg_name[appflow::kMaxSectionNameChars] = {};
    appflow::FormatPidConfigSectionName(pid, cfg_name,
                                        appflow::kMaxSectionNameChars);

    HANDLE cfg_map = OpenFileMappingW(FILE_MAP_READ, FALSE, cfg_name);
    if (cfg_map == nullptr) {
      return 1001;
    }
    const auto* view = static_cast<const AppFlowConfigBlock*>(
        MapViewOfFile(cfg_map, FILE_MAP_READ, 0, 0, sizeof(AppFlowConfigBlock)));
    if (view == nullptr) {
      CloseHandle(cfg_map);
      return 1002;
    }
    std::memcpy(&g_config, view, sizeof(AppFlowConfigBlock));
    UnmapViewOfFile(view);
    CloseHandle(cfg_map);
  }

  if (g_config.magic != appflow::kProtocolMagic ||
      g_config.version != appflow::kProtocolVersion ||
      g_config.targetPid != pid || g_config.socksPortV4 == 0) {
    return 1003;
  }
  if (IsExcludedPid(pid)) {
    return 1004;
  }

  // Map per-session shared telemetry counters (prefer duplicated handle so
  // Low-Integrity and AppContainer children also report stats cleanly).
  if (g_config.duplicatedStatsHandle != 0) {
    g_stats_mapping = reinterpret_cast<HANDLE>(g_config.duplicatedStatsHandle);
    g_stats = static_cast<AppFlowStatsBlock*>(MapViewOfFile(
        g_stats_mapping, FILE_MAP_ALL_ACCESS, 0, 0, sizeof(AppFlowStatsBlock)));
  }
  if (g_stats == nullptr && g_config.statsSectionName[0] != L'\0') {
    if (g_stats_mapping != nullptr) {
      CloseHandle(g_stats_mapping);
      g_stats_mapping = nullptr;
    }
    g_stats_mapping =
        OpenFileMappingW(FILE_MAP_ALL_ACCESS, FALSE, g_config.statsSectionName);
    if (g_stats_mapping != nullptr) {
      g_stats = static_cast<AppFlowStatsBlock*>(MapViewOfFile(
          g_stats_mapping, FILE_MAP_ALL_ACCESS, 0, 0,
          sizeof(AppFlowStatsBlock)));
    }
  }

  // Map per-session shared Fake-IP DNS table (127.255.0.1..127.255.15.255).
  if (g_config.duplicatedFakeIpHandle != 0) {
    g_fake_ip_mapping = reinterpret_cast<HANDLE>(g_config.duplicatedFakeIpHandle);
    g_fake_ip_table = static_cast<AppFlowFakeIpTable*>(MapViewOfFile(
        g_fake_ip_mapping, FILE_MAP_ALL_ACCESS, 0, 0,
        sizeof(AppFlowFakeIpTable)));
  }

  // Ensure ws2_32.dll is loaded so Winsock entry points are hooked before main.
  HMODULE ws2 = LoadLibraryW(L"ws2_32.dll");
  if (ws2 == nullptr) {
    UninstallAllHooks();
    return 1010;
  }

  void* fn_connect = reinterpret_cast<void*>(GetProcAddress(ws2, "connect"));
  void* fn_wsaconnect =
      reinterpret_cast<void*>(GetProcAddress(ws2, "WSAConnect"));
  void* fn_wsaioctl = reinterpret_cast<void*>(GetProcAddress(ws2, "WSAIoctl"));
  void* fn_sendto = reinterpret_cast<void*>(GetProcAddress(ws2, "sendto"));
  void* fn_wsasendto =
      reinterpret_cast<void*>(GetProcAddress(ws2, "WSASendTo"));
  void* fn_send = reinterpret_cast<void*>(GetProcAddress(ws2, "send"));
  void* fn_wsasend = reinterpret_cast<void*>(GetProcAddress(ws2, "WSASend"));
  void* fn_recv = reinterpret_cast<void*>(GetProcAddress(ws2, "recv"));
  void* fn_recvfrom = reinterpret_cast<void*>(GetProcAddress(ws2, "recvfrom"));
  void* fn_wsarecv = reinterpret_cast<void*>(GetProcAddress(ws2, "WSARecv"));
  void* fn_wsarecvfrom =
      reinterpret_cast<void*>(GetProcAddress(ws2, "WSARecvFrom"));
  void* fn_wsagetov = reinterpret_cast<void*>(
      GetProcAddress(ws2, "WSAGetOverlappedResult"));
  void* fn_getpeername =
      reinterpret_cast<void*>(GetProcAddress(ws2, "getpeername"));
  void* fn_closesocket =
      reinterpret_cast<void*>(GetProcAddress(ws2, "closesocket"));
  void* fn_getaddrinfo_a =
      reinterpret_cast<void*>(GetProcAddress(ws2, "getaddrinfo"));
  void* fn_getaddrinfo_w =
      reinterpret_cast<void*>(GetProcAddress(ws2, "GetAddrInfoW"));
  void* fn_getaddrinfo_ex_w =
      reinterpret_cast<void*>(GetProcAddress(ws2, "GetAddrInfoExW"));

  if (!g_detour_connect.Install(
          fn_connect, reinterpret_cast<void*>(&HookedConnect),
          reinterpret_cast<void**>(&g_orig_connect)) ||
      !g_detour_wsaconnect.Install(
          fn_wsaconnect, reinterpret_cast<void*>(&HookedWsaConnect),
          reinterpret_cast<void**>(&g_orig_wsaconnect)) ||
      !g_detour_wsaioctl.Install(
          fn_wsaioctl, reinterpret_cast<void*>(&HookedWsaIoctl),
          reinterpret_cast<void**>(&g_orig_wsaioctl))) {
    UninstallAllHooks();
    return 1011;
  }

  // Preserve original remote peer address for getpeername() callers and record
  // DNS hostnames so SOCKS5 CONNECT sends ATYP=DOMAINNAME to Mihomo.
  if (fn_getpeername != nullptr) {
    g_detour_getpeername.Install(
        fn_getpeername, reinterpret_cast<void*>(&HookedGetPeerName),
        reinterpret_cast<void**>(&g_orig_getpeername));
  }
  if (fn_closesocket != nullptr) {
    g_detour_closesocket.Install(
        fn_closesocket, reinterpret_cast<void*>(&HookedCloseSocket),
        reinterpret_cast<void**>(&g_orig_closesocket));
  }
  if (fn_getaddrinfo_a != nullptr) {
    g_detour_getaddrinfo_a.Install(
        fn_getaddrinfo_a, reinterpret_cast<void*>(&HookedGetAddrInfoA),
        reinterpret_cast<void**>(&g_orig_getaddrinfo_a));
  }
  if (fn_getaddrinfo_w != nullptr) {
    g_detour_getaddrinfo_w.Install(
        fn_getaddrinfo_w, reinterpret_cast<void*>(&HookedGetAddrInfoW),
        reinterpret_cast<void**>(&g_orig_getaddrinfo_w));
  }
  if (fn_getaddrinfo_ex_w != nullptr) {
    g_detour_getaddrinfo_ex_w.Install(
        fn_getaddrinfo_ex_w, reinterpret_cast<void*>(&HookedGetAddrInfoExW),
        reinterpret_cast<void**>(&g_orig_getaddrinfo_ex_w));
  }

  // Full Winsock UDP / QUIC SOCKS5 UDP ASSOCIATE hooks.
  if (fn_send != nullptr) {
    g_detour_send.Install(fn_send, reinterpret_cast<void*>(&HookedSend),
                          reinterpret_cast<void**>(&g_orig_send));
  }
  if (fn_wsasend != nullptr) {
    g_detour_wsasend.Install(fn_wsasend,
                             reinterpret_cast<void*>(&HookedWsaSend),
                             reinterpret_cast<void**>(&g_orig_wsasend));
  }
  if (fn_recv != nullptr) {
    g_detour_recv.Install(fn_recv, reinterpret_cast<void*>(&HookedRecv),
                          reinterpret_cast<void**>(&g_orig_recv));
  }
  if (fn_recvfrom != nullptr) {
    g_detour_recvfrom.Install(fn_recvfrom,
                              reinterpret_cast<void*>(&HookedRecvFrom),
                              reinterpret_cast<void**>(&g_orig_recvfrom));
  }
  if (fn_wsarecv != nullptr) {
    g_detour_wsarecv.Install(fn_wsarecv,
                             reinterpret_cast<void*>(&HookedWsaRecv),
                             reinterpret_cast<void**>(&g_orig_wsarecv));
  }
  if (fn_wsarecvfrom != nullptr) {
    g_detour_wsarecvfrom.Install(fn_wsarecvfrom,
                                 reinterpret_cast<void*>(&HookedWsaRecvFrom),
                                 reinterpret_cast<void**>(&g_orig_wsarecvfrom));
  }
  if (fn_wsagetov != nullptr) {
    g_detour_wsagetoverlappedresult.Install(
        fn_wsagetov, reinterpret_cast<void*>(&HookedWsaGetOverlappedResult),
        reinterpret_cast<void**>(&g_orig_wsagetoverlappedresult));
  }
  if (fn_sendto != nullptr) {
    g_detour_sendto.Install(fn_sendto, reinterpret_cast<void*>(&HookedSendTo),
                            reinterpret_cast<void**>(&g_orig_sendto));
  }
  if (fn_wsasendto != nullptr) {
    g_detour_wsasendto.Install(fn_wsasendto,
                               reinterpret_cast<void*>(&HookedWsaSendTo),
                               reinterpret_cast<void**>(&g_orig_wsasendto));
  }

  // Hook recursive child process creation + mitigation policy before main.
  bool process_hook_ok = false;
  HMODULE kernelbase = GetModuleHandleW(L"KernelBase.dll");
  if (kernelbase != nullptr) {
    void* fn_cpiw = reinterpret_cast<void*>(
        GetProcAddress(kernelbase, "CreateProcessInternalW"));
    if (fn_cpiw != nullptr) {
      process_hook_ok = g_detour_create_process_internal_w.Install(
          fn_cpiw, reinterpret_cast<void*>(&HookedCreateProcessInternalW),
          reinterpret_cast<void**>(&g_orig_create_process_internal_w));
    }
    void* fn_upta = reinterpret_cast<void*>(
        GetProcAddress(kernelbase, "UpdateProcThreadAttribute"));
    if (fn_upta != nullptr) {
      g_detour_update_proc_thread_attribute.Install(
          fn_upta, reinterpret_cast<void*>(&HookedUpdateProcThreadAttribute),
          reinterpret_cast<void**>(&g_orig_update_proc_thread_attribute));
    }
    void* fn_resume =
        reinterpret_cast<void*>(GetProcAddress(kernelbase, "ResumeThread"));
    if (fn_resume != nullptr) {
      g_detour_resume_thread.Install(
          fn_resume, reinterpret_cast<void*>(&HookedResumeThread),
          reinterpret_cast<void**>(&g_orig_resume_thread));
    }
    g_compare_object_handles = reinterpret_cast<CompareObjectHandlesFn>(
        GetProcAddress(kernelbase, "CompareObjectHandles"));
  }
  HMODULE ntdll = GetModuleHandleW(L"ntdll.dll");
  if (ntdll != nullptr) {
    void* fn_nt_resume_thread =
        reinterpret_cast<void*>(GetProcAddress(ntdll, "NtResumeThread"));
    if (fn_nt_resume_thread != nullptr) {
      g_detour_nt_resume_thread.Install(
          fn_nt_resume_thread, reinterpret_cast<void*>(&HookedNtResumeThread),
          reinterpret_cast<void**>(&g_orig_nt_resume_thread));
    }
    void* fn_nt_resume_proc =
        reinterpret_cast<void*>(GetProcAddress(ntdll, "NtResumeProcess"));
    if (fn_nt_resume_proc != nullptr) {
      g_detour_nt_resume_process.Install(
          fn_nt_resume_proc, reinterpret_cast<void*>(&HookedNtResumeProcess),
          reinterpret_cast<void**>(&g_orig_nt_resume_process));
    }
  }
  if (!process_hook_ok) {
    HMODULE kernel32 = GetModuleHandleW(L"kernel32.dll");
    if (kernel32 != nullptr) {
      void* fn_cpw = reinterpret_cast<void*>(
          GetProcAddress(kernel32, "CreateProcessW"));
      if (fn_cpw != nullptr) {
        process_hook_ok = g_detour_create_process_w.Install(
            fn_cpw, reinterpret_cast<void*>(&HookedCreateProcessW),
            reinterpret_cast<void**>(&g_orig_create_process_w));
      }
    }
  }
  if (!process_hook_ok) {
    UninstallAllHooks();
    return 1012;
  }

  // Best-effort WinHTTP IE/System Proxy hook so managed Chromium/Edge/WinHTTP
  // apps ignore global Windows System Proxy and connect via Winsock instead of
  // bypassing AppFlow to 127.0.0.1:7890.
  HMODULE winhttp = LoadLibraryW(L"winhttp.dll");
  if (winhttp != nullptr) {
    void* fn_ie_proxy = reinterpret_cast<void*>(
        GetProcAddress(winhttp, "WinHttpGetIEProxyConfigForCurrentUser"));
    if (fn_ie_proxy != nullptr) {
      g_detour_winhttp_ie_proxy.Install(
          fn_ie_proxy, reinterpret_cast<void*>(&HookedWinHttpGetIeProxyConfig),
          reinterpret_cast<void**>(&g_orig_winhttp_ie_proxy));
    }
  }

  g_initialized.store(true, std::memory_order_release);

  // Confirm initialization directly into the remote config buffer (works even
  // in strictly sandboxed AppContainer/LPAC child processes) and also perform
  // the authenticated pipe HELLO when reachable.
  if (remote_cfg != nullptr) {
    remote_cfg->initAckMagic = appflow::kInitAckMagic;
  }

  wchar_t self_path[appflow::kMaxPathChars] = {};
  GetModuleFileNameW(nullptr, self_path,
                     static_cast<DWORD>(appflow::kMaxPathChars));
  ControlReply reply = {};
  const bool hello_ok =
      CallControlPipe(ControlMsgType::kHello, pid, 0, 0, self_path, 0, &reply) &&
      reply.status == static_cast<uint32_t>(ControlReplyStatus::kOk);
  if (!hello_ok && remote_cfg == nullptr) {
    UninstallAllHooks();
    return 1013;
  }

  return 0;
}

// APC callback queued by DllMain when loaded via QueueUserAPC into a
// suspended Chromium/Edge child process. Runs right after LoadLibraryW
// releases Loader Lock and BEFORE the process entrypoint executes.
VOID CALLBACK AppFlowApcInit(ULONG_PTR) {
  if (g_initialized.load(std::memory_order_acquire)) {
    return;
  }
  wchar_t dll_dir[appflow::kMaxPathChars] = {};
  const DWORD n = GetModuleFileNameW(
      g_self_module, dll_dir, static_cast<DWORD>(appflow::kMaxPathChars));
  if (n == 0 || n >= appflow::kMaxPathChars) {
    return;
  }
  wchar_t* last_slash = wcsrchr(dll_dir, L'\\');
  if (last_slash == nullptr) {
    return;
  }
  *(last_slash + 1) = L'\0';

  wchar_t cfg_path[appflow::kMaxPathChars] = {};
  swprintf_s(cfg_path, appflow::kMaxPathChars, L"%lsappflow_cfg_%lu.bin",
             dll_dir, GetCurrentProcessId());

  HANDLE f = CreateFileW(cfg_path, GENERIC_READ,
                         FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                         nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) {
    return;
  }
  AppFlowConfigBlock cfg = {};
  DWORD read_bytes = 0;
  const BOOL ok = ReadFile(f, &cfg, sizeof(cfg), &read_bytes, nullptr);
  CloseHandle(f);
  if (!ok || read_bytes != sizeof(cfg)) {
    return;
  }
  AppFlowInitialize(&cfg);
}

BOOL APIENTRY DllMain(HMODULE hModule, DWORD reason, LPVOID) {
  if (reason == DLL_PROCESS_ATTACH) {
    g_self_module = hModule;
    DisableThreadLibraryCalls(hModule);
    // Queue a deferred init APC on the loading thread; for CreateRemoteThread
    // injection no per-PID config file exists so AppFlowApcInit is a no-op,
    // while for QueueUserAPC(LoadLibraryW) on suspended sandboxed children it
    // initializes all hooks outside Loader Lock before main() runs.
    QueueUserAPC(&AppFlowApcInit, GetCurrentThread(), 0);
  }
  // Intentionally do NOT call UninstallAllHooks() on DLL_PROCESS_DETACH:
  // Detours transaction APIs must not run under the loader lock (deadlock /
  // crash risk during process teardown). This DLL is injected for the whole
  // lifetime of the target process and is never FreeLibrary'd by the
  // controller; on process exit the OS reclaims the patched code pages.
  return TRUE;
}
