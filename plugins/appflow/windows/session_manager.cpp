#include "session_manager.h"

#include <winsock2.h>
#include <ws2tcpip.h>
#include <aclapi.h>
#include <bcrypt.h>
#include <objbase.h>
#include <psapi.h>
#include <sddl.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <shobjidl.h>
#include <tlhelp32.h>
#include <wincodec.h>
#include <winver.h>

#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cstring>
#include <fstream>
#include <iterator>
#include <unordered_map>
#include <unordered_set>

#pragma comment(lib, "bcrypt.lib")
#pragma comment(lib, "windowscodecs.lib")
#pragma comment(lib, "version.lib")

namespace appflow {
namespace {

std::wstring Utf8ToWide(const std::string& value) {
  if (value.empty()) {
    return {};
  }
  const int size = MultiByteToWideChar(
      CP_UTF8, 0, value.c_str(), static_cast<int>(value.size()), nullptr, 0);
  if (size <= 0) {
    return {};
  }
  std::wstring out(static_cast<size_t>(size), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, value.c_str(), static_cast<int>(value.size()),
                      out.data(), size);
  return out;
}

std::string WideToUtf8(const std::wstring& value) {
  if (value.empty()) {
    return {};
  }
  const int size = WideCharToMultiByte(
      CP_UTF8, 0, value.c_str(), static_cast<int>(value.size()), nullptr, 0,
      nullptr, nullptr);
  if (size <= 0) {
    return {};
  }
  std::string out(static_cast<size_t>(size), '\0');
  WideCharToMultiByte(CP_UTF8, 0, value.c_str(), static_cast<int>(value.size()),
                      out.data(), size, nullptr, nullptr);
  return out;
}

std::wstring ToLowerWide(std::wstring s) {
  std::transform(s.begin(), s.end(), s.begin(),
                 [](wchar_t ch) { return static_cast<wchar_t>(towlower(ch)); });
  return s;
}

std::string RandomHexToken(size_t byte_count) {
  std::vector<uint8_t> bytes(byte_count);
  if (BCryptGenRandom(nullptr, bytes.data(), static_cast<ULONG>(bytes.size()),
                      BCRYPT_USE_SYSTEM_PREFERRED_RNG) != 0) {
    // Fallback entropy if CNG fails unexpectedly.
    const ULONGLONG t = GetTickCount64();
    const DWORD pid = GetCurrentProcessId();
    for (size_t i = 0; i < byte_count; ++i) {
      bytes[i] = static_cast<uint8_t>((t >> ((i % 8) * 8)) ^ (pid + i * 31));
    }
  }
  static constexpr char kHex[] = "0123456789abcdef";
  std::string out;
  out.reserve(byte_count * 2);
  for (uint8_t b : bytes) {
    out.push_back(kHex[(b >> 4) & 0x0F]);
    out.push_back(kHex[b & 0x0F]);
  }
  return out;
}

bool ConstantTimeEquals(const char* a, const char* b, size_t len) {
  unsigned char diff = 0;
  for (size_t i = 0; i < len; ++i) {
    diff |= static_cast<unsigned char>(a[i] ^ b[i]);
  }
  return diff == 0;
}

// Builds a SECURITY_ATTRIBUTES granting GENERIC_ALL to the current user's SID
// plus controlled access for Low-Integrity / AppContainer child processes
// (S-1-15-2-1, S-1-15-2-2) with a Low Mandatory Integrity Label so sandboxed
// Chromium/Edge descendants can connect to the authenticated control pipe.
// Every pipe request still enforces the 192-bit random authToken + client PID.
struct CurrentUserSecurity {
  SECURITY_ATTRIBUTES sa = {};
  PSECURITY_DESCRIPTOR sd = nullptr;

  bool Init() {
    HANDLE token = nullptr;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
      return false;
    }
    DWORD needed = 0;
    GetTokenInformation(token, TokenUser, nullptr, 0, &needed);
    if (needed == 0) {
      CloseHandle(token);
      return false;
    }
    std::vector<uint8_t> token_buf(needed);
    if (!GetTokenInformation(token, TokenUser, token_buf.data(), needed,
                             &needed)) {
      CloseHandle(token);
      return false;
    }
    CloseHandle(token);

    auto* user = reinterpret_cast<TOKEN_USER*>(token_buf.data());
    LPWSTR user_sid_str = nullptr;
    if (!ConvertSidToStringSidW(user->User.Sid, &user_sid_str) ||
        user_sid_str == nullptr) {
      return false;
    }

    // D: owner full access + RESTRICTED (RC) + ALL APPLICATION PACKAGES (AC) +
    // ALL RESTRICTED APPLICATION PACKAGES (S-1-15-2-2) read/write;
    // S: Low integrity label.
    const std::wstring sddl =
        L"D:(A;;GA;;;" + std::wstring(user_sid_str) +
        L")(A;;GRGW;;;RC)(A;;GRGW;;;AC)(A;;GRGW;;;S-1-15-2-2)S:(ML;;NW;;;LW)";
    LocalFree(user_sid_str);

    if (!ConvertStringSecurityDescriptorToSecurityDescriptorW(
            sddl.c_str(), SDDL_REVISION_1, &sd, nullptr)) {
      // Fallback without S-1-15-2-2 on older Windows builds.
      LPWSTR fallback_sid = nullptr;
      if (!ConvertSidToStringSidW(user->User.Sid, &fallback_sid) ||
          fallback_sid == nullptr) {
        return false;
      }
      const std::wstring fallback_sddl =
          L"D:(A;;GA;;;" + std::wstring(fallback_sid) +
          L")(A;;GRGW;;;RC)(A;;GRGW;;;AC)S:(ML;;NW;;;LW)";
      LocalFree(fallback_sid);
      if (!ConvertStringSecurityDescriptorToSecurityDescriptorW(
              fallback_sddl.c_str(), SDDL_REVISION_1, &sd, nullptr)) {
        return false;
      }
    }

    sa.nLength = sizeof(SECURITY_ATTRIBUTES);
    sa.lpSecurityDescriptor = sd;
    sa.bInheritHandle = FALSE;
    return true;
  }

  ~CurrentUserSecurity() {
    if (sd != nullptr) {
      LocalFree(sd);
    }
  }
};

// Inspects the PE machine type directly on disk.
std::string DetectPeArchitecture(const std::wstring& path) {
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ,
                         FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                         nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) {
    return "missing";
  }

  IMAGE_DOS_HEADER dos = {};
  DWORD read_bytes = 0;
  if (!ReadFile(f, &dos, sizeof(dos), &read_bytes, nullptr) ||
      read_bytes != sizeof(dos) || dos.e_magic != IMAGE_DOS_SIGNATURE) {
    CloseHandle(f);
    return "unknown";
  }

  LARGE_INTEGER offset = {};
  offset.QuadPart = dos.e_lfanew;
  if (!SetFilePointerEx(f, offset, nullptr, FILE_BEGIN)) {
    CloseHandle(f);
    return "unknown";
  }

  DWORD nt_sig = 0;
  IMAGE_FILE_HEADER file_hdr = {};
  if (!ReadFile(f, &nt_sig, sizeof(nt_sig), &read_bytes, nullptr) ||
      read_bytes != sizeof(nt_sig) || nt_sig != IMAGE_NT_SIGNATURE ||
      !ReadFile(f, &file_hdr, sizeof(file_hdr), &read_bytes, nullptr) ||
      read_bytes != sizeof(file_hdr)) {
    CloseHandle(f);
    return "unknown";
  }
  CloseHandle(f);

  switch (file_hdr.Machine) {
    case IMAGE_FILE_MACHINE_AMD64:
      return "x64";
    case IMAGE_FILE_MACHINE_I386:
      return "x86";
    case IMAGE_FILE_MACHINE_ARM64:
      return "arm64";
    default:
      return "unknown";
  }
}

bool IsProcessX64(HANDLE process_handle) {
  using IsWow64Process2Fn = BOOL(WINAPI*)(HANDLE, USHORT*, USHORT*);
  HMODULE k32 = GetModuleHandleW(L"kernel32.dll");
  if (k32 != nullptr) {
    auto fn = reinterpret_cast<IsWow64Process2Fn>(
        GetProcAddress(k32, "IsWow64Process2"));
    if (fn != nullptr) {
      USHORT process_machine = IMAGE_FILE_MACHINE_UNKNOWN;
      USHORT native_machine = IMAGE_FILE_MACHINE_UNKNOWN;
      if (fn(process_handle, &process_machine, &native_machine)) {
        // Native process on AMD64 reports IMAGE_FILE_MACHINE_UNKNOWN for
        // process_machine and IMAGE_FILE_MACHINE_AMD64 for native_machine.
        return process_machine == IMAGE_FILE_MACHINE_UNKNOWN &&
               native_machine == IMAGE_FILE_MACHINE_AMD64;
      }
    }
  }
  BOOL wow64 = FALSE;
  if (IsWow64Process(process_handle, &wow64)) {
    return wow64 == FALSE;
  }
  return false;
}

bool IsProcessAlreadyExited(HANDLE process_handle, DWORD wait_ms) {
  if (process_handle == nullptr) {
    return false;
  }
  const DWORD wait_rc = WaitForSingleObject(process_handle, wait_ms);
  if (wait_rc == WAIT_OBJECT_0) {
    return true;
  }
  if (wait_rc == WAIT_FAILED) {
    DWORD exit_code = 0;
    if (GetExitCodeProcess(process_handle, &exit_code) &&
        exit_code != STILL_ACTIVE) {
      return true;
    }
  }
  return false;
}

bool IsSelfOrCoreBinary(const std::wstring& path) {
  const std::wstring lower = ToLowerWide(path);
  const wchar_t* file_name = PathFindFileNameW(lower.c_str());
  if (file_name == nullptr) {
    return false;
  }
  const std::wstring name(file_name);
  return name == L"quanclash.exe" || name == L"quanclashcore.exe" ||
         name == L"quanclashhelperservice.exe" || name == L"flclashcore.exe";
}

bool IsChromiumBrowserExecutable(const std::wstring& path,
                                 std::wstring* stem_out) {
  const std::wstring lower = ToLowerWide(path);
  const wchar_t* file_name = PathFindFileNameW(lower.c_str());
  if (file_name == nullptr) {
    return false;
  }
  const std::wstring name(file_name);
  if (name == L"msedge.exe" || name == L"chrome.exe" ||
      name == L"brave.exe" || name == L"vivaldi.exe" ||
      name == L"opera.exe" || name == L"chromium.exe" ||
      name == L"arc.exe" || name == L"comet.exe") {
    if (stem_out != nullptr) {
      *stem_out = name.substr(0, name.size() - 4);
    }
    return true;
  }
  return false;
}

bool HasRunningProcessWithExeName(const std::wstring& exe_path) {
  const wchar_t* fname = PathFindFileNameW(exe_path.c_str());
  if (fname == nullptr || fname[0] == L'\0') {
    return false;
  }
  const std::wstring target_lower = ToLowerWide(fname);
  HANDLE snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
  if (snap == INVALID_HANDLE_VALUE) {
    return false;
  }
  PROCESSENTRY32W pe = {};
  pe.dwSize = sizeof(pe);
  bool found = false;
  if (Process32FirstW(snap, &pe)) {
    do {
      if (ToLowerWide(pe.szExeFile) == target_lower) {
        found = true;
        break;
      }
    } while (Process32NextW(snap, &pe));
  }
  CloseHandle(snap);
  return found;
}

std::wstring BuildIsolatedBrowserProfileDir(const std::wstring& stem) {
  PWSTR local_app_data = nullptr;
  if (FAILED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr,
                                  &local_app_data)) ||
      local_app_data == nullptr) {
    return {};
  }
  const std::wstring qc_dir = std::wstring(local_app_data) + L"\\QuanClash";
  const std::wstring profiles_dir = qc_dir + L"\\AppFlowProfiles";
  const std::wstring profile_dir = profiles_dir + L"\\" + stem;
  CoTaskMemFree(local_app_data);

  CreateDirectoryW(qc_dir.c_str(), nullptr);
  CreateDirectoryW(profiles_dir.c_str(), nullptr);
  CreateDirectoryW(profile_dir.c_str(), nullptr);
  return profile_dir;
}

bool IsCurrentProcessElevated() {
  HANDLE tok = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &tok)) {
    return false;
  }
  TOKEN_ELEVATION elev = {};
  DWORD ret = 0;
  const BOOL ok =
      GetTokenInformation(tok, TokenElevation, &elev, sizeof(elev), &ret);
  CloseHandle(tok);
  return ok && elev.TokenIsElevated != 0;
}

// Duplicates the non-elevated desktop shell (explorer.exe) primary token so an
// elevated QuanClash process can launch target apps at normal Medium Integrity.
// Without this, Microsoft Edge detects elevation and asks explorer.exe via COM
// to relaunch itself non-elevated (`--do-not-de-elevate`), escaping both our
// hook DLL and Job Object.
HANDLE DuplicateDesktopUserPrimaryToken() {
  HWND shell_wnd = GetShellWindow();
  if (shell_wnd == nullptr) {
    return nullptr;
  }
  DWORD shell_pid = 0;
  GetWindowThreadProcessId(shell_wnd, &shell_pid);
  if (shell_pid == 0) {
    return nullptr;
  }
  HANDLE shell_proc = OpenProcess(PROCESS_QUERY_INFORMATION, FALSE, shell_pid);
  if (shell_proc == nullptr) {
    return nullptr;
  }
  HANDLE shell_tok = nullptr;
  if (!OpenProcessToken(shell_proc, TOKEN_DUPLICATE | TOKEN_QUERY,
                        &shell_tok)) {
    CloseHandle(shell_proc);
    return nullptr;
  }
  CloseHandle(shell_proc);

  HANDLE primary_tok = nullptr;
  const BOOL dup_ok = DuplicateTokenEx(
      shell_tok,
      TOKEN_ASSIGN_PRIMARY | TOKEN_DUPLICATE | TOKEN_QUERY |
          TOKEN_ADJUST_DEFAULT | TOKEN_ADJUST_SESSIONID,
      nullptr, SecurityImpersonation, TokenPrimary, &primary_tok);
  CloseHandle(shell_tok);
  return dup_ok ? primary_tok : nullptr;
}

std::wstring CleanExecutableCandidate(const std::wstring& raw) {
  if (raw.empty()) {
    return {};
  }
  std::wstring s = raw;
  // Trim leading whitespace.
  while (!s.empty() && iswspace(s.front())) s.erase(s.begin());
  if (s.empty()) return {};

  // Handle quoted paths like `"C:\Path\App.exe",0` or `"C:\Path\App.exe" --arg`.
  if (s.front() == L'"') {
    const size_t end_quote = s.find(L'"', 1);
    if (end_quote != std::wstring::npos) {
      s = s.substr(1, end_quote - 1);
    }
  } else {
    // Strip icon index `,0` or trailing args after `.exe`.
    const std::wstring lower = ToLowerWide(s);
    const size_t exe_pos = lower.find(L".exe");
    if (exe_pos != std::wstring::npos) {
      s = s.substr(0, exe_pos + 4);
    }
  }
  while (!s.empty() && iswspace(s.back())) s.pop_back();

  // Expand environment variables like %LOCALAPPDATA%.
  wchar_t expanded[kMaxPathChars] = {};
  const DWORD n = ExpandEnvironmentStringsW(
      s.c_str(), expanded, static_cast<DWORD>(kMaxPathChars));
  if (n > 0 && n < kMaxPathChars) {
    s = expanded;
  }

  const std::wstring lower = ToLowerWide(s);
  if (lower.size() < 4 || lower.substr(lower.size() - 4) != L".exe") {
    return {};
  }
  // Skip Windows System32/SysWOW64/WinSxS internal utilities and WindowsApps
  // sub-helpers so automatic discovery surfaces real desktop applications.
  if (lower.find(L"\\windows\\system32\\") != std::wstring::npos ||
      lower.find(L"\\windows\\syswow64\\") != std::wstring::npos ||
      lower.find(L"\\windows\\winsxs\\") != std::wstring::npos) {
    return {};
  }
  const wchar_t* fname_ptr = PathFindFileNameW(lower.c_str());
  const std::wstring fname = fname_ptr ? std::wstring(fname_ptr) : lower;
  if (fname.find(L"unins") != std::wstring::npos ||
      fname.find(L"uninstall") != std::wstring::npos ||
      fname.find(L"setup") != std::wstring::npos ||
      fname.find(L"install") != std::wstring::npos ||
      fname.find(L"crash") != std::wstring::npos ||
      fname.find(L"ssh-askpass") != std::wstring::npos ||
      fname.find(L"ssh-proxy") != std::wstring::npos ||
      fname.find(L"make-data-folder") != std::wstring::npos ||
      fname == L"update.exe" || fname == L"updater.exe" ||
      fname == L"squirrel.exe" || fname == L"elevate.exe" ||
      fname == L"elevation_service.exe" || fname == L"msiexec.exe" ||
      fname == L"rundll32.exe" || fname == L"werfault.exe" ||
      fname == L"explorer.exe" || fname == L"cmd.exe") {
    return {};
  }
  const DWORD attrs = GetFileAttributesW(s.c_str());
  if (attrs == INVALID_FILE_ATTRIBUTES || (attrs & FILE_ATTRIBUTE_DIRECTORY)) {
    return {};
  }
  wchar_t full_buf[kMaxPathChars] = {};
  const DWORD full_n = GetFullPathNameW(
      s.c_str(), static_cast<DWORD>(kMaxPathChars), full_buf, nullptr);
  if (full_n > 0 && full_n < kMaxPathChars) {
    s = full_buf;
  }
  return s;
}

std::wstring ReadPeFriendlyName(const std::wstring& exe_path) {
  DWORD handle = 0;
  const DWORD info_size = GetFileVersionInfoSizeW(exe_path.c_str(), &handle);
  if (info_size == 0) {
    return {};
  }
  std::vector<uint8_t> data(info_size);
  if (!GetFileVersionInfoW(exe_path.c_str(), 0, info_size, data.data())) {
    return {};
  }

  struct LangCodePage {
    WORD lang;
    WORD codepage;
  };
  LangCodePage* trans = nullptr;
  UINT trans_len = 0;
  std::vector<std::wstring> prefixes;
  if (VerQueryValueW(data.data(), L"\\VarFileInfo\\Translation",
                     reinterpret_cast<LPVOID*>(&trans), &trans_len) &&
      trans != nullptr && trans_len >= sizeof(LangCodePage)) {
    wchar_t buf[64] = {};
    swprintf_s(buf, L"\\StringFileInfo\\%04x%04x\\", trans[0].lang,
               trans[0].codepage);
    prefixes.emplace_back(buf);
  }
  prefixes.emplace_back(L"\\StringFileInfo\\040904b0\\");
  prefixes.emplace_back(L"\\StringFileInfo\\040904e4\\");
  prefixes.emplace_back(L"\\StringFileInfo\\080404b0\\");

  const wchar_t* fields[] = {L"ProductName", L"FileDescription"};
  for (const auto& prefix : prefixes) {
    for (const wchar_t* field : fields) {
      const std::wstring query = prefix + field;
      wchar_t* value = nullptr;
      UINT len = 0;
      if (VerQueryValueW(data.data(), query.c_str(),
                         reinterpret_cast<LPVOID*>(&value), &len) &&
          value != nullptr && len > 1) {
        std::wstring result(value);
        while (!result.empty() && iswspace(result.front())) {
          result.erase(result.begin());
        }
        while (!result.empty() && iswspace(result.back())) {
          result.pop_back();
        }
        if (!result.empty() && result.size() <= 80) {
          return result;
        }
      }
    }
  }
  return {};
}

std::wstring ResolveShortcutTarget(const std::wstring& lnk_path) {
  IShellLinkW* link = nullptr;
  if (FAILED(CoCreateInstance(CLSID_ShellLink, nullptr, CLSCTX_INPROC_SERVER,
                              IID_IShellLinkW,
                              reinterpret_cast<void**>(&link))) ||
      link == nullptr) {
    return {};
  }

  std::wstring target;
  IPersistFile* pf = nullptr;
  if (SUCCEEDED(link->QueryInterface(IID_IPersistFile,
                                     reinterpret_cast<void**>(&pf))) &&
      pf != nullptr) {
    if (SUCCEEDED(pf->Load(lnk_path.c_str(), STGM_READ))) {
      wchar_t path_buf[kMaxPathChars] = {};
      WIN32_FIND_DATAW fd = {};
      if (SUCCEEDED(link->GetPath(path_buf, static_cast<int>(kMaxPathChars),
                                  &fd, SLGP_RAWPATH)) &&
          path_buf[0] != L'\0') {
        target = path_buf;
      } else if (SUCCEEDED(link->GetPath(path_buf,
                                         static_cast<int>(kMaxPathChars), &fd,
                                         0)) &&
                 path_buf[0] != L'\0') {
        target = path_buf;
      } else {
        PIDLIST_ABSOLUTE pidl = nullptr;
        if (SUCCEEDED(link->GetIDList(&pidl)) && pidl != nullptr) {
          if (SHGetPathFromIDListW(pidl, path_buf) && path_buf[0] != L'\0') {
            target = path_buf;
          }
          CoTaskMemFree(pidl);
        }
      }
    }
    pf->Release();
  }
  link->Release();
  return target;
}

std::wstring FindPrimaryExeInDirectory(const std::wstring& dir_raw,
                                       const std::wstring& display_name) {
  if (dir_raw.empty()) {
    return {};
  }
  std::wstring dir = dir_raw;
  while (!dir.empty() &&
         (dir.front() == L'"' || iswspace(dir.front()))) {
    dir.erase(dir.begin());
  }
  while (!dir.empty() &&
         (dir.back() == L'"' || dir.back() == L'\\' || iswspace(dir.back()))) {
    dir.pop_back();
  }
  if (dir.empty()) {
    return {};
  }
  const DWORD attrs = GetFileAttributesW(dir.c_str());
  if (attrs == INVALID_FILE_ATTRIBUTES || !(attrs & FILE_ATTRIBUTE_DIRECTORY)) {
    return {};
  }

  const std::wstring name_lower = ToLowerWide(display_name);
  std::wstring best_exe;
  int best_score = -1;

  auto scan_dir = [&](const std::wstring& folder) {
    const std::wstring pattern = folder + L"\\*.exe";
    WIN32_FIND_DATAW fd = {};
    HANDLE h = FindFirstFileW(pattern.c_str(), &fd);
    if (h == INVALID_HANDLE_VALUE) {
      return;
    }
    do {
      if ((fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) {
        continue;
      }
      const std::wstring full = folder + L"\\" + fd.cFileName;
      const std::wstring cleaned = CleanExecutableCandidate(full);
      if (cleaned.empty() || IsSelfOrCoreBinary(cleaned)) {
        continue;
      }
      std::wstring stem = ToLowerWide(fd.cFileName);
      if (stem.size() > 4) {
        stem.resize(stem.size() - 4);
      }
      int score = 1;
      if (!name_lower.empty() && name_lower.find(stem) != std::wstring::npos) {
        score += 10;
      }
      if (!name_lower.empty() && stem.find(name_lower) != std::wstring::npos) {
        score += 10;
      }
      if (folder == dir) {
        score += 3;
      }
      if (score > best_score) {
        best_score = score;
        best_exe = cleaned;
      }
    } while (FindNextFileW(h, &fd));
    FindClose(h);
  };

  scan_dir(dir);
  if (best_exe.empty()) {
    scan_dir(dir + L"\\bin");
  }
  if (best_exe.empty()) {
    scan_dir(dir + L"\\app");
  }
  return best_exe;
}

// Builds a child Unicode environment block identical to the current process
// except without HTTP_PROXY/HTTPS_PROXY/ALL_PROXY/FTP_PROXY so CLI/Electron/Go
// apps launched via AppFlow connect directly via Winsock and hit our hook.
std::vector<wchar_t> BuildCleanChildEnvironment() {
  std::vector<wchar_t> result;
  LPWCH env_block = GetEnvironmentStringsW();
  if (env_block == nullptr) {
    return result;
  }
  const wchar_t* cur = env_block;
  while (*cur != L'\0') {
    const size_t len = wcslen(cur);
    const std::wstring entry(cur, len);
    const size_t eq = entry.find(L'=');
    bool drop = false;
    if (eq != std::wstring::npos && eq > 0) {
      const std::wstring key = ToLowerWide(entry.substr(0, eq));
      if (key == L"http_proxy" || key == L"https_proxy" ||
          key == L"all_proxy" || key == L"ftp_proxy") {
        drop = true;
      }
    }
    if (!drop) {
      result.insert(result.end(), cur, cur + len + 1);
    }
    cur += len + 1;
  }
  result.push_back(L'\0');
  FreeEnvironmentStringsW(env_block);
  return result;
}

std::wstring ReadRegString(HKEY key, const wchar_t* value_name) {
  DWORD type = 0;
  DWORD size = 0;
  if (RegQueryValueExW(key, value_name, nullptr, &type, nullptr, &size) !=
          ERROR_SUCCESS ||
      (type != REG_SZ && type != REG_EXPAND_SZ) || size < sizeof(wchar_t)) {
    return {};
  }
  std::wstring buf(size / sizeof(wchar_t), L'\0');
  if (RegQueryValueExW(key, value_name, nullptr, &type,
                       reinterpret_cast<LPBYTE>(buf.data()),
                       &size) != ERROR_SUCCESS) {
    return {};
  }
  while (!buf.empty() && buf.back() == L'\0') {
    buf.pop_back();
  }
  return buf;
}

bool SendAllExact(SOCKET s, const uint8_t* data, size_t len) {
  size_t sent = 0;
  while (sent < len) {
    const int rc = send(s, reinterpret_cast<const char*>(data + sent),
                        static_cast<int>(len - sent), 0);
    if (rc <= 0) {
      return false;
    }
    sent += static_cast<size_t>(rc);
  }
  return true;
}

bool RecvAllExact(SOCKET s, uint8_t* data, size_t len) {
  size_t got = 0;
  while (got < len) {
    const int rc = recv(s, reinterpret_cast<char*>(data + got),
                        static_cast<int>(len - got), 0);
    if (rc <= 0) {
      return false;
    }
    got += static_cast<size_t>(rc);
  }
  return true;
}

bool FindRemoteModuleBase(HANDLE process_handle,
                          const std::wstring& module_name_lower,
                          uintptr_t* out_base) {
  for (int attempt = 0; attempt < 10; ++attempt) {
    HMODULE mods[1024] = {};
    DWORD needed = 0;
    if (EnumProcessModulesEx(process_handle, mods, sizeof(mods), &needed,
                             LIST_MODULES_64BIT)) {
      const size_t count =
          std::min<size_t>(needed / sizeof(HMODULE), std::size(mods));
      for (size_t i = 0; i < count; ++i) {
        wchar_t base_name[MAX_PATH] = {};
        if (GetModuleBaseNameW(process_handle, mods[i], base_name, MAX_PATH) >
            0) {
          if (ToLowerWide(base_name) == module_name_lower) {
            *out_base = reinterpret_cast<uintptr_t>(mods[i]);
            return true;
          }
        }
      }
    }
    Sleep(10);
  }
  return false;
}

}  // namespace

AppFlowSessionManager::AppFlowSessionManager() {
  WSADATA wsa = {};
  WSAStartup(MAKEWORD(2, 2), &wsa);
}

AppFlowSessionManager::~AppFlowSessionManager() {
  StopAllSessions();
  WSACleanup();
}

// Grants Read+Execute to Everyone, RESTRICTED, ALL APPLICATION PACKAGES, and
// ALL RESTRICTED APPLICATION PACKAGES so sandboxed Chromium/Edge child
// processes can load the hook DLL and read their per-PID config block.
void GrantSandboxReadExecuteAcl(const std::wstring& path, bool is_directory) {
  const wchar_t* sids[] = {
      L"S-1-1-0",       // Everyone
      L"S-1-5-12",      // RESTRICTED
      L"S-1-15-2-1",    // ALL APPLICATION PACKAGES
      L"S-1-15-2-2",    // ALL RESTRICTED APPLICATION PACKAGES
  };

  PACL old_dacl = nullptr;
  PSECURITY_DESCRIPTOR sd = nullptr;
  if (GetNamedSecurityInfoW(path.c_str(), SE_FILE_OBJECT,
                            DACL_SECURITY_INFORMATION, nullptr, nullptr,
                            &old_dacl, nullptr, &sd) != ERROR_SUCCESS) {
    return;
  }

  std::vector<PSID> allocated_sids;
  std::vector<EXPLICIT_ACCESSW> eas;
  for (const wchar_t* sid_str : sids) {
    PSID sid = nullptr;
    if (!ConvertStringSidToSidW(sid_str, &sid) || sid == nullptr) {
      continue;
    }
    allocated_sids.push_back(sid);
    EXPLICIT_ACCESSW ea = {};
    ea.grfAccessPermissions = GENERIC_READ | GENERIC_EXECUTE;
    ea.grfAccessMode = GRANT_ACCESS;
    ea.grfInheritance =
        is_directory ? (OBJECT_INHERIT_ACE | CONTAINER_INHERIT_ACE)
                     : NO_INHERITANCE;
    ea.Trustee.TrusteeForm = TRUSTEE_IS_SID;
    ea.Trustee.TrusteeType = TRUSTEE_IS_WELL_KNOWN_GROUP;
    ea.Trustee.ptstrName = reinterpret_cast<LPWSTR>(sid);
    eas.push_back(ea);
  }

  PACL new_dacl = nullptr;
  if (!eas.empty() &&
      SetEntriesInAclW(static_cast<ULONG>(eas.size()), eas.data(), old_dacl,
                       &new_dacl) == ERROR_SUCCESS &&
      new_dacl != nullptr) {
    SetNamedSecurityInfoW(const_cast<LPWSTR>(path.c_str()), SE_FILE_OBJECT,
                          DACL_SECURITY_INFORMATION, nullptr, nullptr, new_dacl,
                          nullptr);
    LocalFree(new_dacl);
  }

  for (PSID sid : allocated_sids) {
    LocalFree(sid);
  }
  if (sd != nullptr) {
    LocalFree(sd);
  }
}

std::wstring DirectoryOfPath(const std::wstring& path) {
  wchar_t buf[kMaxPathChars] = {};
  wcsncpy_s(buf, kMaxPathChars, path.c_str(), _TRUNCATE);
  PathRemoveFileSpecW(buf);
  return std::wstring(buf);
}

void RemoveApcConfigFile(const std::wstring& hook_dll_path, DWORD pid) {
  if (hook_dll_path.empty() || pid == 0) return;
  const std::wstring dir = DirectoryOfPath(hook_dll_path);
  wchar_t cfg_path[kMaxPathChars] = {};
  swprintf_s(cfg_path, kMaxPathChars, L"%ls\\appflow_cfg_%lu.bin", dir.c_str(),
             pid);
  DeleteFileW(cfg_path);
}

namespace {

std::wstring ComputeFileContentTag(const std::wstring& path) {
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ,
                         FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                         nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) {
    return L"default";
  }
  uint64_t hash = 14695981039346656037ULL;
  uint8_t buf[16384];
  DWORD read_bytes = 0;
  while (ReadFile(f, buf, sizeof(buf), &read_bytes, nullptr) && read_bytes > 0) {
    for (DWORD i = 0; i < read_bytes; ++i) {
      hash ^= buf[i];
      hash *= 1099511628211ULL;
    }
  }
  CloseHandle(f);
  wchar_t tag[32] = {};
  swprintf_s(tag, _countof(tag), L"%016llx",
             static_cast<unsigned long long>(hash));
  return tag;
}

bool TryStageHookDllInRoot(const std::wstring& root_dir,
                           const std::wstring& source,
                           const std::wstring& content_tag,
                           std::wstring* out_staged) {
  const std::wstring qc_dir = root_dir + L"\\QuanClash";
  const std::wstring appflow_dir = qc_dir + L"\\AppFlow";
  const std::wstring ver_dir = appflow_dir + L"\\" + content_tag;
  CreateDirectoryW(qc_dir.c_str(), nullptr);
  CreateDirectoryW(appflow_dir.c_str(), nullptr);
  CreateDirectoryW(ver_dir.c_str(), nullptr);
  GrantSandboxReadExecuteAcl(qc_dir, true);
  GrantSandboxReadExecuteAcl(appflow_dir, true);
  GrantSandboxReadExecuteAcl(ver_dir, true);

  const std::wstring staged = ver_dir + L"\\" + kHookDllFileName;
  bool need_copy = true;
  WIN32_FILE_ATTRIBUTE_DATA src_attr = {};
  WIN32_FILE_ATTRIBUTE_DATA dst_attr = {};
  if (GetFileAttributesExW(source.c_str(), GetFileExInfoStandard, &src_attr) &&
      GetFileAttributesExW(staged.c_str(), GetFileExInfoStandard, &dst_attr) &&
      src_attr.nFileSizeLow == dst_attr.nFileSizeLow &&
      src_attr.nFileSizeHigh == dst_attr.nFileSizeHigh) {
    need_copy = false;
  }
  if (!need_copy || CopyFileW(source.c_str(), staged.c_str(), FALSE)) {
    GrantSandboxReadExecuteAcl(staged, false);
    *out_staged = staged;
    return true;
  }
  return false;
}

}  // namespace

std::wstring AppFlowSessionManager::ResolveHookDllPath() const {
  wchar_t exe_path[kMaxPathChars] = {};
  const DWORD n = GetModuleFileNameW(
      nullptr, exe_path, static_cast<DWORD>(kMaxPathChars));
  if (n == 0 || n >= kMaxPathChars) {
    return {};
  }
  PathRemoveFileSpecW(exe_path);
  std::wstring source = std::wstring(exe_path) + L"\\" + kHookDllFileName;
  if (GetFileAttributesW(source.c_str()) == INVALID_FILE_ATTRIBUTES) {
    return {};
  }

  // Stage a content-hashed copy under %ProgramData%\QuanClash\AppFlow\<hash>\
  // (falling back to %LOCALAPPDATA%\QuanClash\AppFlow\<hash>\) with explicit
  // sandbox-readable RX permissions so AppContainer/LPAC/Restricted Chromium
  // children can always load the exact current hook DLL without ever being
  // blocked by a locked or admin-owned previous version.
  const std::wstring content_tag = ComputeFileContentTag(source);
  PWSTR prog_data = nullptr;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_ProgramData, 0, nullptr,
                                     &prog_data)) &&
      prog_data != nullptr) {
    const std::wstring root(prog_data);
    CoTaskMemFree(prog_data);
    std::wstring staged;
    if (TryStageHookDllInRoot(root, source, content_tag, &staged)) {
      return staged;
    }
  }
  PWSTR local_app_data = nullptr;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_LocalAppData, 0, nullptr,
                                     &local_app_data)) &&
      local_app_data != nullptr) {
    const std::wstring root(local_app_data);
    CoTaskMemFree(local_app_data);
    std::wstring staged;
    if (TryStageHookDllInRoot(root, source, content_tag, &staged)) {
      return staged;
    }
  }

  return source;
}

bool AppFlowSessionManager::ResolveHookInitRva(const std::wstring& dll_path,
                                               uintptr_t* out_rva) const {
  // Load without executing DllMain just to resolve the exported RVA cleanly.
  HMODULE mod = LoadLibraryExW(dll_path.c_str(), nullptr,
                               DONT_RESOLVE_DLL_REFERENCES);
  if (mod == nullptr) {
    return false;
  }
  FARPROC proc = GetProcAddress(mod, kHookInitExportName);
  if (proc == nullptr) {
    FreeLibrary(mod);
    return false;
  }
  *out_rva = reinterpret_cast<uintptr_t>(proc) -
             reinterpret_cast<uintptr_t>(mod);
  FreeLibrary(mod);
  return true;
}

ExecutableInspection AppFlowSessionManager::InspectExecutable(
    const std::string& utf8_path) const {
  ExecutableInspection result;
  const std::wstring wpath = Utf8ToWide(utf8_path);
  if (wpath.empty()) {
    result.arch = "missing";
    result.error_code = "invalid_path";
    return result;
  }

  wchar_t full_path[kMaxPathChars] = {};
  const DWORD n = GetFullPathNameW(
      wpath.c_str(), static_cast<DWORD>(kMaxPathChars), full_path, nullptr);
  const std::wstring resolved =
      (n > 0 && n < kMaxPathChars) ? std::wstring(full_path) : wpath;

  const DWORD attrs = GetFileAttributesW(resolved.c_str());
  if (attrs == INVALID_FILE_ATTRIBUTES || (attrs & FILE_ATTRIBUTE_DIRECTORY)) {
    result.exists = false;
    result.arch = "missing";
    result.error_code = "file_not_found";
    return result;
  }

  result.exists = true;
  result.canonical_path = WideToUtf8(resolved);
  const wchar_t* fname = PathFindFileNameW(resolved.c_str());
  std::wstring stem = fname ? std::wstring(fname) : resolved;
  const size_t dot = stem.rfind(L'.');
  if (dot != std::wstring::npos) {
    stem = stem.substr(0, dot);
  }
  result.display_name = WideToUtf8(stem);

  if (IsSelfOrCoreBinary(resolved)) {
    result.arch = DetectPeArchitecture(resolved);
    result.supported_x64 = false;
    result.error_code = "excluded_binary";
    return result;
  }

  result.arch = DetectPeArchitecture(resolved);
  result.supported_x64 = (result.arch == "x64");
  if (!result.supported_x64) {
    result.error_code = "unsupported_arch";
  } else {
    const std::wstring friendly = ReadPeFriendlyName(resolved);
    if (!friendly.empty()) {
      result.display_name = WideToUtf8(friendly);
    }
  }
  return result;
}

std::vector<uint8_t> AppFlowSessionManager::ExtractExecutableIconPng(
    const std::string& utf8_path) const {
  const std::wstring wpath = Utf8ToWide(utf8_path);
  if (wpath.empty() ||
      GetFileAttributesW(wpath.c_str()) == INVALID_FILE_ATTRIBUTES) {
    return {};
  }

  HICON hicon = nullptr;
  UINT extracted = PrivateExtractIconsW(wpath.c_str(), 0, 48, 48, &hicon,
                                        nullptr, 1, LR_DEFAULTCOLOR);
  if (extracted == 0 || hicon == nullptr) {
    SHFILEINFOW sfi = {};
    if (SHGetFileInfoW(wpath.c_str(), 0, &sfi, sizeof(sfi),
                       SHGFI_ICON | SHGFI_LARGEICON) != 0) {
      hicon = sfi.hIcon;
    }
  }
  if (hicon == nullptr) {
    return {};
  }

  ICONINFO ii = {};
  if (!GetIconInfo(hicon, &ii)) {
    DestroyIcon(hicon);
    return {};
  }

  BITMAP bm = {};
  if (ii.hbmColor == nullptr ||
      GetObjectW(ii.hbmColor, sizeof(BITMAP), &bm) == 0 || bm.bmWidth <= 0 ||
      bm.bmHeight <= 0) {
    if (ii.hbmColor != nullptr) DeleteObject(ii.hbmColor);
    if (ii.hbmMask != nullptr) DeleteObject(ii.hbmMask);
    DestroyIcon(hicon);
    return {};
  }

  const int w = bm.bmWidth;
  const int h = bm.bmHeight;
  std::vector<uint8_t> pixels(static_cast<size_t>(w) * static_cast<size_t>(h) *
                              4);

  BITMAPINFO bmi = {};
  bmi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  bmi.bmiHeader.biWidth = w;
  bmi.bmiHeader.biHeight = -h;  // Top-down DIB.
  bmi.bmiHeader.biPlanes = 1;
  bmi.bmiHeader.biBitCount = 32;
  bmi.bmiHeader.biCompression = BI_RGB;

  HDC hdc = GetDC(nullptr);
  const int lines = GetDIBits(hdc, ii.hbmColor, 0, static_cast<UINT>(h),
                              pixels.data(), &bmi, DIB_RGB_COLORS);

  bool has_alpha = false;
  if (lines > 0) {
    for (size_t i = 3; i < pixels.size(); i += 4) {
      if (pixels[i] != 0) {
        has_alpha = true;
        break;
      }
    }
    if (!has_alpha && ii.hbmMask != nullptr) {
      std::vector<uint8_t> mask_pixels(static_cast<size_t>(w) *
                                       static_cast<size_t>(h) * 4);
      if (GetDIBits(hdc, ii.hbmMask, 0, static_cast<UINT>(h),
                    mask_pixels.data(), &bmi, DIB_RGB_COLORS) > 0) {
        for (size_t i = 0; i < pixels.size(); i += 4) {
          // Black pixel in mask means opaque foreground; white means transparent.
          pixels[i + 3] = (mask_pixels[i] == 0) ? 255 : 0;
        }
      } else {
        for (size_t i = 3; i < pixels.size(); i += 4) {
          pixels[i] = 255;
        }
      }
    }
  }

  ReleaseDC(nullptr, hdc);
  if (ii.hbmColor != nullptr) DeleteObject(ii.hbmColor);
  if (ii.hbmMask != nullptr) DeleteObject(ii.hbmMask);
  DestroyIcon(hicon);

  if (lines <= 0) {
    return {};
  }

  const HRESULT co_hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  const bool need_uninit = SUCCEEDED(co_hr);

  std::vector<uint8_t> png_bytes;
  IWICImagingFactory* factory = nullptr;
  if (SUCCEEDED(CoCreateInstance(CLSID_WICImagingFactory, nullptr,
                                 CLSCTX_INPROC_SERVER,
                                 IID_PPV_ARGS(&factory))) &&
      factory != nullptr) {
    IStream* stream = nullptr;
    if (SUCCEEDED(CreateStreamOnHGlobal(nullptr, TRUE, &stream)) &&
        stream != nullptr) {
      IWICBitmapEncoder* encoder = nullptr;
      if (SUCCEEDED(factory->CreateEncoder(GUID_ContainerFormatPng, nullptr,
                                           &encoder)) &&
          encoder != nullptr) {
        if (SUCCEEDED(
                encoder->Initialize(stream, WICBitmapEncoderNoCache))) {
          IWICBitmapFrameEncode* frame = nullptr;
          if (SUCCEEDED(encoder->CreateNewFrame(&frame, nullptr)) &&
              frame != nullptr) {
            if (SUCCEEDED(frame->Initialize(nullptr)) &&
                SUCCEEDED(frame->SetSize(static_cast<UINT>(w),
                                         static_cast<UINT>(h)))) {
              WICPixelFormatGUID fmt = GUID_WICPixelFormat32bppBGRA;
              if (SUCCEEDED(frame->SetPixelFormat(&fmt)) &&
                  SUCCEEDED(frame->WritePixels(
                      static_cast<UINT>(h), static_cast<UINT>(w * 4),
                      static_cast<UINT>(pixels.size()), pixels.data())) &&
                  SUCCEEDED(frame->Commit()) &&
                  SUCCEEDED(encoder->Commit())) {
                HGLOBAL hmem = nullptr;
                if (SUCCEEDED(GetHGlobalFromStream(stream, &hmem)) &&
                    hmem != nullptr) {
                  const SIZE_T sz = GlobalSize(hmem);
                  const void* ptr = GlobalLock(hmem);
                  if (ptr != nullptr && sz > 0) {
                    const auto* raw = static_cast<const uint8_t*>(ptr);
                    png_bytes.assign(raw, raw + sz);
                  }
                  if (ptr != nullptr) {
                    GlobalUnlock(hmem);
                  }
                }
              }
            }
            frame->Release();
          }
        }
        encoder->Release();
      }
      stream->Release();
    }
    factory->Release();
  }

  if (need_uninit) {
    CoUninitialize();
  }
  return png_bytes;
}

std::vector<DiscoveredApp> AppFlowSessionManager::DiscoverInstalledApps() const {
  std::vector<DiscoveredApp> apps;
  std::unordered_map<std::wstring, size_t> seen_index;

  auto try_add = [&](const std::wstring& raw_name,
                     const std::wstring& raw_exe,
                     const std::wstring& publisher,
                     bool prefer_name) {
    const std::wstring exe = CleanExecutableCandidate(raw_exe);
    if (exe.empty() || IsSelfOrCoreBinary(exe)) {
      return;
    }
    const std::wstring key = ToLowerWide(exe);

    std::wstring name = raw_name;
    while (!name.empty() && iswspace(name.front())) name.erase(name.begin());
    while (!name.empty() && iswspace(name.back())) name.pop_back();
    if (name.size() > 4 &&
        ToLowerWide(name.substr(name.size() - 4)) == L".exe") {
      name.resize(name.size() - 4);
    }

    auto existing = seen_index.find(key);
    if (existing != seen_index.end()) {
      auto& cur = apps[existing->second];
      if (prefer_name && !name.empty()) {
        cur.name = WideToUtf8(name);
      }
      if (cur.publisher.empty() && !publisher.empty()) {
        cur.publisher = WideToUtf8(publisher);
      }
      return;
    }

    if (DetectPeArchitecture(exe) != "x64") {
      return;
    }

    if (name.empty()) {
      name = ReadPeFriendlyName(exe);
    }
    if (name.empty()) {
      const wchar_t* fname = PathFindFileNameW(exe.c_str());
      name = fname ? std::wstring(fname) : exe;
      const size_t dot = name.rfind(L'.');
      if (dot != std::wstring::npos) name = name.substr(0, dot);
    }

    DiscoveredApp item;
    item.name = WideToUtf8(name);
    item.executable_path = WideToUtf8(exe);
    item.publisher = WideToUtf8(publisher);
    seen_index[key] = apps.size();
    apps.push_back(std::move(item));
  };

  // 1. Scan Start Menu Programs & Desktop shortcuts (.lnk) - primary source for
  // real user-facing desktop applications (Chrome, Edge, VS Code, Telegram,
  // Discord, Steam, WeChat, etc.).
  const HRESULT co_hr = CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  const bool need_uninit = SUCCEEDED(co_hr);

  auto scan_shortcuts = [&](const std::wstring& root_dir, int max_depth) {
    struct DirEntry {
      std::wstring path;
      int depth;
    };
    std::vector<DirEntry> stack;
    stack.push_back({root_dir, 0});
    while (!stack.empty()) {
      DirEntry cur = std::move(stack.back());
      stack.pop_back();
      const std::wstring pattern = cur.path + L"\\*";
      WIN32_FIND_DATAW fd = {};
      HANDLE h = FindFirstFileW(pattern.c_str(), &fd);
      if (h == INVALID_HANDLE_VALUE) {
        continue;
      }
      do {
        if (wcscmp(fd.cFileName, L".") == 0 ||
            wcscmp(fd.cFileName, L"..") == 0) {
          continue;
        }
        const std::wstring full = cur.path + L"\\" + fd.cFileName;
        if ((fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0) {
          if (cur.depth < max_depth) {
            stack.push_back({full, cur.depth + 1});
          }
          continue;
        }
        const std::wstring fname_lower = ToLowerWide(fd.cFileName);
        if (fname_lower.size() <= 4 ||
            fname_lower.substr(fname_lower.size() - 4) != L".lnk") {
          continue;
        }
        if (fname_lower.find(L"uninstall") != std::wstring::npos ||
            fname_lower.find(L"\u5378\u8F7D") != std::wstring::npos ||
            fname_lower.find(L"help") != std::wstring::npos ||
            fname_lower.find(L"readme") != std::wstring::npos) {
          continue;
        }
        const std::wstring target = ResolveShortcutTarget(full);
        if (target.empty()) {
          continue;
        }
        std::wstring stem(fd.cFileName);
        stem.resize(stem.size() - 4);
        try_add(stem, target, L"", true);
      } while (FindNextFileW(h, &fd));
      FindClose(h);
    }
  };

  const KNOWNFOLDERID kShortcutFolders[] = {
      FOLDERID_Programs,
      FOLDERID_CommonPrograms,
      FOLDERID_Desktop,
      FOLDERID_PublicDesktop,
  };
  for (const auto& folder_id : kShortcutFolders) {
    PWSTR folder_path = nullptr;
    if (SUCCEEDED(SHGetKnownFolderPath(folder_id, 0, nullptr, &folder_path)) &&
        folder_path != nullptr) {
      const bool is_desktop =
          (folder_id == FOLDERID_Desktop ||
           folder_id == FOLDERID_PublicDesktop);
      scan_shortcuts(folder_path, is_desktop ? 0 : 4);
      CoTaskMemFree(folder_path);
    }
  }

  // Also scan Taskbar pinned shortcuts for the user's most-used apps.
  PWSTR roaming_path = nullptr;
  if (SUCCEEDED(SHGetKnownFolderPath(FOLDERID_RoamingAppData, 0, nullptr,
                                     &roaming_path)) &&
      roaming_path != nullptr) {
    const std::wstring taskbar_dir =
        std::wstring(roaming_path) +
        L"\\Microsoft\\Internet Explorer\\Quick Launch\\User Pinned\\TaskBar";
    scan_shortcuts(taskbar_dir, 0);
    CoTaskMemFree(roaming_path);
  }

  if (need_uninit) {
    CoUninitialize();
  }

  // 2. Scan Registry Uninstall keys (HKCU + HKLM 64-bit + HKLM 32-bit),
  // falling back from DisplayIcon to InstallLocation when DisplayIcon is an
  // .ico file or omitted.
  const struct {
    HKEY root;
    const wchar_t* subkey;
    REGSAM flags;
  } kUninstallRoots[] = {
      {HKEY_CURRENT_USER,
       L"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall",
       KEY_READ | KEY_WOW64_64KEY},
      {HKEY_LOCAL_MACHINE,
       L"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall",
       KEY_READ | KEY_WOW64_64KEY},
      {HKEY_LOCAL_MACHINE,
       L"Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall",
       KEY_READ | KEY_WOW64_32KEY},
  };

  for (const auto& entry : kUninstallRoots) {
    HKEY root_key = nullptr;
    if (RegOpenKeyExW(entry.root, entry.subkey, 0, entry.flags, &root_key) !=
        ERROR_SUCCESS) {
      continue;
    }
    for (DWORD idx = 0; idx < 2048; ++idx) {
      wchar_t sub_name[256] = {};
      DWORD sub_len = static_cast<DWORD>(std::size(sub_name));
      if (RegEnumKeyExW(root_key, idx, sub_name, &sub_len, nullptr, nullptr,
                        nullptr, nullptr) != ERROR_SUCCESS) {
        break;
      }
      HKEY app_key = nullptr;
      if (RegOpenKeyExW(root_key, sub_name, 0, entry.flags, &app_key) !=
          ERROR_SUCCESS) {
        continue;
      }
      const std::wstring display_name = ReadRegString(app_key, L"DisplayName");
      const std::wstring display_icon = ReadRegString(app_key, L"DisplayIcon");
      const std::wstring install_loc =
          ReadRegString(app_key, L"InstallLocation");
      const std::wstring publisher = ReadRegString(app_key, L"Publisher");
      RegCloseKey(app_key);

      if (display_name.empty()) {
        continue;
      }
      std::wstring candidate = CleanExecutableCandidate(display_icon);
      if (candidate.empty() && !install_loc.empty()) {
        candidate = FindPrimaryExeInDirectory(install_loc, display_name);
      }
      if (!candidate.empty()) {
        try_add(display_name, candidate, publisher, false);
      }
    }
    RegCloseKey(root_key);
  }

  // 3. Scan Registry App Paths (HKCU + HKLM 64/32-bit).
  const struct {
    HKEY root;
    REGSAM flags;
  } kAppPathRoots[] = {
      {HKEY_CURRENT_USER, KEY_READ | KEY_WOW64_64KEY},
      {HKEY_LOCAL_MACHINE, KEY_READ | KEY_WOW64_64KEY},
      {HKEY_LOCAL_MACHINE, KEY_READ | KEY_WOW64_32KEY},
  };
  for (const auto& entry : kAppPathRoots) {
    HKEY ap_key = nullptr;
    if (RegOpenKeyExW(
            entry.root,
            L"Software\\Microsoft\\Windows\\CurrentVersion\\App Paths", 0,
            entry.flags, &ap_key) != ERROR_SUCCESS) {
      continue;
    }
    for (DWORD idx = 0; idx < 1024; ++idx) {
      wchar_t sub_name[256] = {};
      DWORD sub_len = static_cast<DWORD>(std::size(sub_name));
      if (RegEnumKeyExW(ap_key, idx, sub_name, &sub_len, nullptr, nullptr,
                        nullptr, nullptr) != ERROR_SUCCESS) {
        break;
      }
      HKEY item_key = nullptr;
      if (RegOpenKeyExW(ap_key, sub_name, 0, entry.flags, &item_key) !=
          ERROR_SUCCESS) {
        continue;
      }
      const std::wstring exe_val = ReadRegString(item_key, nullptr);
      RegCloseKey(item_key);
      if (!exe_val.empty()) {
        try_add(L"", exe_val, L"", false);
      }
    }
    RegCloseKey(ap_key);
  }

  std::sort(apps.begin(), apps.end(),
            [](const DiscoveredApp& a, const DiscoveredApp& b) {
              return _stricmp(a.name.c_str(), b.name.c_str()) < 0;
            });
  return apps;
}

bool AppFlowSessionManager::VerifyLoopbackSocks5(
    uint16_t port,
    const std::string& username,
    const std::string& password,
    std::string* out_err_code) const {
  SOCKET s = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
  if (s == INVALID_SOCKET) {
    *out_err_code = "loopback_socket_failed";
    return false;
  }
  const DWORD timeout_ms = 2500;
  setsockopt(s, SOL_SOCKET, SO_RCVTIMEO,
             reinterpret_cast<const char*>(&timeout_ms), sizeof(timeout_ms));
  setsockopt(s, SOL_SOCKET, SO_SNDTIMEO,
             reinterpret_cast<const char*>(&timeout_ms), sizeof(timeout_ms));

  sockaddr_in addr = {};
  addr.sin_family = AF_INET;
  addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
  addr.sin_port = htons(port);

  if (connect(s, reinterpret_cast<const sockaddr*>(&addr), sizeof(addr)) != 0) {
    closesocket(s);
    *out_err_code = "loopback_unreachable";
    return false;
  }

  const uint8_t greeting[3] = {0x05, 0x01, 0x02};
  uint8_t choice[2] = {};
  if (!SendAllExact(s, greeting, sizeof(greeting)) ||
      !RecvAllExact(s, choice, sizeof(choice)) || choice[0] != 0x05 ||
      choice[1] != 0x02) {
    closesocket(s);
    *out_err_code = "socks_auth_method_rejected";
    return false;
  }

  std::vector<uint8_t> auth;
  auth.push_back(0x01);
  auth.push_back(static_cast<uint8_t>(username.size()));
  auth.insert(auth.end(), username.begin(), username.end());
  auth.push_back(static_cast<uint8_t>(password.size()));
  auth.insert(auth.end(), password.begin(), password.end());

  uint8_t reply[2] = {};
  if (!SendAllExact(s, auth.data(), auth.size()) ||
      !RecvAllExact(s, reply, sizeof(reply)) || reply[1] != 0x00) {
    closesocket(s);
    *out_err_code = "socks_auth_failed";
    return false;
  }

  closesocket(s);
  return true;
}

bool AppFlowSessionManager::InjectAndInitializeProcess(
    const std::shared_ptr<Session>& session,
    HANDLE process_handle,
    DWORD pid,
    uintptr_t init_rva,
    std::string* out_stage,
    std::string* out_err_code,
    DWORD* out_win32_err) const {
  // 1. Prepare configuration block directly in target memory and duplicate the
  // session stats mapping handle into the target so Medium, Low-Integrity, and
  // AppContainer child processes can all initialize without BaseNamedObjects
  // namespace isolation issues.
  AppFlowConfigBlock cfg = {};
  cfg.magic = kProtocolMagic;
  cfg.version = kProtocolVersion;
  cfg.controllerPid = GetCurrentProcessId();
  cfg.targetPid = pid;
  cfg.socksPortV4 = session->socks_port_v4;
  cfg.socksPortV6 = session->socks_port_v6;
  cfg.excludedPidCount = static_cast<uint32_t>(
      std::min<size_t>(session->excluded_pids.size(), kMaxExcludedPids));
  for (uint32_t i = 0; i < cfg.excludedPidCount; ++i) {
    cfg.excludedPids[i] = session->excluded_pids[i];
  }
  strncpy_s(cfg.sessionId, kMaxSessionIdChars, session->session_id.c_str(),
            _TRUNCATE);
  strncpy_s(cfg.username, kMaxCredChars, session->username.c_str(), _TRUNCATE);
  strncpy_s(cfg.password, kMaxCredChars, session->password.c_str(), _TRUNCATE);
  strncpy_s(cfg.authToken, kMaxTokenChars, session->auth_token.c_str(),
            _TRUNCATE);
  wcsncpy_s(cfg.pipeName, kMaxPipeNameChars, session->pipe_name.c_str(),
            _TRUNCATE);
  wcsncpy_s(cfg.statsSectionName, kMaxSectionNameChars,
            session->stats_section_name.c_str(), _TRUNCATE);
  wcsncpy_s(cfg.hookDllPath, kMaxPathChars, session->hook_dll_path.c_str(),
            _TRUNCATE);

  if (session->stats_mapping != nullptr) {
    HANDLE dup_stats = nullptr;
    if (DuplicateHandle(GetCurrentProcess(), session->stats_mapping,
                        process_handle, &dup_stats, FILE_MAP_ALL_ACCESS, FALSE,
                        0)) {
      cfg.duplicatedStatsHandle = reinterpret_cast<uint64_t>(dup_stats);
    }
  }
  if (session->fake_ip_mapping != nullptr) {
    HANDLE dup_fake_ip = nullptr;
    if (DuplicateHandle(GetCurrentProcess(), session->fake_ip_mapping,
                        process_handle, &dup_fake_ip, FILE_MAP_ALL_ACCESS,
                        FALSE, 0)) {
      cfg.duplicatedFakeIpHandle = reinterpret_cast<uint64_t>(dup_fake_ip);
    }
  }

  void* remote_cfg =
      VirtualAllocEx(process_handle, nullptr, sizeof(AppFlowConfigBlock),
                     MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
  if (remote_cfg == nullptr) {
    *out_win32_err = GetLastError();
    *out_stage = "prepare_config";
    *out_err_code = "remote_cfg_alloc_failed";
    return false;
  }

  SIZE_T cfg_written = 0;
  if (!WriteProcessMemory(process_handle, remote_cfg, &cfg,
                          sizeof(AppFlowConfigBlock), &cfg_written) ||
      cfg_written != sizeof(AppFlowConfigBlock)) {
    *out_win32_err = GetLastError();
    VirtualFreeEx(process_handle, remote_cfg, 0, MEM_RELEASE);
    *out_stage = "prepare_config";
    *out_err_code = "remote_cfg_write_failed";
    return false;
  }

  auto cleanup_cfg = [&]() {
    if (remote_cfg != nullptr) {
      VirtualFreeEx(process_handle, remote_cfg, 0, MEM_RELEASE);
      remote_cfg = nullptr;
    }
  };

  // 2. Load QuanClashAppFlowHook64.dll into the suspended process.
  const size_t path_bytes =
      (session->hook_dll_path.size() + 1) * sizeof(wchar_t);
  void* remote_path = VirtualAllocEx(process_handle, nullptr, path_bytes,
                                     MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
  if (remote_path == nullptr) {
    *out_win32_err = GetLastError();
    cleanup_cfg();
    *out_stage = "inject_dll";
    *out_err_code = "remote_alloc_failed";
    return false;
  }

  SIZE_T written = 0;
  if (!WriteProcessMemory(process_handle, remote_path,
                          session->hook_dll_path.c_str(), path_bytes,
                          &written) ||
      written != path_bytes) {
    *out_win32_err = GetLastError();
    VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
    cleanup_cfg();
    *out_stage = "inject_dll";
    *out_err_code = "remote_write_failed";
    return false;
  }

  HMODULE k32 = GetModuleHandleW(L"kernel32.dll");
  auto load_lib = reinterpret_cast<LPTHREAD_START_ROUTINE>(
      GetProcAddress(k32, "LoadLibraryW"));
  if (load_lib == nullptr) {
    VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
    cleanup_cfg();
    *out_stage = "inject_dll";
    *out_err_code = "loadlibrary_missing";
    *out_win32_err = ERROR_PROC_NOT_FOUND;
    return false;
  }

  HANDLE load_thread = CreateRemoteThread(process_handle, nullptr, 0, load_lib,
                                          remote_path, 0, nullptr);
  if (load_thread == nullptr) {
    *out_win32_err = GetLastError();
    VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
    cleanup_cfg();
    *out_stage = "inject_dll";
    *out_err_code = "remote_thread_failed";
    return false;
  }

  const DWORD load_wait = WaitForSingleObject(load_thread, 8000);
  CloseHandle(load_thread);
  VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
  if (load_wait != WAIT_OBJECT_0) {
    cleanup_cfg();
    *out_stage = "inject_dll";
    *out_err_code = "dll_load_timeout";
    *out_win32_err = ERROR_TIMEOUT;
    return false;
  }

  // 3. Locate the exact 64-bit base of our hook DLL in the remote process.
  uintptr_t remote_base = 0;
  if (!FindRemoteModuleBase(process_handle, ToLowerWide(kHookDllFileName),
                            &remote_base)) {
    cleanup_cfg();
    *out_stage = "inject_dll";
    *out_err_code = "hook_module_not_loaded";
    *out_win32_err = ERROR_MOD_NOT_FOUND;
    return false;
  }

  // 4. Execute AppFlowInitialize(remote_cfg) outside Loader Lock while the
  // target main thread remains suspended.
  auto remote_init =
      reinterpret_cast<LPTHREAD_START_ROUTINE>(remote_base + init_rva);
  HANDLE init_thread = CreateRemoteThread(process_handle, nullptr, 0,
                                          remote_init, remote_cfg, 0, nullptr);
  if (init_thread == nullptr) {
    *out_win32_err = GetLastError();
    cleanup_cfg();
    *out_stage = "init_hook";
    *out_err_code = "init_thread_failed";
    return false;
  }

  const DWORD init_wait = WaitForSingleObject(init_thread, 8000);
  DWORD init_exit = 0xFFFFFFFFu;
  if (init_wait == WAIT_OBJECT_0) {
    GetExitCodeThread(init_thread, &init_exit);
  }
  CloseHandle(init_thread);

  AppFlowConfigBlock verify_cfg = {};
  SIZE_T read_back = 0;
  const bool ack_read =
      (init_wait == WAIT_OBJECT_0 && init_exit == 0) &&
      ReadProcessMemory(process_handle, remote_cfg, &verify_cfg,
                        sizeof(verify_cfg), &read_back) &&
      read_back == sizeof(verify_cfg);
  cleanup_cfg();

  if (init_wait != WAIT_OBJECT_0) {
    *out_stage = "init_hook";
    *out_err_code = "hook_init_timeout";
    *out_win32_err = ERROR_TIMEOUT;
    return false;
  }
  if (init_exit != 0) {
    *out_stage = "init_hook";
    *out_err_code = "hook_init_code_" + std::to_string(init_exit);
    *out_win32_err = init_exit;
    return false;
  }

  // Verify either direct memory ack or authenticated pipe HELLO succeeded.
  bool confirmed = ack_read && verify_cfg.initAckMagic == kInitAckMagic;
  {
    std::lock_guard<std::mutex> lock(session->state_mu);
    if (session->hello_pids.count(pid) > 0) {
      confirmed = true;
    } else if (confirmed) {
      session->hello_pids.insert(pid);
    }
  }
  if (!confirmed) {
    *out_stage = "init_hook";
    *out_err_code = "hello_ack_missing";
    *out_win32_err = ERROR_INVALID_STATE;
    return false;
  }
  return true;
}

bool AppFlowSessionManager::QueueApcInitializeProcess(
    const std::shared_ptr<Session>& session,
    HANDLE process_handle,
    HANDLE thread_handle,
    DWORD pid,
    std::string* out_stage,
    std::string* out_err_code,
    DWORD* out_win32_err) const {
  if (thread_handle == nullptr) {
    *out_stage = "inject_apc";
    *out_err_code = "thread_handle_missing";
    *out_win32_err = ERROR_INVALID_HANDLE;
    return false;
  }

  AppFlowConfigBlock cfg = {};
  cfg.magic = kProtocolMagic;
  cfg.version = kProtocolVersion;
  cfg.controllerPid = GetCurrentProcessId();
  cfg.targetPid = pid;
  cfg.socksPortV4 = session->socks_port_v4;
  cfg.socksPortV6 = session->socks_port_v6;
  cfg.excludedPidCount = static_cast<uint32_t>(
      std::min<size_t>(session->excluded_pids.size(), kMaxExcludedPids));
  for (uint32_t i = 0; i < cfg.excludedPidCount; ++i) {
    cfg.excludedPids[i] = session->excluded_pids[i];
  }
  strncpy_s(cfg.sessionId, kMaxSessionIdChars, session->session_id.c_str(),
            _TRUNCATE);
  strncpy_s(cfg.username, kMaxCredChars, session->username.c_str(), _TRUNCATE);
  strncpy_s(cfg.password, kMaxCredChars, session->password.c_str(), _TRUNCATE);
  strncpy_s(cfg.authToken, kMaxTokenChars, session->auth_token.c_str(),
            _TRUNCATE);
  wcsncpy_s(cfg.pipeName, kMaxPipeNameChars, session->pipe_name.c_str(),
            _TRUNCATE);
  wcsncpy_s(cfg.statsSectionName, kMaxSectionNameChars,
            session->stats_section_name.c_str(), _TRUNCATE);
  wcsncpy_s(cfg.hookDllPath, kMaxPathChars, session->hook_dll_path.c_str(),
            _TRUNCATE);

  HMODULE k32 = GetModuleHandleW(L"kernel32.dll");
  auto load_lib =
      reinterpret_cast<PAPCFUNC>(GetProcAddress(k32, "LoadLibraryW"));
  if (load_lib == nullptr) {
    *out_stage = "inject_apc";
    *out_err_code = "loadlibrary_missing";
    *out_win32_err = ERROR_PROC_NOT_FOUND;
    return false;
  }

  const size_t path_bytes =
      (session->hook_dll_path.size() + 1) * sizeof(wchar_t);
  void* remote_path = VirtualAllocEx(process_handle, nullptr, path_bytes,
                                     MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE);
  if (remote_path == nullptr) {
    *out_win32_err = GetLastError();
    *out_stage = "inject_apc";
    *out_err_code = "remote_alloc_failed";
    return false;
  }
  SIZE_T mem_written = 0;
  if (!WriteProcessMemory(process_handle, remote_path,
                          session->hook_dll_path.c_str(), path_bytes,
                          &mem_written) ||
      mem_written != path_bytes) {
    *out_win32_err = GetLastError();
    VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
    *out_stage = "inject_apc";
    *out_err_code = "remote_write_failed";
    return false;
  }

  if (session->stats_mapping != nullptr) {
    HANDLE dup_stats = nullptr;
    if (DuplicateHandle(GetCurrentProcess(), session->stats_mapping,
                        process_handle, &dup_stats, FILE_MAP_ALL_ACCESS, FALSE,
                        0)) {
      cfg.duplicatedStatsHandle = reinterpret_cast<uint64_t>(dup_stats);
    }
  }
  if (session->fake_ip_mapping != nullptr) {
    HANDLE dup_fake_ip = nullptr;
    if (DuplicateHandle(GetCurrentProcess(), session->fake_ip_mapping,
                        process_handle, &dup_fake_ip, FILE_MAP_ALL_ACCESS,
                        FALSE, 0)) {
      cfg.duplicatedFakeIpHandle = reinterpret_cast<uint64_t>(dup_fake_ip);
    }
  }

  // Write per-PID config file beside the staged hook DLL (inheriting sandbox
  // Read ACL) so AppFlowApcInit reads it immediately after LoadLibraryW.
  const std::wstring dir = DirectoryOfPath(session->hook_dll_path);
  wchar_t cfg_path[kMaxPathChars] = {};
  swprintf_s(cfg_path, kMaxPathChars, L"%ls\\appflow_cfg_%lu.bin", dir.c_str(),
             pid);
  HANDLE f = CreateFileW(cfg_path, GENERIC_WRITE,
                         FILE_SHARE_READ | FILE_SHARE_DELETE, nullptr,
                         CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
  if (f == INVALID_HANDLE_VALUE) {
    *out_win32_err = GetLastError();
    VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
    *out_stage = "prepare_config";
    *out_err_code = "apc_cfg_file_failed";
    return false;
  }
  DWORD file_written = 0;
  const BOOL write_ok =
      WriteFile(f, &cfg, sizeof(cfg), &file_written, nullptr) &&
      file_written == sizeof(cfg);
  CloseHandle(f);
  if (!write_ok) {
    *out_win32_err = GetLastError();
    VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
    DeleteFileW(cfg_path);
    *out_stage = "prepare_config";
    *out_err_code = "apc_cfg_write_failed";
    return false;
  }
  GrantSandboxReadExecuteAcl(cfg_path, false);

  if (QueueUserAPC(load_lib, thread_handle,
                   reinterpret_cast<ULONG_PTR>(remote_path)) == 0) {
    *out_win32_err = GetLastError();
    VirtualFreeEx(process_handle, remote_path, 0, MEM_RELEASE);
    DeleteFileW(cfg_path);
    *out_stage = "inject_apc";
    *out_err_code = "queue_apc_failed";
    return false;
  }
  return true;
}

StartSessionResult AppFlowSessionManager::StartSession(
    const StartSessionRequest& req) {
  StartSessionResult res;
  res.snapshot.session_id = req.session_id;
  res.snapshot.status = "failed";

  auto fail = [&](const std::string& stage,
                  const std::string& code,
                  const std::string& message) -> StartSessionResult {
    res.ok = false;
    res.snapshot.status = "failed";
    res.snapshot.error_stage = stage;
    res.snapshot.error_code = code;
    res.snapshot.error_message = message;
    return res;
  };

  if (req.session_id.empty() || req.executable_path.empty() ||
      req.socks_port_v4 == 0 || req.username.empty() || req.password.empty()) {
    return fail("validate", "invalid_request",
                "Missing required session parameters.");
  }

  {
    std::lock_guard<std::mutex> lock(sessions_mu_);
    if (sessions_.count(req.session_id) > 0) {
      return fail("validate", "session_exists",
                  "Session ID is already active.");
    }
  }

  // 1. Validate target executable exists, is not QuanClash/Mihomo, and is x64.
  const ExecutableInspection inspect = InspectExecutable(req.executable_path);
  if (!inspect.exists) {
    return fail("validate", "file_not_found",
                "Target executable does not exist.");
  }
  if (inspect.error_code == "excluded_binary") {
    return fail("validate", "excluded_binary",
                "QuanClash and Mihomo binaries cannot be captured.");
  }
  if (!inspect.supported_x64) {
    return fail("validate", "unsupported_arch",
                "Only Windows x64 executables are supported.");
  }

  const std::wstring hook_dll = ResolveHookDllPath();
  if (hook_dll.empty()) {
    return fail("prepare_hook", "hook_dll_missing",
                "QuanClashAppFlowHook64.dll was not found beside QuanClash.");
  }

  uintptr_t init_rva = 0;
  if (!ResolveHookInitRva(hook_dll, &init_rva)) {
    return fail("prepare_hook", "hook_export_missing",
                "Failed to resolve hook initialization entry point.");
  }

  // 2. Verify private loopback Mihomo SOCKS5 inbound reachability + credentials.
  std::string probe_err;
  if (!VerifyLoopbackSocks5(req.socks_port_v4, req.username, req.password,
                            &probe_err)) {
    return fail("verify_route", probe_err,
                "Private loopback Mihomo inbound is unreachable.");
  }

  // 3. Create session state, Job Object + IOCP, shared stats, and pipe server.
  auto session = std::make_shared<Session>();
  session->session_id = req.session_id;
  session->exe_path = Utf8ToWide(inspect.canonical_path);
  session->hook_dll_path = hook_dll;
  session->auth_token = RandomHexToken(24);
  session->socks_port_v4 = req.socks_port_v4;
  session->socks_port_v6 = req.socks_port_v6;
  session->username = req.username;
  session->password = req.password;
  session->excluded_pids = req.excluded_pids;

  const std::string suffix = RandomHexToken(8);
  session->pipe_name = L"\\\\.\\pipe\\QuanClashAppFlow_" +
                       Utf8ToWide(req.session_id) + L"_" + Utf8ToWide(suffix);
  session->stats_section_name = L"Local\\QuanClashAppFlowStats_" +
                                Utf8ToWide(req.session_id) + L"_" +
                                Utf8ToWide(suffix);

  CurrentUserSecurity sec;
  if (!sec.Init()) {
    return fail("prepare_session", "security_descriptor_failed",
                "Failed to initialize current-user security descriptor.");
  }

  session->stats_mapping = CreateFileMappingW(
      INVALID_HANDLE_VALUE, &sec.sa, PAGE_READWRITE, 0,
      sizeof(AppFlowStatsBlock), session->stats_section_name.c_str());
  if (session->stats_mapping == nullptr) {
    return fail("prepare_session", "stats_mapping_failed",
                "Failed to create session telemetry mapping.");
  }
  session->stats = static_cast<AppFlowStatsBlock*>(MapViewOfFile(
      session->stats_mapping, FILE_MAP_ALL_ACCESS, 0, 0,
      sizeof(AppFlowStatsBlock)));
  if (session->stats == nullptr) {
    ShutdownSession(session, false);
    return fail("prepare_session", "stats_view_failed",
                "Failed to map session telemetry.");
  }
  std::memset(session->stats, 0, sizeof(AppFlowStatsBlock));
  session->stats->magic = kProtocolMagic;
  session->stats->version = kProtocolVersion;

  session->fake_ip_mapping = CreateFileMappingW(
      INVALID_HANDLE_VALUE, &sec.sa, PAGE_READWRITE, 0,
      sizeof(AppFlowFakeIpTable), nullptr);
  if (session->fake_ip_mapping != nullptr) {
    session->fake_ip_table = static_cast<AppFlowFakeIpTable*>(MapViewOfFile(
        session->fake_ip_mapping, FILE_MAP_ALL_ACCESS, 0, 0,
        sizeof(AppFlowFakeIpTable)));
    if (session->fake_ip_table != nullptr) {
      std::memset(session->fake_ip_table, 0, sizeof(AppFlowFakeIpTable));
      session->fake_ip_table->magic = kProtocolMagic;
      session->fake_ip_table->version = kProtocolVersion;
    }
  }

  session->job_handle = CreateJobObjectW(nullptr, nullptr);
  if (session->job_handle == nullptr) {
    ShutdownSession(session, false);
    return fail("prepare_session", "job_create_failed",
                "Failed to create Windows Job Object.");
  }

  // Ensure stopping/closing the job closes ONLY this launched process tree,
  // and do NOT grant BREAKAWAY_OK so children remain tracked inside the job.
  JOBOBJECT_EXTENDED_LIMIT_INFORMATION limit_info = {};
  limit_info.BasicLimitInformation.LimitFlags =
      JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE;
  if (!SetInformationJobObject(session->job_handle,
                               JobObjectExtendedLimitInformation, &limit_info,
                               sizeof(limit_info))) {
    ShutdownSession(session, false);
    return fail("prepare_session", "job_limit_failed",
                "Failed to configure Job Object limits.");
  }

  session->iocp_handle =
      CreateIoCompletionPort(INVALID_HANDLE_VALUE, nullptr, 0, 1);
  if (session->iocp_handle == nullptr) {
    ShutdownSession(session, false);
    return fail("prepare_session", "iocp_create_failed",
                "Failed to create process monitor IOCP.");
  }

  JOBOBJECT_ASSOCIATE_COMPLETION_PORT port_assoc = {};
  port_assoc.CompletionKey = session.get();
  port_assoc.CompletionPort = session->iocp_handle;
  if (!SetInformationJobObject(session->job_handle,
                               JobObjectAssociateCompletionPortInformation,
                               &port_assoc, sizeof(port_assoc))) {
    ShutdownSession(session, false);
    return fail("prepare_session", "job_iocp_failed",
                "Failed to attach Job Object monitor.");
  }

  // Start pipe server & IOCP monitor before creating the target process.
  session->iocp_thread =
      std::thread(&AppFlowSessionManager::RunIocpLoop, this, session);
  session->pipe_thread = std::thread(&AppFlowSessionManager::RunPipeServerLoop,
                                     this, session, init_rva);

  // Give pipe server a brief moment to create its first listening instance.
  Sleep(20);

  // 4. Launch target process SUSPENDED.
  std::wstring cmd_line = L"\"" + session->exe_path + L"\"";
  if (!req.arguments.empty()) {
    cmd_line += L" " + Utf8ToWide(req.arguments);
  }
  // Chromium-family browsers (especially Microsoft Edge with Windows Startup
  // Boost `--no-startup-window` always running in the background) silently hand
  // off new launches to an already-running unhooked instance unless launched
  // with a dedicated `--user-data-dir`. When another instance of the same
  // browser is already running and the caller did not specify `--user-data-dir`,
  // isolate into a persistent AppFlow profile directory so the launched window
  // and its NetworkService stay 100% owned and proxied by this session.
  std::wstring browser_stem;
  const bool is_chromium =
      IsChromiumBrowserExecutable(session->exe_path, &browser_stem);
  if (is_chromium &&
      ToLowerWide(cmd_line).find(L"--user-data-dir") == std::wstring::npos &&
      HasRunningProcessWithExeName(session->exe_path)) {
    const std::wstring profile_dir =
        BuildIsolatedBrowserProfileDir(browser_stem);
    if (!profile_dir.empty()) {
      cmd_line += L" --user-data-dir=\"" + profile_dir +
                  L"\" --no-first-run --no-default-browser-check";
    }
  }

  std::wstring work_dir = Utf8ToWide(req.working_directory);
  if (work_dir.empty()) {
    wchar_t dir_tmp[kMaxPathChars] = {};
    wcsncpy_s(dir_tmp, kMaxPathChars, session->exe_path.c_str(), _TRUNCATE);
    PathRemoveFileSpecW(dir_tmp);
    work_dir = dir_tmp;
  }

  STARTUPINFOW si = {};
  si.cb = sizeof(si);
  PROCESS_INFORMATION pi = {};
  std::vector<wchar_t> clean_env = BuildCleanChildEnvironment();
  LPVOID env_ptr = clean_env.empty() ? nullptr : clean_env.data();
  const DWORD env_flag = clean_env.empty() ? 0 : CREATE_UNICODE_ENVIRONMENT;

  BOOL created = FALSE;
  const bool elevated = IsCurrentProcessElevated();
  if (elevated) {
    // Prefer launching the target app de-elevated (Medium Integrity) via
    // explorer's primary token so Edge/Chrome never invoke COM de-elevation
    // through explorer.exe and escape our Job Object & hook tree.
    HANDLE medium_tok = DuplicateDesktopUserPrimaryToken();
    if (medium_tok != nullptr) {
      std::vector<wchar_t> deelev_cmd(cmd_line.begin(), cmd_line.end());
      deelev_cmd.push_back(L'\0');
      created = CreateProcessWithTokenW(
          medium_tok, 0, session->exe_path.c_str(),
          deelev_cmd.data(), CREATE_SUSPENDED | env_flag, env_ptr,
          work_dir.empty() ? nullptr : work_dir.c_str(), &si, &pi);
      CloseHandle(medium_tok);
    }
    if (!created && is_chromium) {
      // Fallback if Secondary Logon service is disabled: prevent Edge/Chrome
      // from asking explorer.exe to relaunch a detached unhooked instance.
      if (ToLowerWide(cmd_line).find(L"--do-not-de-elevate") ==
          std::wstring::npos) {
        cmd_line += L" --do-not-de-elevate --edge-skip-compat-layer-relaunch";
      }
    }
  }

  if (!created) {
    std::vector<wchar_t> cmd_buf(cmd_line.begin(), cmd_line.end());
    cmd_buf.push_back(L'\0');
    created = CreateProcessW(
        session->exe_path.c_str(), cmd_buf.data(), nullptr, nullptr, FALSE,
        CREATE_SUSPENDED | CREATE_BREAKAWAY_FROM_JOB | env_flag, env_ptr,
        work_dir.empty() ? nullptr : work_dir.c_str(), &si, &pi);
    if (!created) {
      // Retry without CREATE_BREAKAWAY_FROM_JOB if parent job forbids breakaway.
      created = CreateProcessW(
          session->exe_path.c_str(), cmd_buf.data(), nullptr, nullptr, FALSE,
          CREATE_SUSPENDED | env_flag, env_ptr,
          work_dir.empty() ? nullptr : work_dir.c_str(), &si, &pi);
    }
  }
  if (!created) {
    const DWORD err = GetLastError();
    ShutdownSession(session, false);
    return fail("launch_process",
                "create_process_" + std::to_string(err),
                "Failed to create suspended target process.");
  }

  // 5. Assign suspended target to the session Job Object before resuming.
  if (!AssignProcessToJobObject(session->job_handle, pi.hProcess)) {
    const DWORD err = GetLastError();
    TerminateProcess(pi.hProcess, 1);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    ShutdownSession(session, false);
    return fail("assign_job", "job_assign_" + std::to_string(err),
                "Failed to bind target process to session tree.");
  }

  {
    std::lock_guard<std::mutex> lock(session->state_mu);
    session->root_pid = pi.dwProcessId;
    session->alive_pids.insert(pi.dwProcessId);
  }

  // 6. Inject hook DLL and verify capture initialization BEFORE resuming main.
  std::string err_stage;
  std::string err_code;
  DWORD win32_err = 0;
  if (!InjectAndInitializeProcess(session, pi.hProcess, pi.dwProcessId,
                                  init_rva, &err_stage, &err_code,
                                  &win32_err)) {
    // Fail-closed: terminate suspended target, never resume unhooked.
    TerminateProcess(pi.hProcess, 1);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    ShutdownSession(session, true);
    return fail(err_stage, err_code,
                "Failed to initialize network hook; suspended process terminated.");
  }

  {
    std::lock_guard<std::mutex> lock(session->state_mu);
    session->managed_pids.insert(pi.dwProcessId);
  }

  // Register active session before resuming so child spawns see it immediately.
  {
    std::lock_guard<std::mutex> lock(sessions_mu_);
    sessions_[req.session_id] = session;
  }

  // 7. Resume main thread now that capture, route, and child hooks are ready.
  if (ResumeThread(pi.hThread) == static_cast<DWORD>(-1)) {
    const DWORD err = GetLastError();
    TerminateProcess(pi.hProcess, 1);
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    {
      std::lock_guard<std::mutex> lock(sessions_mu_);
      sessions_.erase(req.session_id);
    }
    ShutdownSession(session, true);
    return fail("resume_process", "resume_" + std::to_string(err),
                "Failed to resume target main thread.");
  }

  CloseHandle(pi.hThread);
  CloseHandle(pi.hProcess);

  res.ok = true;
  {
    std::lock_guard<std::mutex> lock(session->state_mu);
    res.snapshot = BuildSnapshotLocked(*session);
  }
  return res;
}

void AppFlowSessionManager::RunIocpLoop(
    const std::shared_ptr<Session>& session) {
  DWORD msg_id = 0;
  ULONG_PTR key = 0;
  LPOVERLAPPED ov = nullptr;
  while (GetQueuedCompletionStatus(session->iocp_handle, &msg_id, &key, &ov,
                                   INFINITE)) {
    if (key == 0) {
      // Explicit shutdown sentinel.
      break;
    }
    const DWORD pid = static_cast<DWORD>(reinterpret_cast<uintptr_t>(ov));
    if (msg_id == JOB_OBJECT_MSG_NEW_PROCESS) {
      std::lock_guard<std::mutex> lock(session->state_mu);
      session->alive_pids.insert(pid);
    } else if (msg_id == JOB_OBJECT_MSG_EXIT_PROCESS ||
               msg_id == JOB_OBJECT_MSG_ABNORMAL_EXIT_PROCESS) {
      RemoveApcConfigFile(session->hook_dll_path, pid);
      std::lock_guard<std::mutex> lock(session->state_mu);
      session->alive_pids.erase(pid);
      session->managed_pids.erase(pid);
      // Note: if root_pid exits while children remain in alive_pids,
      // ACTIVE_PROCESS_ZERO is NOT posted and the session stays active.
    } else if (msg_id == JOB_OBJECT_MSG_ACTIVE_PROCESS_ZERO) {
      {
        std::lock_guard<std::mutex> lock(session->state_mu);
        session->alive_pids.clear();
        session->managed_pids.clear();
      }
      if (!session->closing.load(std::memory_order_acquire)) {
        session->exited_naturally.store(true, std::memory_order_release);
      }
      break;
    }
  }
}

void AppFlowSessionManager::RunPipeServerLoop(
    const std::shared_ptr<Session>& session,
    uintptr_t init_rva) {
  CurrentUserSecurity sec;
  if (!sec.Init()) {
    return;
  }

  while (!session->closing.load(std::memory_order_acquire)) {
    HANDLE pipe = CreateNamedPipeW(
        session->pipe_name.c_str(),
        PIPE_ACCESS_DUPLEX,
        PIPE_TYPE_MESSAGE | PIPE_READMODE_MESSAGE | PIPE_WAIT |
            PIPE_REJECT_REMOTE_CLIENTS,
        PIPE_UNLIMITED_INSTANCES,
        kMaxControlMessageBytes,
        kMaxControlMessageBytes,
        5000,
        &sec.sa);
    if (pipe == INVALID_HANDLE_VALUE) {
      if (session->closing.load(std::memory_order_acquire)) {
        break;
      }
      Sleep(25);
      continue;
    }

    const BOOL connected =
        ConnectNamedPipe(pipe, nullptr) ? TRUE
                                        : (GetLastError() == ERROR_PIPE_CONNECTED);
    if (!connected || session->closing.load(std::memory_order_acquire)) {
      DisconnectNamedPipe(pipe);
      CloseHandle(pipe);
      if (session->closing.load(std::memory_order_acquire)) {
        break;
      }
      continue;
    }

    // Dispatch each client on a worker thread so concurrent child creations
    // enroll simultaneously without head-of-line blocking. Finished workers
    // are joined and reaped here so a long-lived session does not accumulate
    // one dead thread per spawned child.
    std::lock_guard<std::mutex> wlock(session->workers_mu);
    for (auto it = session->pipe_workers.begin();
         it != session->pipe_workers.end();) {
      if (it->done->load(std::memory_order_acquire)) {
        if (it->thread.joinable()) {
          it->thread.join();
        }
        it = session->pipe_workers.erase(it);
      } else {
        ++it;
      }
    }
    auto done = std::make_shared<std::atomic<bool>>(false);
    session->pipe_workers.push_back(
        Session::PipeWorker{std::thread(
                                [this, session, pipe, init_rva, done]() {
                                  HandlePipeClient(session, pipe, init_rva);
                                  done->store(true, std::memory_order_release);
                                }),
                            done});
  }
}

void AppFlowSessionManager::HandlePipeClient(
    const std::shared_ptr<Session>& session,
    HANDLE pipe_handle,
    uintptr_t init_rva) {
  ControlRequest req = {};
  DWORD bytes_read = 0;
  ControlReply reply = {};
  reply.magic = kProtocolMagic;
  reply.version = kProtocolVersion;
  reply.status = static_cast<uint32_t>(ControlReplyStatus::kDenied);

  const BOOL read_ok =
      ReadFile(pipe_handle, &req, sizeof(req), &bytes_read, nullptr);
  if (read_ok && bytes_read == sizeof(req) &&
      req.magic == kProtocolMagic && req.version == kProtocolVersion) {
    ULONG client_pid = 0;
    const BOOL pid_ok = GetNamedPipeClientProcessId(pipe_handle, &client_pid);
    const size_t token_len = session->auth_token.size();
    const bool token_ok =
        token_len > 0 && token_len < kMaxTokenChars &&
        req.authToken[token_len] == '\0' &&
        ConstantTimeEquals(req.authToken, session->auth_token.c_str(),
                           token_len);

    if (!pid_ok || client_pid != req.senderPid || !token_ok) {
      reply.status = static_cast<uint32_t>(ControlReplyStatus::kDenied);
      strncpy_s(reply.reasonCode, sizeof(reply.reasonCode), "auth_failed",
                _TRUNCATE);
    } else if (session->closing.load(std::memory_order_acquire)) {
      reply.status = static_cast<uint32_t>(ControlReplyStatus::kSessionClosing);
      strncpy_s(reply.reasonCode, sizeof(reply.reasonCode), "session_closing",
                _TRUNCATE);
    } else if (req.type == static_cast<uint32_t>(ControlMsgType::kHello)) {
      RemoveApcConfigFile(session->hook_dll_path, client_pid);
      std::lock_guard<std::mutex> lock(session->state_mu);
      session->hello_pids.insert(client_pid);
      session->managed_pids.insert(client_pid);
      session->alive_pids.insert(client_pid);
      reply.status = static_cast<uint32_t>(ControlReplyStatus::kOk);
    } else if (req.type ==
                   static_cast<uint32_t>(ControlMsgType::kEnrollChild) ||
               req.type ==
                   static_cast<uint32_t>(ControlMsgType::kEnrollChildApc)) {
      const bool use_apc =
          (req.type == static_cast<uint32_t>(ControlMsgType::kEnrollChildApc));
      const DWORD child_pid = req.subjectPid;
      std::wstring child_path(req.imagePath);

      // Verify caller belongs to this session.
      bool caller_owned = false;
      {
        std::lock_guard<std::mutex> lock(session->state_mu);
        caller_owned = session->managed_pids.count(client_pid) > 0 ||
                       session->alive_pids.count(client_pid) > 0;
      }

      if (!caller_owned || child_pid == 0) {
        reply.status = static_cast<uint32_t>(ControlReplyStatus::kDenied);
        reply.win32Error = ERROR_ACCESS_DENIED;
      } else if (IsSelfOrCoreBinary(child_path)) {
        reply.status = static_cast<uint32_t>(ControlReplyStatus::kExcluded);
      } else {
        auto basename_utf8 = [](const std::wstring& full) -> std::string {
          const size_t slash = full.find_last_of(L"\\/");
          const std::wstring base =
              (slash == std::wstring::npos) ? full : full.substr(slash + 1);
          const std::string u8 = WideToUtf8(base);
          return u8.empty() ? "unknown.exe" : u8;
        };
        auto record_event_locked = [&](const std::string& level,
                                       const std::string& msg) {
          DiagnosticEvent ev;
          ev.seq = session->next_event_seq++;
          ev.level = level;
          ev.message = msg;
          session->recent_events.push_back(std::move(ev));
          if (session->recent_events.size() > 48) {
            session->recent_events.erase(session->recent_events.begin());
          }
        };
        const std::string child_base = basename_utf8(child_path);

        const DWORD minimal_child_access =
            SYNCHRONIZE | PROCESS_QUERY_LIMITED_INFORMATION |
            PROCESS_VM_OPERATION | PROCESS_VM_WRITE | PROCESS_DUP_HANDLE |
            (use_apc ? 0
                     : PROCESS_CREATE_THREAD | PROCESS_QUERY_INFORMATION |
                           PROCESS_VM_READ);
        const DWORD preferred_child_access =
            minimal_child_access | PROCESS_SET_QUOTA | PROCESS_TERMINATE;
        HANDLE child_proc =
            OpenProcess(preferred_child_access, FALSE, child_pid);
        DWORD open_process_error =
            child_proc == nullptr ? GetLastError() : ERROR_SUCCESS;
        if (child_proc == nullptr &&
            open_process_error != ERROR_INVALID_PARAMETER) {
          child_proc = OpenProcess(minimal_child_access, FALSE, child_pid);
          if (child_proc == nullptr) {
            open_process_error = GetLastError();
          } else {
            open_process_error = ERROR_SUCCESS;
          }
        }
        DWORD duplicate_process_error = ERROR_SUCCESS;
        std::string child_process_handle_source =
            child_proc == nullptr ? "unavailable" : "open_process";
        HANDLE child_thread = nullptr;
        if ((child_proc == nullptr && req.childProcessHandle != 0) ||
            req.childThreadHandle != 0) {
          HANDLE parent_proc =
              OpenProcess(PROCESS_DUP_HANDLE, FALSE, client_pid);
          if (parent_proc != nullptr) {
            if (child_proc == nullptr && req.childProcessHandle != 0) {
              if (DuplicateHandle(
                      parent_proc,
                      reinterpret_cast<HANDLE>(req.childProcessHandle),
                      GetCurrentProcess(), &child_proc, 0, FALSE,
                      DUPLICATE_SAME_ACCESS)) {
                child_process_handle_source = "parent_duplicate_same_access";
              } else {
                duplicate_process_error = GetLastError();
                if (DuplicateHandle(
                        parent_proc,
                        reinterpret_cast<HANDLE>(req.childProcessHandle),
                        GetCurrentProcess(), &child_proc,
                        minimal_child_access, FALSE, 0)) {
                  child_process_handle_source = "parent_duplicate";
                  duplicate_process_error = ERROR_SUCCESS;
                } else {
                  duplicate_process_error = GetLastError();
                }
              }
            }
            if (req.childThreadHandle != 0) {
              if (!DuplicateHandle(
                      parent_proc,
                      reinterpret_cast<HANDLE>(req.childThreadHandle),
                      GetCurrentProcess(), &child_thread,
                      THREAD_SET_CONTEXT | THREAD_SUSPEND_RESUME |
                          THREAD_QUERY_LIMITED_INFORMATION,
                      FALSE, 0)) {
                DuplicateHandle(
                    parent_proc,
                    reinterpret_cast<HANDLE>(req.childThreadHandle),
                    GetCurrentProcess(), &child_thread, 0, FALSE,
                    DUPLICATE_SAME_ACCESS);
              }
              if (child_thread != nullptr) {
                const DWORD thread_owner = GetProcessIdOfThread(child_thread);
                if (thread_owner != 0 && thread_owner != child_pid) {
                  CloseHandle(child_thread);
                  child_thread = nullptr;
                }
              }
            }
            CloseHandle(parent_proc);
          } else if (child_proc == nullptr) {
            duplicate_process_error = GetLastError();
          }
        }
        if (child_proc == nullptr &&
            open_process_error == ERROR_INVALID_PARAMETER) {
          if (child_thread != nullptr) CloseHandle(child_thread);
          RemoveApcConfigFile(session->hook_dll_path, child_pid);
          {
            std::lock_guard<std::mutex> lock(session->state_mu);
            session->alive_pids.erase(child_pid);
            session->managed_pids.erase(child_pid);
            record_event_locked(
                "info",
                "child_exited_before_resume pid=" + std::to_string(child_pid) +
                    " image=" + child_base);
          }
          reply.status =
              static_cast<uint32_t>(ControlReplyStatus::kChildExited);
        } else if (child_proc == nullptr) {
          const DWORD err = duplicate_process_error != ERROR_SUCCESS
                                ? duplicate_process_error
                                : open_process_error;
          if (child_thread != nullptr) CloseHandle(child_thread);
          if (session->stats != nullptr) {
            InterlockedIncrement64(&session->stats->failedChildCount);
          }
          {
            std::lock_guard<std::mutex> lock(session->state_mu);
            session->coverage_note = child_base + ":child_access_denied";
            record_event_locked(
                "warning",
                "child_unmanaged pid=" + std::to_string(child_pid) +
                    " image=" + child_base + " reason=child_access_denied win32=" +
                    std::to_string(err) + " handle_source=" +
                    child_process_handle_source + " open_error=" +
                    std::to_string(open_process_error) +
                    " duplicate_error=" +
                    std::to_string(duplicate_process_error));
          }
          reply.status =
              static_cast<uint32_t>(ControlReplyStatus::kAccessDenied);
          reply.win32Error = err;
          strncpy_s(reply.reasonCode, sizeof(reply.reasonCode),
                    "child_access_denied", _TRUNCATE);
        } else if (GetProcessId(child_proc) != child_pid) {
          if (child_thread != nullptr) CloseHandle(child_thread);
          CloseHandle(child_proc);
          if (session->stats != nullptr) {
            InterlockedIncrement64(&session->stats->failedChildCount);
          }
          {
            std::lock_guard<std::mutex> lock(session->state_mu);
            session->coverage_note = child_base + ":child_pid_mismatch";
            record_event_locked(
                "warning",
                "child_unmanaged pid=" + std::to_string(child_pid) +
                    " image=" + child_base + " reason=child_pid_mismatch");
          }
          reply.status =
              static_cast<uint32_t>(ControlReplyStatus::kAccessDenied);
          reply.win32Error = ERROR_INVALID_PARAMETER;
          strncpy_s(reply.reasonCode, sizeof(reply.reasonCode),
                    "child_pid_mismatch", _TRUNCATE);
        } else if (IsProcessAlreadyExited(child_proc, 0)) {
          if (child_thread != nullptr) CloseHandle(child_thread);
          CloseHandle(child_proc);
          RemoveApcConfigFile(session->hook_dll_path, child_pid);
          {
            std::lock_guard<std::mutex> lock(session->state_mu);
            session->alive_pids.erase(child_pid);
            session->managed_pids.erase(child_pid);
            record_event_locked(
                "info",
                "child_exited_before_resume pid=" + std::to_string(child_pid) +
                    " image=" + child_base);
          }
          reply.status =
              static_cast<uint32_t>(ControlReplyStatus::kChildExited);
        } else if (!IsProcessX64(child_proc)) {
          if (child_thread != nullptr) CloseHandle(child_thread);
          CloseHandle(child_proc);
          if (session->stats != nullptr) {
            InterlockedIncrement64(&session->stats->failedChildCount);
          }
          {
            std::lock_guard<std::mutex> lock(session->state_mu);
            session->coverage_note = child_base + ":child_unsupported_arch";
            record_event_locked(
                "warning",
                "child_unmanaged pid=" + std::to_string(child_pid) +
                    " image=" + child_base +
                    " reason=child_unsupported_arch (non-x64)");
          }
          reply.status =
              static_cast<uint32_t>(ControlReplyStatus::kUnsupportedArch);
          reply.win32Error = ERROR_NOT_SUPPORTED;
          strncpy_s(reply.reasonCode, sizeof(reply.reasonCode),
                    "child_unsupported_arch", _TRUNCATE);
        } else {
          BOOL already_in_session_job = FALSE;
          DWORD job_error = ERROR_SUCCESS;
          bool in_session_job =
              IsProcessInJob(child_proc, session->job_handle,
                             &already_in_session_job) &&
              already_in_session_job;
          if (!in_session_job) {
            if (AssignProcessToJobObject(session->job_handle, child_proc)) {
              in_session_job = true;
            } else {
              job_error = GetLastError();
              HANDLE job_process = OpenProcess(
                  PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_SET_QUOTA |
                      PROCESS_TERMINATE,
                  FALSE, child_pid);
              if (job_process == nullptr && req.childProcessHandle != 0) {
                HANDLE parent_proc =
                    OpenProcess(PROCESS_DUP_HANDLE, FALSE, client_pid);
                if (parent_proc != nullptr) {
                  DuplicateHandle(
                      parent_proc,
                      reinterpret_cast<HANDLE>(req.childProcessHandle),
                      GetCurrentProcess(), &job_process, 0, FALSE,
                      DUPLICATE_SAME_ACCESS);
                  CloseHandle(parent_proc);
                }
              }
              if (job_process != nullptr) {
                BOOL confirmed_in_session_job = FALSE;
                if (GetProcessId(job_process) == child_pid &&
                    ((IsProcessInJob(job_process, session->job_handle,
                                    &confirmed_in_session_job) &&
                     confirmed_in_session_job) ||
                    AssignProcessToJobObject(session->job_handle,
                                              job_process))) {
                  in_session_job = true;
                  job_error = ERROR_SUCCESS;
                } else {
                  job_error = GetLastError();
                  if (GetProcessId(job_process) != child_pid) {
                    job_error = ERROR_INVALID_PARAMETER;
                  }
                }
                CloseHandle(job_process);
              } else {
                const DWORD open_job_error = GetLastError();
                if (job_error == ERROR_SUCCESS) {
                  job_error = open_job_error;
                }
              }
            }
          }

          std::string stage;
          std::string code;
          DWORD werr = job_error;
          std::string enroll_mode = use_apc ? "apc" : "remote";
          bool enrolled = false;
          if (!in_session_job) {
            stage = "track_child";
            code = "child_job_assign_failed";
          } else {
            enrolled = use_apc
                           ? QueueApcInitializeProcess(
                                 session, child_proc, child_thread, child_pid,
                                 &stage, &code, &werr)
                           : InjectAndInitializeProcess(
                                 session, child_proc, child_pid, init_rva,
                                 &stage, &code, &werr);
          }
          // If CreateRemoteThread injection failed on a suspended child
          // (e.g. sandboxed or Go/Electron helper process), automatically fall
          // back to QueueUserAPC(LoadLibraryW) before failing closed.
          if (in_session_job && !enrolled && !use_apc &&
              child_thread != nullptr) {
            std::string fb_stage;
            std::string fb_code;
            DWORD fb_werr = 0;
            if (QueueApcInitializeProcess(session, child_proc, child_thread,
                                          child_pid, &fb_stage, &fb_code,
                                          &fb_werr)) {
              enrolled = true;
              enroll_mode = "apc_fallback";
            }
          }
          if (enrolled) {
            if (session->stats != nullptr) {
              InterlockedIncrement64(&session->stats->managedChildCount);
            }
            {
              std::lock_guard<std::mutex> lock(session->state_mu);
              session->managed_pids.insert(child_pid);
              session->alive_pids.insert(child_pid);
              record_event_locked(
                  "info",
                  "child_enrolled pid=" + std::to_string(child_pid) +
                      " image=" + child_base + " mode=" + enroll_mode +
                      " handle_source=" + child_process_handle_source);
            }
            reply.status = static_cast<uint32_t>(ControlReplyStatus::kOk);
          } else if (IsProcessAlreadyExited(child_proc, 15)) {
            RemoveApcConfigFile(session->hook_dll_path, child_pid);
            {
              std::lock_guard<std::mutex> lock(session->state_mu);
              session->alive_pids.erase(child_pid);
              session->managed_pids.erase(child_pid);
              record_event_locked(
                  "info",
                  "child_exited_before_resume pid=" +
                      std::to_string(child_pid) + " image=" + child_base);
            }
            reply.status =
                static_cast<uint32_t>(ControlReplyStatus::kChildExited);
          } else {
            if (session->stats != nullptr) {
              InterlockedIncrement64(&session->stats->failedChildCount);
            }
            const std::string detail_code =
                code.empty() ? "child_hook_failed" : code;
            {
              std::lock_guard<std::mutex> lock(session->state_mu);
              session->coverage_note = child_base + ":" + detail_code;
              record_event_locked(
                  "warning",
                  "child_unmanaged pid=" + std::to_string(child_pid) +
                      " image=" + child_base + " stage=" + stage +
                      " reason=" + detail_code + " win32=" +
                      std::to_string(werr) + " handle_source=" +
                      child_process_handle_source + " open_error=" +
                      std::to_string(open_process_error) +
                      " duplicate_error=" +
                      std::to_string(duplicate_process_error));
            }
            reply.status =
                static_cast<uint32_t>(ControlReplyStatus::kHookFailed);
            reply.win32Error = werr ? werr : ERROR_ACCESS_DENIED;
            strncpy_s(reply.reasonCode, sizeof(reply.reasonCode),
                      detail_code.c_str(), _TRUNCATE);
          }
          if (child_thread != nullptr) CloseHandle(child_thread);
          CloseHandle(child_proc);
        }
      }
    }
  }

  DWORD written = 0;
  WriteFile(pipe_handle, &reply, sizeof(reply), &written, nullptr);
  FlushFileBuffers(pipe_handle);
  DisconnectNamedPipe(pipe_handle);
  CloseHandle(pipe_handle);
}

void AppFlowSessionManager::ShutdownSession(
    const std::shared_ptr<Session>& session,
    bool terminate_tree) {
  if (session == nullptr) {
    return;
  }
  session->closing.store(true, std::memory_order_release);

  // Wake up blocking ConnectNamedPipe by briefly connecting a dummy client.
  if (!session->pipe_name.empty()) {
    HANDLE wake = CreateFileW(session->pipe_name.c_str(),
                              GENERIC_READ | GENERIC_WRITE, 0, nullptr,
                              OPEN_EXISTING, 0, nullptr);
    if (wake != INVALID_HANDLE_VALUE) {
      CloseHandle(wake);
    }
  }

  // Terminate ONLY the processes owned by this session's Job Object.
  if (terminate_tree && session->job_handle != nullptr) {
    TerminateJobObject(session->job_handle, 0);
  }
  {
    std::lock_guard<std::mutex> lock(session->state_mu);
    for (DWORD pid : session->alive_pids) {
      RemoveApcConfigFile(session->hook_dll_path, pid);
    }
    for (DWORD pid : session->managed_pids) {
      RemoveApcConfigFile(session->hook_dll_path, pid);
    }
  }

  if (session->iocp_handle != nullptr) {
    PostQueuedCompletionStatus(session->iocp_handle, 0, 0, nullptr);
  }

  if (session->pipe_thread.joinable()) {
    session->pipe_thread.join();
  }
  {
    std::lock_guard<std::mutex> wlock(session->workers_mu);
    for (auto& w : session->pipe_workers) {
      if (w.thread.joinable()) {
        // A worker may be blocked in a synchronous ReadFile on a pipe whose
        // client connected but never sent a request; abort that I/O so stop
        // cannot hang forever.
        CancelSynchronousIo(w.thread.native_handle());
        w.thread.join();
      }
    }
    session->pipe_workers.clear();
  }
  if (session->iocp_thread.joinable()) {
    session->iocp_thread.join();
  }

  if (session->job_handle != nullptr) {
    CloseHandle(session->job_handle);
    session->job_handle = nullptr;
  }
  if (session->iocp_handle != nullptr) {
    CloseHandle(session->iocp_handle);
    session->iocp_handle = nullptr;
  }
  if (session->stats != nullptr) {
    UnmapViewOfFile(session->stats);
    session->stats = nullptr;
  }
  if (session->stats_mapping != nullptr) {
    CloseHandle(session->stats_mapping);
    session->stats_mapping = nullptr;
  }
  if (session->fake_ip_table != nullptr) {
    UnmapViewOfFile(session->fake_ip_table);
    session->fake_ip_table = nullptr;
  }
  if (session->fake_ip_mapping != nullptr) {
    CloseHandle(session->fake_ip_mapping);
    session->fake_ip_mapping = nullptr;
  }
}

bool AppFlowSessionManager::StopSession(const std::string& session_id) {
  std::shared_ptr<Session> session;
  {
    std::lock_guard<std::mutex> lock(sessions_mu_);
    auto it = sessions_.find(session_id);
    if (it == sessions_.end()) {
      return false;
    }
    session = it->second;
    sessions_.erase(it);
  }
  ShutdownSession(session, true);
  return true;
}

void AppFlowSessionManager::StopAllSessions() {
  std::vector<std::shared_ptr<Session>> to_stop;
  {
    std::lock_guard<std::mutex> lock(sessions_mu_);
    for (auto& kv : sessions_) {
      to_stop.push_back(kv.second);
    }
    sessions_.clear();
  }
  for (auto& session : to_stop) {
    ShutdownSession(session, true);
  }
}

SessionSnapshot AppFlowSessionManager::BuildSnapshotLocked(
    const Session& s) const {
  SessionSnapshot snap;
  snap.session_id = s.session_id;
  snap.root_pid = s.root_pid;
  snap.root_alive = s.alive_pids.count(s.root_pid) > 0;
  snap.managed_process_count = static_cast<uint32_t>(s.managed_pids.size());
  snap.coverage_note = s.coverage_note;
  snap.error_stage = s.error_stage;
  snap.error_code = s.error_code;
  snap.error_message = s.error_message;
  snap.exited_naturally = s.exited_naturally.load(std::memory_order_acquire);
  snap.recent_events = s.recent_events;

  if (s.stats != nullptr) {
    snap.proxied_tcp_count = s.stats->proxiedTcpCount;
    snap.blocked_tcp_count = s.stats->blockedTcpCount;
    snap.uncovered_udp_count = s.stats->uncoveredUdpCount;
    snap.managed_child_count = s.stats->managedChildCount;
    snap.failed_child_count = s.stats->failedChildCount;
  }

  if (snap.exited_naturally || s.alive_pids.empty()) {
    snap.status = "stopped";
  } else if (snap.failed_child_count > 0 || snap.uncovered_udp_count > 0 ||
             !snap.coverage_note.empty()) {
    snap.status = "partial";
  } else {
    snap.status = "active";
  }
  return snap;
}

bool AppFlowSessionManager::GetSessionSnapshot(const std::string& session_id,
                                               SessionSnapshot* out) const {
  std::shared_ptr<Session> session;
  {
    std::lock_guard<std::mutex> lock(sessions_mu_);
    auto it = sessions_.find(session_id);
    if (it == sessions_.end()) {
      return false;
    }
    session = it->second;
  }
  std::lock_guard<std::mutex> lock(session->state_mu);
  *out = BuildSnapshotLocked(*session);
  return true;
}

std::vector<SessionSnapshot> AppFlowSessionManager::GetAllSnapshots() const {
  std::vector<std::shared_ptr<Session>> snapshot_sessions;
  {
    std::lock_guard<std::mutex> lock(sessions_mu_);
    snapshot_sessions.reserve(sessions_.size());
    for (const auto& kv : sessions_) {
      snapshot_sessions.push_back(kv.second);
    }
  }
  std::vector<SessionSnapshot> result;
  result.reserve(snapshot_sessions.size());
  for (const auto& s : snapshot_sessions) {
    std::lock_guard<std::mutex> lock(s->state_mu);
    result.push_back(BuildSnapshotLocked(*s));
  }
  return result;
}

}  // namespace appflow
