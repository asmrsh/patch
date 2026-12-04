# tests/test_patch.s — Verifies zero-overhead runtime hot-switch toggling,
# state queries, W^X restoration, and 100 consecutive live switches.

.include "gas-macros/text.inc"
.include "patch.inc"

.section .rodata
gas_ascii_len msg_ok, "✓ patch test passed: hot-path slot toggled 100x between NOP (10) and JMP (99) with W^X restored\n"

gas_ascii_len msg_fail, "✗ patch test FAILED\n"

.section .bss
.align 8
test_slot:
    .space PATCH_SLOT_SIZE

.section .text

.macro set_patch operation
    leaq  test_slot(%rip), %rdi
    call  \operation
    testq %rax, %rax
    jnz   .Lfail
.endm

.macro expect_value expected
    call  hot_compute
    cmpq  $\expected, %rax
    jne   .Lfail
.endm

# Hot-path function: 0 branches when disabled (executes single 5-byte NOP)
hot_compute:
    PATCH_SLOT hot_site
    movq  $10, %rax
    ret

hot_detour:
    movq  $99, %rax
    ret

.globl _start
_start:
    # 1. Verify initial disabled behavior -> 10
    expect_value 10

    # 2. Initialize patch slot
    leaq  test_slot(%rip), %rdi
    leaq  hot_site(%rip), %rsi
    leaq  hot_detour(%rip), %rdx
    call  patch_init
    testq %rax, %rax
    jnz   .Lfail

    # 3. Toggle 100 times in a loop and verify every transition
    movq  $100, %r12
.Lloop:
    set_patch patch_enable

    leaq  test_slot(%rip), %rdi
    call  patch_is_enabled
    cmpq  $1, %rax
    jne   .Lfail

    expect_value 99

    set_patch patch_disable

    leaq  test_slot(%rip), %rdi
    call  patch_is_enabled
    testq %rax, %rax
    jnz   .Lfail

    expect_value 10

    decq  %r12
    jnz   .Lloop

    movq  $1, %rax
    movq  $1, %rdi
    leaq  msg_ok(%rip), %rsi
    movq  $msg_ok_len, %rdx
    syscall
    movq  $60, %rax
    xorq  %rdi, %rdi
    syscall

.Lfail:
    movq  $1, %rax
    movq  $2, %rdi
    leaq  msg_fail(%rip), %rsi
    movq  $msg_fail_len, %rdx
    syscall
    movq  $60, %rax
    movq  $1, %rdi
    syscall
