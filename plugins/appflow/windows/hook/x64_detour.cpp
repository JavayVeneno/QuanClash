#include "hook/x64_detour.h"

#include <algorithm>
#include <cstring>
#include <limits>

namespace appflow {
namespace {

struct DecodedInsn {
  size_t length = 0;
  bool has_rip_disp32 = false;
  size_t rip_disp_offset = 0;
  bool is_rel32_branch = false;
  size_t rel32_offset = 0;
  bool is_rel8_branch = false;
  bool unsupported = false;
};

// Minimal, strict x64 instruction length & relocation decoder sufficient for
// Windows x64 system DLL prologues (ws2_32.dll, KernelBase.dll, kernel32.dll).
// Any unrecognized opcode sets unsupported = true so Install() fails closed.
DecodedInsn DecodeX64Insn(const uint8_t* code, size_t max_len) {
  DecodedInsn out;
  if (max_len == 0) {
    out.unsupported = true;
    return out;
  }

  size_t pos = 0;
  bool op_size_override = false;
  bool addr_size_override = false;
  uint8_t rex = 0;

  // Legacy prefixes.
  while (pos < max_len) {
    const uint8_t b = code[pos];
    if (b == 0xF0 || b == 0xF2 || b == 0xF3 || b == 0x2E || b == 0x36 ||
        b == 0x3E || b == 0x26 || b == 0x64 || b == 0x65) {
      ++pos;
    } else if (b == 0x66) {
      op_size_override = true;
      ++pos;
    } else if (b == 0x67) {
      addr_size_override = true;
      ++pos;
    } else {
      break;
    }
  }

  // Optional REX prefix (0x40..0x4F).
  if (pos < max_len && (code[pos] & 0xF0) == 0x40) {
    rex = code[pos++];
  }
  const bool rex_w = (rex & 0x08) != 0;

  if (pos >= max_len) {
    out.unsupported = true;
    return out;
  }

  const uint8_t op = code[pos++];

  auto parse_modrm = [&]() -> bool {
    if (pos >= max_len) {
      return false;
    }
    const uint8_t modrm = code[pos++];
    const uint8_t mod = (modrm >> 6) & 0x03;
    const uint8_t rm = modrm & 0x07;
    if (addr_size_override) {
      return false;
    }
    if (mod == 3) {
      return true;
    }
    if (rm == 4) {
      if (pos >= max_len) {
        return false;
      }
      const uint8_t sib = code[pos++];
      const uint8_t base = sib & 0x07;
      if (mod == 0 && base == 5) {
        if (pos + 4 > max_len) return false;
        pos += 4;
      }
    }
    if (mod == 0 && rm == 5) {
      if (pos + 4 > max_len) return false;
      out.has_rip_disp32 = true;
      out.rip_disp_offset = pos;
      pos += 4;
    } else if (mod == 1) {
      if (pos + 1 > max_len) return false;
      pos += 1;
    } else if (mod == 2) {
      if (pos + 4 > max_len) return false;
      pos += 4;
    }
    return true;
  };

  auto imm_size_32 = [&]() -> size_t {
    if (op_size_override && !rex_w) return 2;
    return 4;
  };

  if (op == 0x0F) {
    if (pos >= max_len) {
      out.unsupported = true;
      return out;
    }
    const uint8_t op2 = code[pos++];
    // 0F 1F /0: multi-byte NOP (very common in MSVC hotpatch/alignment)
    // 0F 18..1E: prefetch/hint NOP/endbr64
    if ((op2 >= 0x18 && op2 <= 0x1F) || (op2 >= 0x40 && op2 <= 0x4F) ||
        op2 == 0xAF || op2 == 0xB6 || op2 == 0xB7 || op2 == 0xBE ||
        op2 == 0xBF || op2 == 0x10 || op2 == 0x11 || op2 == 0x28 ||
        op2 == 0x29) {
      if (!parse_modrm()) {
        out.unsupported = true;
        return out;
      }
    } else if (op2 >= 0x80 && op2 <= 0x8F) {
      // Jcc rel32
      if (pos + 4 > max_len) {
        out.unsupported = true;
        return out;
      }
      out.is_rel32_branch = true;
      out.rel32_offset = pos;
      pos += 4;
    } else {
      out.unsupported = true;
      return out;
    }
    out.length = pos;
    return out;
  }

  // Single-byte opcode decoding for standard x64 prologue instructions.
  if (op == 0x90 || op == 0xC3 || op == 0xC9 || op == 0xCC || op == 0x99 ||
      (op >= 0x50 && op <= 0x5F)) {
    // NOP, RET, LEAVE, INT3, CDQ/CQO, PUSH/POP reg
    out.length = pos;
    return out;
  }

  if (op == 0xE8 || op == 0xE9) {
    // CALL rel32 / JMP rel32
    if (pos + 4 > max_len) {
      out.unsupported = true;
      return out;
    }
    out.is_rel32_branch = true;
    out.rel32_offset = pos;
    pos += 4;
    out.length = pos;
    return out;
  }

  if (op == 0xEB || (op >= 0x70 && op <= 0x7F)) {
    // Short relative branch (rel8) cannot safely relocate to a far trampoline
    // unless rewritten; fail closed if encountered inside the first 5 bytes.
    out.is_rel8_branch = true;
    out.unsupported = true;
    return out;
  }

  if (op == 0x6A) {
    // PUSH imm8
    if (pos + 1 > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + 1;
    return out;
  }

  if (op == 0x68) {
    // PUSH imm32/imm16
    const size_t imm = imm_size_32();
    if (pos + imm > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + imm;
    return out;
  }

  if (op >= 0xB0 && op <= 0xB7) {
    // MOV r8, imm8
    if (pos + 1 > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + 1;
    return out;
  }

  if (op >= 0xB8 && op <= 0xBF) {
    // MOV r16/32/64, imm16/32/64
    const size_t imm = rex_w ? 8 : (op_size_override ? 2 : 4);
    if (pos + imm > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + imm;
    return out;
  }

  if (op == 0xA8 || (op & 0xC7) == 0x04) {
    // ALU AL, imm8 / TEST AL, imm8
    if (pos + 1 > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + 1;
    return out;
  }

  if (op == 0xA9 || (op & 0xC7) == 0x05) {
    // ALU rAX, imm32 / TEST rAX, imm32
    const size_t imm = imm_size_32();
    if (pos + imm > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + imm;
    return out;
  }

  // Standard ModR/M without immediate:
  // ALU r/m, r (00..3B except x4/x5/x6/x7/xC..xF), MOV (88..8B), LEA (8D),
  // TEST (84..85), XCHG (86..87), MOVSXD (63), POP r/m (8F), INC/DEC/CALL/JMP/PUSH (FF)
  const bool is_alu_modrm =
      (op <= 0x3B) && ((op & 0x07) <= 3);
  if (is_alu_modrm || (op >= 0x84 && op <= 0x8B) || op == 0x8D || op == 0x63 ||
      op == 0x8F || op == 0xFF) {
    if (!parse_modrm()) {
      out.unsupported = true;
      return out;
    }
    out.length = pos;
    return out;
  }

  // ModR/M + imm8: 80, 82, 83, C0, C1, C6, 6B
  if (op == 0x80 || op == 0x82 || op == 0x83 || op == 0xC0 || op == 0xC1 ||
      op == 0xC6 || op == 0x6B) {
    if (!parse_modrm() || pos + 1 > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + 1;
    return out;
  }

  // ModR/M + imm32/16: 81, C7, 69
  if (op == 0x81 || op == 0xC7 || op == 0x69) {
    if (!parse_modrm()) {
      out.unsupported = true;
      return out;
    }
    const size_t imm = imm_size_32();
    if (pos + imm > max_len) {
      out.unsupported = true;
      return out;
    }
    out.length = pos + imm;
    return out;
  }

  // Group 3: F6 / F7 (TEST has immediate, others do not).
  if (op == 0xF6 || op == 0xF7) {
    if (pos >= max_len) {
      out.unsupported = true;
      return out;
    }
    const uint8_t reg = (code[pos] >> 3) & 0x07;
    if (!parse_modrm()) {
      out.unsupported = true;
      return out;
    }
    if (reg == 0 || reg == 1) {
      const size_t imm = (op == 0xF6) ? 1 : imm_size_32();
      if (pos + imm > max_len) {
        out.unsupported = true;
        return out;
      }
      pos += imm;
    }
    out.length = pos;
    return out;
  }

  // Shift by 1 or CL: D0..D3
  if (op >= 0xD0 && op <= 0xD3) {
    if (!parse_modrm()) {
      out.unsupported = true;
      return out;
    }
    out.length = pos;
    return out;
  }

  out.unsupported = true;
  return out;
}

void* AllocNearExecutablePage(void* target) {
  SYSTEM_INFO si = {};
  GetSystemInfo(&si);
  const uintptr_t gran = si.dwAllocationGranularity;
  const uintptr_t base = reinterpret_cast<uintptr_t>(target);
  const uintptr_t min_addr =
      std::max<uintptr_t>(reinterpret_cast<uintptr_t>(si.lpMinimumApplicationAddress),
                          base > 0x70000000ull ? base - 0x70000000ull : gran);
  const uintptr_t max_addr =
      std::min<uintptr_t>(reinterpret_cast<uintptr_t>(si.lpMaximumApplicationAddress),
                          base < (std::numeric_limits<uintptr_t>::max() - 0x70000000ull)
                              ? base + 0x70000000ull
                              : std::numeric_limits<uintptr_t>::max() - gran);

  // Scan outward from target so the 5-byte rel32 jump stays well within +-2 GiB.
  for (uintptr_t delta = gran; delta < 0x70000000ull; delta += gran) {
    const uintptr_t candidates[2] = {
        (base >= delta) ? ((base - delta) & ~(gran - 1)) : 0,
        (base + delta + gran - 1) & ~(gran - 1),
    };
    for (uintptr_t cand : candidates) {
      if (cand < min_addr || cand >= max_addr) {
        continue;
      }
      MEMORY_BASIC_INFORMATION mbi = {};
      if (VirtualQuery(reinterpret_cast<void*>(cand), &mbi, sizeof(mbi)) == 0) {
        continue;
      }
      if (mbi.State == MEM_FREE) {
        void* mem = VirtualAlloc(
            reinterpret_cast<void*>(cand),
            si.dwPageSize,
            MEM_COMMIT | MEM_RESERVE,
            PAGE_EXECUTE_READWRITE);
        if (mem != nullptr) {
          const int64_t diff =
              reinterpret_cast<intptr_t>(mem) - reinterpret_cast<intptr_t>(target);
          if (diff > -0x7FFF0000ll && diff < 0x7FFF0000ll) {
            return mem;
          }
          VirtualFree(mem, 0, MEM_RELEASE);
        }
      }
    }
  }
  return nullptr;
}

void WriteAbsJump64(uint8_t* dst, void* target) {
  // FF 25 00 00 00 00 <8-byte absolute target>
  dst[0] = 0xFF;
  dst[1] = 0x25;
  dst[2] = 0x00;
  dst[3] = 0x00;
  dst[4] = 0x00;
  dst[5] = 0x00;
  const uint64_t addr = reinterpret_cast<uint64_t>(target);
  std::memcpy(dst + 6, &addr, sizeof(addr));
}

}  // namespace

X64Detour::~X64Detour() {
  Uninstall();
}

bool X64Detour::Install(void* target, void* detour, void** original_out) {
  if (installed_ || target == nullptr || detour == nullptr ||
      original_out == nullptr) {
    return false;
  }

  const auto* src = reinterpret_cast<const uint8_t*>(target);

  // Decode whole instructions covering at least kPatchSize (5) bytes.
  DecodedInsn insns[16];
  size_t insn_count = 0;
  size_t total = 0;
  while (total < kPatchSize) {
    if (insn_count >= 16 || total >= kMaxCopiedBytes) {
      return false;
    }
    DecodedInsn d = DecodeX64Insn(src + total, kMaxCopiedBytes - total);
    if (d.unsupported || d.length == 0 || total + d.length > kMaxCopiedBytes) {
      return false;
    }
    insns[insn_count++] = d;
    total += d.length;
  }

  void* tramp = AllocNearExecutablePage(target);
  if (tramp == nullptr) {
    return false;
  }

  // Layout inside executable trampoline page:
  //   [0..13]  : relay stub -> absolute 64-bit jump to `detour`
  //   [16..]   : relocated original prologue bytes + absolute jump back to target + total
  auto* relay = reinterpret_cast<uint8_t*>(tramp);
  WriteAbsJump64(relay, detour);

  auto* orig_tramp = relay + 16;
  std::memcpy(original_bytes_, src, total);
  std::memcpy(orig_tramp, src, total);

  // Relocate any RIP-relative or rel32 branch displacements.
  size_t offset = 0;
  for (size_t i = 0; i < insn_count; ++i) {
    const DecodedInsn& d = insns[i];
    if (d.has_rip_disp32 || d.is_rel32_branch) {
      const size_t disp_off =
          d.has_rip_disp32 ? d.rip_disp_offset : d.rel32_offset;
      int32_t old_disp = 0;
      std::memcpy(&old_disp, src + offset + disp_off, sizeof(old_disp));
      const intptr_t old_next_ip =
          reinterpret_cast<intptr_t>(src + offset + d.length);
      const intptr_t abs_dest = old_next_ip + static_cast<intptr_t>(old_disp);
      const intptr_t new_next_ip =
          reinterpret_cast<intptr_t>(orig_tramp + offset + d.length);
      const int64_t new_disp64 = abs_dest - new_next_ip;
      if (new_disp64 < std::numeric_limits<int32_t>::min() ||
          new_disp64 > std::numeric_limits<int32_t>::max()) {
        VirtualFree(tramp, 0, MEM_RELEASE);
        return false;
      }
      const int32_t new_disp = static_cast<int32_t>(new_disp64);
      std::memcpy(orig_tramp + offset + disp_off, &new_disp, sizeof(new_disp));
    }
    offset += d.length;
  }

  WriteAbsJump64(orig_tramp + total,
                 reinterpret_cast<uint8_t*>(target) + total);

  // Compute 5-byte relative jump from target -> relay.
  const int64_t rel_to_relay =
      reinterpret_cast<intptr_t>(relay) -
      (reinterpret_cast<intptr_t>(target) + static_cast<intptr_t>(kPatchSize));
  if (rel_to_relay < std::numeric_limits<int32_t>::min() ||
      rel_to_relay > std::numeric_limits<int32_t>::max()) {
    VirtualFree(tramp, 0, MEM_RELEASE);
    return false;
  }

  DWORD old_protect = 0;
  if (!VirtualProtect(target, total, PAGE_EXECUTE_READWRITE, &old_protect)) {
    VirtualFree(tramp, 0, MEM_RELEASE);
    return false;
  }

  uint8_t patch[kMaxCopiedBytes];
  std::memset(patch, 0x90, total);
  patch[0] = 0xE9;
  const int32_t rel32 = static_cast<int32_t>(rel_to_relay);
  std::memcpy(patch + 1, &rel32, sizeof(rel32));
  std::memcpy(target, patch, total);

  DWORD unused = 0;
  VirtualProtect(target, total, old_protect, &unused);
  FlushInstructionCache(GetCurrentProcess(), target, total);
  FlushInstructionCache(GetCurrentProcess(), tramp, 64);

  target_ = target;
  trampoline_ = tramp;
  copied_len_ = total;
  installed_ = true;
  *original_out = orig_tramp;
  return true;
}

void X64Detour::Uninstall() {
  if (!installed_ || target_ == nullptr) {
    return;
  }
  DWORD old_protect = 0;
  if (VirtualProtect(target_, copied_len_, PAGE_EXECUTE_READWRITE, &old_protect)) {
    std::memcpy(target_, original_bytes_, copied_len_);
    DWORD unused = 0;
    VirtualProtect(target_, copied_len_, old_protect, &unused);
    FlushInstructionCache(GetCurrentProcess(), target_, copied_len_);
  }
  if (trampoline_ != nullptr) {
    VirtualFree(trampoline_, 0, MEM_RELEASE);
    trampoline_ = nullptr;
  }
  target_ = nullptr;
  copied_len_ = 0;
  installed_ = false;
}

}  // namespace appflow
