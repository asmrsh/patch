.ifndef PATCH_PATCH_INC
.equ PATCH_PATCH_INC, 1

.include "gas-macros/nop.inc"

# patch — Zero-overhead runtime hot-switch library (System V AMD64 ABI)
# PatchSlot struct size: 32 bytes (align 8)
.equ PATCH_SLOT_SIZE, 32

# Embed a 5-byte canonical NOP hot-path slot (`nopl 0(%rax,%rax,1)`)
# Patched at runtime to `jmp rel32` (0xe9 <rel32>) and restored cleanly.
.macro PATCH_SLOT label
\label:
    gas_nop5
.endm

# External symbols (linked via build/libpatch.a or .asmr/lib/libpatch.a):
#   patch_init(rdi=slot, rsi=site_addr, rdx=target_addr) -> rax = 0 ok, -1 range error
#   patch_enable(rdi=slot)                               -> rax = 0 ok, <0 mprotect error
#   patch_disable(rdi=slot)                              -> rax = 0 ok, <0 mprotect error
#   patch_is_enabled(rdi=slot)                           -> rax = 0 or 1

.endif
