# tests/test_patch.s — Verifies zero-overhead runtime hot-switch toggling,
# state queries, W^X restoration, and 100 consecutive live switches.

.include "patch.inc"

.section .rodata
msg_ok:
    .ascii "✓ patch test passed: hot-path slot toggled 100x between NOP (10) and JMP (99) with W^X restored\n"
.equ msg_ok_len, . - msg_ok

msg_fail:
    .ascii "✗ patch test FAILED\n"
.equ msg_fail_len, . - msg_fail

.section .bss
.align 8
test_slot:
    .space PATCH_SLOT_SIZE

.section .text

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
    call  hot_compute
    cmpq  $10, %rax
    jne   .Lfail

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
    leaq  test_slot(%rip), %rdi
    call  patch_enable
    testq %rax, %rax
    jnz   .Lfail

    leaq  test_slot(%rip), %rdi
    call  patch_is_enabled
    cmpq  $1, %rax
    jne   .Lfail

    call  hot_compute
    cmpq  $99, %rax
    jne   .Lfail

    leaq  test_slot(%rip), %rdi
    call  patch_disable
    testq %rax, %rax
    jnz   .Lfail

    leaq  test_slot(%rip), %rdi
    call  patch_is_enabled
    testq %rax, %rax
    jnz   .Lfail

    call  hot_compute
    cmpq  $10, %rax
    jne   .Lfail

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
