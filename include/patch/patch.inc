.ifndef PATCH_PATCH_INC
.equ PATCH_PATCH_INC, 1

.include "gas-macros/nop.inc"

.equ PATCH_SLOT_SIZE, 32

.macro PATCH_SLOT label
\label:
    gas_nop5
.endm

.endif
