; The raster interrupt and the vertical blank interrupt: their lines, their cycles and the last moment to change them
;
; The cycles are counted from the raster interrupt of a row. The next one comes 455 cycles later

SHOW_ALIGNMENT	= 1

ROM_ID		= $38
	.include "suite.asm"

rom_title:
	db "RASTER", 0

rom_tests:
	TEST "ROW TO ROW", test_step
	TEST "FIRST AND LAST", test_range
	TEST "FRAME LINES", test_frame
	TEST "FLAG AND ENABLE", test_flag
	TEST "NO REPEAT", test_repeat
	TEST "EVERY ROW", test_every
	TEST "BLANK LINE", test_blank
	TEST "BLANK, 352 PIX.", test_blank_352
	TEST "BLANK, 512 PIX.", test_blank_512
	TEST "BURST MODE", test_burst
	TEST "RCR DEADLINE", test_rcr
	TEST "RCR HIGH BYTE", test_rcr_high
	TEST "RASTER ENABLE", test_enable
	TEST "BLANK ENABLE", test_blank_enable
	TESTS_END

ROW		= 100

; The same row again is the reference. The next rows are 455 cycles apart
test_step:
	TIME next_row, ROW, 200, 20
	CHECK_CYCLES 455
	TIME .second, ROW, 200, 20
	CHECK_CYCLES 455 * 2
	TIME .tenth, ROW, 200, 20
	CHECK_CYCLES 455 * 10
	rts
.second:
	RASTER ROW + 2
	jmp STREAM
.tenth:
	RASTER ROW + 10
	jmp STREAM

next_row:
	RASTER ROW + 1
	jmp STREAM

; Waits for two frames with a value in RCR, and checks if the flag is set
SEEN	.macro
	VDC R_RCR, \1
	VDC R_CR, CR_BG + CR_RASTER
	lda VDC_SR
	DELAY 60000
	DELAY 60000
	DELAY 60000
	DELAY 60000
	lda VDC_SR
	and #SR_RASTER
	CHECK \2
	.endm

; The row 0 has the value 64. The rows continue after the picture until the next one starts, 262 in a frame of 262 lines
test_range:
	SEEN 64, SR_RASTER
	SEEN 63, $00
	SEEN 0, $00
	SEEN 64 + 224, SR_RASTER
	SEEN 64 + 261, SR_RASTER
	SEEN 64 + 262, $00
	lda #$04
	sta VCE_CR
	SEEN 64 + 262, SR_RASTER
	SEEN 64 + 263, $00
	rts

; From the row 250 to the row 10 of the next frame
test_frame:
	TIME .code, 250, 200, 5020
	CHECK_CYCLES (262 - 240) * 455
	lda #$04
	sta VCE_CR
	jsr frame_wait
	TIME .code, 250, 200, 5020
	CHECK_CYCLES (263 - 240) * 455
	rts
.code:
	RASTER 10
	st0 #R_RCR
	st2 #$00
	DELAY 5000 - 10
	jmp STREAM

; The flag is set only if the interrupt is enabled in that moment. A read of the status clears it
test_flag:
	RUN .code, ROW, 200
	lda <data
	CHECK SR_RASTER
	lda <data + 1
	CHECK $00
	lda <data + 2
	CHECK $00
	rts
.code:
	RASTER ROW + 1
	DELAY 455
	lda VDC_SR
	sta <data
	lda VDC_SR
	sta <data + 1
	st0 #R_RCR
	st1 #64 + ROW + 2
	st0 #R_CR
	st1 #CR_BG
	DELAY 455
	st1 #CR_BG + CR_RASTER
	DELAY 40
	lda VDC_SR
	sta <data + 2
	rts

; There is one event in each frame. If the program selects the row that has just started, it comes in the next frame
test_repeat:
	RUN .code, ROW, 200
	lda <data
	CHECK SR_RASTER
	lda <data + 1
	CHECK $00
	lda <data + 2
	CHECK $00
	rts
.code:
	RASTER ROW + 1
	DELAY 455
	lda VDC_SR
	sta <data
	st0 #R_RCR
	st1 #64 + ROW + 1
	DELAY 455 * 3
	lda VDC_SR
	sta <data + 1
	st1 #64 + ROW - 10
	DELAY 455 * 3
	lda VDC_SR
	sta <data + 2
	rts

CHAIN_ROWS	= 20
CHAIN_IRQ	= 79
CHAIN_STATUS	= RAM_FREE
CHAIN_LOW	= CHAIN_STATUS + CHAIN_ROWS
CHAIN_HIGH	= CHAIN_LOW + CHAIN_ROWS

; A handler can ask for the next row each time
test_every:
	RUN .code, ROW, 200
	lda <data
	CHECK CHAIN_ROWS
	lda <data
	cmp #CHAIN_ROWS
	bne .end
	clx
.flags:
	phx
	lda CHAIN_STATUS,x
	CHECK SR_RASTER
	plx
	inx
	cpx #CHAIN_ROWS
	bne .flags
	ldx #1
.spacing:
	lda CHAIN_LOW,x
	sec
	sbc CHAIN_LOW - 1,x
	sta <value
	lda CHAIN_HIGH,x
	sbc CHAIN_HIGH - 1,x
	sta <value + 1
	phx
	CHECK_CYCLES (455 - CHAIN_IRQ) / 2
	plx
	inx
	cpx #CHAIN_ROWS
	bne .spacing
.end:
	rts
.code:
	lda #LOW(.handler)
	sta <irq1_hook
	lda #HIGH(.handler)
	sta <irq1_hook + 1
	stz <data
	cly
	RASTER ROW + 1
	st0 #R_RCR
	cli
	jmp NOPS
.handler:
	lda VDC_SR
	sta CHAIN_STATUS,y
	tsx
	lda RAM_STACK + 2,x
	sta CHAIN_LOW,y
	lda RAM_STACK + 3,x
	sta CHAIN_HIGH,y
	iny
	sty <data
	cpy #CHAIN_ROWS
	bne .next
	stz VDC_DL
	lda #LOW(.extra)
	sta <irq1_hook
	lda #HIGH(.extra)
	sta <irq1_hook + 1
	lda #LOW(.tail)
	sta RAM_STACK + 2,x
	lda #HIGH(.tail)
	sta RAM_STACK + 3,x
	rti
.tail:
	DELAY 455 * 5
	sei
	rts
.extra:
	inc <data
	jmp run_return
.next:
	tya
	clc
	adc #64 + ROW + 1
	sta VDC_DL
	rti

; With 224 rows, the raster interrupt of the row 224 comes just before the vertical blank
BLANK_ROW	= 224

raster_224:
	RASTER BLANK_ROW
	st0 #R_RCR
	st2 #HIGH(BLANK_ROW + 64)
	jmp STREAM

blank_224:
	st0 #R_CR
	st1 #CR_BG + CR_BLANK
	jmp STREAM

test_blank:
	TIME raster_224, 220, 200, 30
	CHECK_CYCLES 4 * 455
	TIME blank_224, 220, 200, 10
	CHECK_RANGE 4 * 455 + 99, 4 * 455 + 100
	lda <run_status
	CHECK SR_BLANK
; With 200 rows
	VDC R_VDR, 199
	VDC R_VCR, $0030
	jsr frame_wait
	TIME blank_224, 196, 200, 10
	CHECK_RANGE 4 * 455 + 99, 4 * 455 + 100
	rts

test_blank_352:
	lda #$01
	sta VCE_CR
	VDC R_HSR, $0303
	VDC R_HDR, $062B
	jsr frame_wait
	TIME raster_224, 220, 200, 30
	CHECK_CYCLES 4 * 455
	TIME blank_224, 220, 200, 10
	CHECK_RANGE 4 * 455 + 92, 4 * 455 + 93
	rts

test_blank_512:
	lda #$02
	sta VCE_CR
	VDC R_HSR, $0B02
	VDC R_HDR, $053F
	jsr frame_wait
	TIME raster_224, 220, 200, 30
	CHECK_CYCLES 4 * 455
	TIME blank_224, 220, 200, 10
	CHECK_RANGE 4 * 455 + 106, 4 * 455 + 107
	rts

; Without background and sprites, both interrupts come at the same time as always
test_burst:
	stz <run_cr
	VDC R_CR, $0000
	DELAY 60000
	DELAY 60000
	TIME .row, ROW, 200, 20
	CHECK_CYCLES 455
	TIME .blank, 220, 200, 10
	CHECK_RANGE 4 * 455 + 99, 4 * 455 + 100
	rts
.row:
	st0 #R_RCR
	st1 #64 + ROW + 1
	st0 #R_CR
	st1 #CR_RASTER
	jmp STREAM
.blank:
	st0 #R_CR
	st1 #CR_BLANK
	jmp STREAM

; Writes to RCR around the interrupt of the next row. The VDC compares the row a moment before the interrupt, so the last
; write in time ends in the cycle 452
;
; RCR_AT first value, new value, cycle, expected
RCR_AT	.macro
	lda #64 + ROW + \1
	sta <data + 1
	lda #64 + ROW + \2
	sta <data + 2
	RUN rcr_code, ROW, (\3) - 250
	lda <data
	CHECK \4
	.endm

rcr_code:
	st0 #R_CR
	st1 #CR_BG + CR_RASTER
	st0 #R_RCR
	lda <data + 1
	sta VDC_DL
	lda VDC_SR
	lda <data + 2
	DELAY 250 - 41 
	sta VDC_DL
	DELAY 40
	lda VDC_SR
	and #SR_RASTER
	sta <data
	rts

test_rcr:
	RCR_AT 50, 1, 430, SR_RASTER
	RCR_AT 50, 1, 452, SR_RASTER
	RCR_AT 50, 1, 453, $00
	RCR_AT 1, 50, 430, $00
	RCR_AT 1, 50, 452, $00
	RCR_AT 1, 50, 453, SR_RASTER
	rts

; The same with the high byte, which has the bit 8 of the row
RCR_HIGH_AT	.macro
	lda #\1
	sta <data + 1
	lda #\2
	sta <data + 2
	RUN rcr_high_code, ROW, (\3) - 250
	lda <data
	CHECK \4
	.endm

rcr_high_code:
	st0 #R_CR
	st1 #CR_BG + CR_RASTER
	st0 #R_RCR
	lda <data + 1
	sta VDC_DH
	st1 #64 + ROW + 1
	lda VDC_SR
	lda <data + 2
	DELAY 250 - 46
	sta VDC_DH
	DELAY 40
	lda VDC_SR
	and #SR_RASTER
	sta <data
	rts

test_rcr_high:
	RCR_HIGH_AT 1, 0, 430, SR_RASTER
	RCR_HIGH_AT 1, 0, 452, SR_RASTER
	RCR_HIGH_AT 1, 0, 453, $00
	RCR_HIGH_AT 0, 1, 452, $00
	RCR_HIGH_AT 0, 1, 453, SR_RASTER
	rts

; The last write to CR that disables the interrupt ends in the cycle 453 or 454, and the last one that enables it one or two
; cycles later. It depends on the power-on, but one of the two last checks together is always between both moments
CR_AT	.macro
	lda #\1
	sta <data + 1
	lda #\2
	sta <data + 2
	RUN cr_code, ROW, (\3) - 250
	lda <data
	.if (\4) < 256
	CHECK \4
	.endif
	.endm

cr_code:
	st0 #R_RCR
	st1 #64 + ROW + 1
	st0 #R_CR
	lda <data + 1
	sta VDC_DL
	lda VDC_SR
	lda <data + 2
	DELAY 250 - 41
	sta VDC_DL
	DELAY 40
	lda VDC_SR
	and #SR_RASTER
	sta <data
	rts

CR_ON		= CR_BG + CR_RASTER
NO_CHECK	= 256

test_enable:
	CR_AT CR_BG, CR_ON, 430, SR_RASTER
	CR_AT CR_BG, CR_ON, 453, SR_RASTER
	CR_AT CR_BG, CR_ON, 458, $00
	CR_AT CR_ON, CR_BG, 452, $00
	CR_AT CR_ON, CR_BG, 456, SR_RASTER
	CR_AT CR_BG, CR_ON, 454, SR_RASTER
	CR_AT CR_ON, CR_BG, 455, SR_RASTER
	CR_AT CR_ON, CR_BG, 454, NO_CHECK
	pha
	CR_AT CR_BG, CR_ON, 455, NO_CHECK
	pla
	ora <data
	CHECK SR_RASTER
	rts

; The same with the vertical blank, 99 cycles after the raster interrupt of the row 224
BLANK_AT	.macro
	lda #\1
	sta <data + 1
	lda #\2
	sta <data + 2
	RUN blank_code, 223, 455 + (\3) - 250
	lda <data
	CHECK \4
	.endm

blank_code:
	st0 #R_CR
	lda <data + 1
	sta VDC_DL
	lda VDC_SR
	lda <data + 2
	DELAY 250 - 31
	sta VDC_DL
	DELAY 40
	lda VDC_SR
	and #SR_BLANK
	sta <data
	rts

BLANK_ON	= CR_BG + CR_BLANK

test_blank_enable:
	BLANK_AT CR_BG, BLANK_ON, 80, SR_BLANK
	BLANK_AT CR_BG, BLANK_ON, 98, SR_BLANK
	BLANK_AT CR_BG, BLANK_ON, 100, $00
	BLANK_AT BLANK_ON, CR_BG, 98, $00
	BLANK_AT BLANK_ON, CR_BG, 100, SR_BLANK
	rts
