; Macros of the common code and of the tests

; Writes a word in a register of the VDC in 15 cycles
VDC	.macro
	st0 #\1
	st1 #LOW(\2)
	st2 #HIGH(\2)
	.endm

VDC_B	.macro
	lda #\1
	sta VDC2_AR
	lda #LOW(\2)
	sta VDC2_DL
	lda #HIGH(\2)
	sta VDC2_DH
	.endm

VCE_ADDRESS	.macro
	lda #LOW(\1)
	sta VCE_AL
	lda #HIGH(\1)
	sta VCE_AH
	.endm

; PRINT column, row, "TEXT"
PRINT	.macro
	bra .skip\@
.text\@:
	db \3, 0
.skip\@:
	ldx #\1
	ldy #\2
	jsr text_at
	lda #LOW(.text\@)
	sta <text_pointer
	lda #HIGH(.text\@)
	sta <text_pointer + 1
	jsr text_string
	.endm

TEST	.macro
	dw \2
	db \1, 0
	.endm

TESTS_END	.macro
	dw 0
	.endm

CHECK	.macro
	ldx #\1
	jsr check_byte
	.endm

CHECK_CYCLES	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	jsr check_cycles
	.endm

CHECK_WORD	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	jsr check_word
	.endm

CHECK_RANGE	.macro
	lda #LOW(\2)
	sta <last
	lda #HIGH(\2)
	sta <last + 1
	lda #LOW(\1)
	ldx #HIGH(\1)
	jsr check_range
	.endm

RUN	.macro
	lda #LOW(\1)
	sta <run_code
	lda #HIGH(\1)
	sta <run_code + 1
	lda #LOW(\2)
	sta <run_line
	lda #HIGH(\2)
	sta <run_line + 1
	lda #LOW(\3)
	sta <run_cycle
	lda #HIGH(\3)
	sta <run_cycle + 1
	jsr run
	.endm

TIME	.macro
	lda #LOW(\4 + RUN_END)
	sta <value
	lda #HIGH(\4 + RUN_END)
	sta <value + 1
	lda #LOW(\1)
	sta <run_code
	lda #HIGH(\1)
	sta <run_code + 1
	lda #LOW(\2)
	sta <run_line
	lda #HIGH(\2)
	sta <run_line + 1
	lda #LOW(\3)
	sta <run_cycle
	lda #HIGH(\3)
	sta <run_cycle + 1
	jsr time
	.endm

; 2 to 33 cycles, and the 7 of the JMP
RUN_FINE	.macro
	.if (\1) & 1
	sax
	.else
	nop
	.endif
	.if (\1) / 2
	ds (\1) / 2, $EA
	.endif
	jmp [run_code]
	.endm

; Waits exactly that number of cycles, from 2 to 65535. It changes X, Y and the flags
DELAY	.macro
	.if (\1) >= 1544
	ldy #((\1) - 4) / 1540
	ldx #0
.long\@:
	dex
	bne .long\@
	dey
	bne .long\@
	DELAY_X (\1) - 2 - (((\1) - 4) / 1540) * 1540
	.else
	DELAY_X (\1)
	.endif
	.endm

DELAY_X	.macro
	.if (\1) >= 8
	ldx #LOW(((\1) - 2) / 6)
.loop\@:
	dex
	bne .loop\@
	DELAY_REST (\1) - (((\1) - 2) / 6) * 6
	.else
	DELAY_REST (\1)
	.endif
	.endm

DELAY_REST	.macro
	.if (\1) & 1
	sxy
	.if (\1) > 3
	ds ((\1) - 3) / 2, $EA
	.endif
	.else
	ds (\1) / 2, $EA
	.endif
	.endm

MEASURE	.macro
	jsr length_begin
	.endm

CYCLES	.macro
	jsr length_end
	CHECK_CYCLES \1
	.endm

; Asks for the raster interrupt of a row from the code of TIME, in 20 cycles
RASTER	.macro
	st0 #R_RCR
	st1 #LOW((\1) + 64)
	st0 #R_CR
	st1 #CR_BG + CR_RASTER
	.endm

; CHECK_CYCLES with a different value for each console
CHECK_CONSOLE	.macro
	lda <supergrafx
	bne .supergrafx\@
	CHECK_CYCLES \1
	bra .end\@
.supergrafx\@:
	CHECK_CYCLES \2
.end\@:
	.endm

; In a handler, disables the interrupts after 64 of them, because an interrupt that never ends would stop the ROM
IRQ_LIMIT	.macro
	inc <irq_total
	bbr6 <irq_total, .good\@
	pha
	lda #$07
	sta IRQ_MASK
	lda #RUN_TIMEOUT
	sta <run_error
	pla
.good\@:
	.endm

; WAITS code, line, cycle, length, starts
;	The code starts with RASTER of the line + 2, and length is its number of cycles without waits. value is the total
WAITS	.macro
	lda #LOW(\1)
	sta <run_code
	lda #HIGH(\1)
	sta <run_code + 1
	lda #LOW(\2)
	sta <run_line
	lda #HIGH(\2)
	sta <run_line + 1
	lda #LOW(\3)
	sta <wait_start
	lda #HIGH(\3)
	sta <wait_start + 1
	lda #LOW(2 * 455 - (\4) - RUN_END)
	sta <wait_end
	lda #HIGH(2 * 455 - (\4) - RUN_END)
	sta <wait_end + 1
	lda #\5
	jsr waits
	.endm
