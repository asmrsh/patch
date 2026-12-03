# src/patch.s — Pure x86_64 Linux GAS zero-overhead runtime hot-switch library
# Safely patches 5-byte hot-path NOP slots into `jmp rel32` and restores them,
# handling cross-page boundaries, mprotect W^X restoration, and CPU serialization.
#
# PatchSlot layout (32 bytes):
#   +0  : site_addr   (uint64)
#   +8  : orig_bytes  (5 bytes stored in low 5 bytes)
#   +16 : patch_bytes (0xe9 + rel32 in low 5 bytes)
#   +24 : enabled     (0 or 1)

.include "gas-macros/elf.inc"

.equ PATCH_SYS_MPROTECT, 10
.equ PATCH_PROT_RX,      5        # PROT_READ | PROT_EXEC
.equ PATCH_PROT_RWX,     7        # PROT_READ | PROT_WRITE | PROT_EXEC

.section .text

# ============================================================================
# Internal helper: patch_apply_5(rdi=site_addr, rsi=src_5bytes_ptr) -> rax = 0 or <0
# ============================================================================
patch_apply_5:
    pushq %rbx
    pushq %r12
    pushq %r13
    pushq %r14
    pushq %r15

    movq  %rdi, %r12            # site_addr
    movq  %rsi, %r13            # src_5bytes_ptr

    # Compute page base and length (8192 if 5-byte slot crosses a 4096-byte page boundary)
    movq  %r12, %r14
    andq  $-4096, %r14          # page_base
    movq  %r12, %rax
    andq  $4095, %rax
    movq  $4096, %r15
    cmpq  $4091, %rax
    jbe   .Lpa_mprot_w
    movq  $8192, %r15

.Lpa_mprot_w:
    # mprotect(page_base, len, PROT_READ|PROT_WRITE|PROT_EXEC)
    movq  $PATCH_SYS_MPROTECT, %rax
    movq  %r14, %rdi
    movq  %r15, %rsi
    movq  $PATCH_PROT_RWX, %rdx
    syscall
    testq %rax, %rax
    js    .Lpa_ret

    # Copy 5 bytes from [r13] -> [r12]
    movl  0(%r13), %eax
    movl  %eax, 0(%r12)
    movzbl 4(%r13), %eax
    movb  %al, 4(%r12)

    # Serialize memory & instruction fetch pipeline (mfence + cpuid)
    mfence
    xorl  %eax, %eax
    cpuid

    # Restore strict W^X: mprotect(page_base, len, PROT_READ|PROT_EXEC)
    movq  $PATCH_SYS_MPROTECT, %rax
    movq  %r14, %rdi
    movq  %r15, %rsi
    movq  $PATCH_PROT_RX, %rdx
    syscall

.Lpa_ret:
    popq  %r15
    popq  %r14
    popq  %r13
    popq  %r12
    popq  %rbx
    ret

# ============================================================================
# patch_init(rdi=slot, rsi=site_addr, rdx=target_addr) -> rax = 0 ok, -1 range err
# ============================================================================
.gas_comdat patch_init
.globl patch_init
patch_init:
    # rel = target_addr - (site_addr + 5)
    leaq  5(%rsi), %rcx
    movq  %rdx, %rax
    subq  %rcx, %rax

    # Check rel fits in signed 32-bit integer
    movslq %eax, %rcx
    cmpq  %rax, %rcx
    jne   .Lpi_range_err

    # Store site_addr and enabled = 0
    movq  %rsi, 0(%rdi)
    movq  $0, 24(%rdi)

    # Snapshot 5 original bytes from site_addr
    movq  $0, 8(%rdi)
    movl  0(%rsi), %ecx
    movl  %ecx, 8(%rdi)
    movzbl 4(%rsi), %ecx
    movb  %cl, 12(%rdi)

    # Encode `jmp rel32`: 0xe9 followed by 4-byte little-endian rel32
    movq  $0, 16(%rdi)
    movb  $0xe9, 16(%rdi)
    movl  %eax, 17(%rdi)

    xorq  %rax, %rax
    ret

.Lpi_range_err:
    movq  $-1, %rax
    ret

# ============================================================================
# patch_enable(rdi=slot) -> rax = 0 ok, <0 error
# ============================================================================
.gas_comdat patch_enable
.globl patch_enable
patch_enable:
    movl  $1, %esi
    jmp   patch_set

# patch_disable(rdi=slot) -> rax = 0 ok, <0 error
.gas_comdat patch_disable
.globl patch_disable
patch_disable:
    xorl  %esi, %esi
    jmp   patch_set

.section .text
# Apply the original or patched bytes, then commit the new state.
patch_set:
    xorl  %eax, %eax
    cmpq  $0, 24(%rdi)
    setne %al
    cmpq  %rsi, %rax
    je    .Lps_done

    pushq %rbx
    pushq %r12
    subq  $8, %rsp
    movq  %rdi, %r12
    movq  %rsi, %rbx
    leaq  8(%r12,%rbx,8), %rsi
    movq  0(%r12), %rdi
    call  patch_apply_5
    testq %rax, %rax
    js    .Lps_return
    movq  %rbx, 24(%r12)
    xorl  %eax, %eax
.Lps_return:
    addq  $8, %rsp
    popq  %r12
    popq  %rbx
    ret
.Lps_done:
    xorl  %eax, %eax
    ret

# ============================================================================
# patch_is_enabled(rdi=slot) -> rax = 0 or 1
# ============================================================================
.gas_comdat patch_is_enabled
.globl patch_is_enabled
patch_is_enabled:
    movq  24(%rdi), %rax
    ret
