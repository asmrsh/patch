.ifndef PATCH_PATCH_INC
.equ PATCH_PATCH_INC, 1

.equ PATCH_SLOT_SIZE, 32

.macro PATCH_SLOT label
\label:
    .byte 0x0f, 0x1f, 0x44, 0x00, 0x00
.endm

.endif
