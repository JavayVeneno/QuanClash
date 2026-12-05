#pragma once

#include <windows.h>
#include <cstddef>
#include <cstdint>

namespace appflow {

// Self-contained Windows x64 near-trampoline inline detour.
// Allocates a trampoline within +-2 GiB of the target function so a 5-byte
// relative JMP patch suffices, decodes whole instruction boundaries, and
// relocates RIP-relative / rel32 branch operands cleanly. Fails closed without
// mutating target memory if the prologue cannot be decoded or relocated.
class X64Detour {
 public:
  X64Detour() = default;
  ~X64Detour();

  X64Detour(const X64Detour&) = delete;
  X64Detour& operator=(const X64Detour&) = delete;

  bool Install(void* target, void* detour, void** original_out);
  void Uninstall();
  bool is_installed() const { return installed_; }

 private:
  static constexpr size_t kPatchSize = 5;
  static constexpr size_t kMaxCopiedBytes = 32;

  void* target_ = nullptr;
  void* trampoline_ = nullptr;
  uint8_t original_bytes_[kMaxCopiedBytes] = {};
  size_t copied_len_ = 0;
  bool installed_ = false;
};

}  // namespace appflow
