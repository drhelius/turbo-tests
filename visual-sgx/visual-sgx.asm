; One picture made with the two VDCs and the VPC of the SuperGrafx. Red is always an error
;
; The windows and the rules have new values in each row. The good ones arrive just before the horizontal sync, and other ones
; just after it. Both VDCs also change their geometry several times in each frame

SUPERGRAFX_ONLY	= 1

ROM_ID		= $80
	.include "hw.inc"
	.include "macros.inc"
	.include "art.inc"

STATE		= RAM_RESULTS + 9
LINE		= 455
COMMAND		= 291
NORMAL_HSR	= $0202
NORMAL_HDR	= $3F1F
B_ROWS		= SECOND - 7

	.zp
	.org $2000
value:		ds 2
row:		ds 1
frames:		ds 1

	.code
	.bank BANK_NOPS
	.org NOPS
	ds NOPS_END - NOPS, $EA
nops_end:
	jmp [timeout_hook]
	.org $DFFF
	db ROM_ID + BANK_NOPS

	.bank 2
	.org $5FFF
	db ROM_ID + 2
	.bank 3
	.org $7FFF
	db ROM_ID + 3
	.bank 4
	.org $9FFF
	db ROM_ID + 4
	.bank 5
	.org $BFFF
	db ROM_ID + 5
	.bank 6
	.org $4000
	.incbin "art.bin"
art_end:
	db ROM_ID
	.bank 31
	.org $C000
	ds $1FFF, $FF
	db ROM_ID

	.bank BANK_CODE
	.org $FFF6
	dw brk_entry, irq1_entry, timer_entry, nmi_entry, reset
	.org $E000
	.include "startup.asm"
	.include "video.asm"
	.include "run.asm"
	.include "font.asm"

TO_B	.macro
	lda #1
	sta VPC_SELECT
	.endm

TO_A	.macro
	stz VPC_SELECT
	.endm

LOAD	.macro
	VDC R_CR, $0000
	VDC R_MWR, \4
	VDC R_HSR, NORMAL_HSR
	VDC R_HDR, NORMAL_HDR
	VDC R_VSR, $1702
	VDC R_VDR, \5
	VDC R_VCR, $00FF
	VDC R_BXR, $0000
	VDC R_BYR, $0000
	VDC R_RCR, $0000
	VDC R_DCR, $0000
	VDC R_MAWR, $0000
	st0 #R_VWR
	tia \1_DATA, \3, \1_SIZE
	VDC R_MAWR, $6000
	st0 #R_VWR
	tia CELLS_DATA, \3, CELLS_SIZE
	VDC R_MAWR, VRAM_SATB
	st0 #R_VWR
	tia \2_DATA, \3, \2_SIZE
	VDC R_DVSSR, VRAM_SATB
	.endm

results_main:
	lda #1
	sta STATE
	sta RAM_RESULTS + 13
	lda #6
	tam #2
	inc a
	tam #3
	inc a
	tam #4
	inc a
	tam #5
	jsr run_defaults
	lda art_end
	cmp #ROM_ID
	beq .loaded
	PRINT 1, 12, "THE ROM IS NOT COMPLETE"
.stop:
	bra .stop
.loaded:
	LOAD MAP_A, SAT_A, VDC_DL, $0010, A_ROWS - 1
	TO_B
	LOAD MAP_B, SAT_B, VDC2_DL, $0018, B_ROWS - 1
	VDC R_CR, CR_BG + CR_SPRITES
	TO_A
	VCE_ADDRESS $0000
	tia COLORS_DATA, VCE_DL, COLORS_SIZE
	lda #CR_BG + CR_SPRITES
	sta <run_cr
	sta <run_cr2
	VDC R_CR, CR_BG + CR_SPRITES
	lda #6
	sta <frames

picture:
	lda #$11
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	stz VPC_WINDOW1
	stz VPC_WINDOW2
	stz VPC_WINDOW1 + 1
	stz VPC_WINDOW2 + 1
	RUN rows, HEAD_FIRST - 2, LINE * 2 - 37
	lda <run_error
	sta RAM_RESULTS + 14
	lda <frames
	beq picture
	dec <frames
	bne picture
	lda #2
	sta STATE
	bra picture

; Each turn takes one line. The write of the good PR1 ends 3 cycles before the sync, and the next one 3 cycles after it. The
; command of the row starts 70 cycles after the sync
MOVE	.macro
	lda \1_DATA,y
	sta \2
	.endm

rows:
	stz <row
next_line:
	ldy <row
	MOVE GOOD_W1L, VPC_WINDOW1
	MOVE GOOD_W1H, VPC_WINDOW1 + 1
	MOVE GOOD_W2L, VPC_WINDOW2
	MOVE GOOD_W2H, VPC_WINDOW2 + 1
	MOVE GOOD_P2, VPC_PRIORITY + 1
	lda GOOD_P1_DATA,y
	ldx LATE_P1_DATA,y
	sta VPC_PRIORITY
	stx VPC_PRIORITY
	MOVE LATE_W1L, VPC_WINDOW1
	MOVE LATE_W1H, VPC_WINDOW1 + 1
	MOVE LATE_W2L, VPC_WINDOW2
	MOVE LATE_W2H, VPC_WINDOW2 + 1
	MOVE LATE_P2, VPC_PRIORITY + 1
	ldx COMMANDS_DATA,y
	jmp [commands,x]

commands:
	dw no_command, second_picture, narrow, wide, dots_fast, dots_width, dots_slow, three_displays, one_display

no_command:
	DELAY COMMAND
end_line:
	inc <row
	lda <row
	cmp #HEAD_ROWS
	bne next_line
	lda #$11
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	VDC_B R_VDR, B_ROWS - 1
	VDC_B R_VSR, $1702
	VDC_B R_VCR, $00FF
	rts

; The first picture of B ends with a VCR of 3 lines. Then VSW has 1 line and VDS 3, and the second picture starts
second_picture:
	VDC_B R_VCR, $0002
	VDC_B R_VSR, $0200
	VDC_B R_VDR, SECOND_ROWS - 1
	DELAY COMMAND - 3 * 24 - 4
	jmp end_line

; B has 64 pixels, from the pixel 96 of A
narrow:
	VDC_B R_HSR, $0E02
	VDC_B R_HDR, $3F07
	DELAY COMMAND - 2 * 24 - 4
	jmp end_line

wide:
	DELAY 150
	VDC_B R_HSR, NORMAL_HSR
	VDC_B R_HDR, NORMAL_HDR
	DELAY COMMAND - 150 - 2 * 24 - 4
	jmp end_line

; 512 pixels in both VDCs. The display of this line has already started with the old width
dots_fast:
	lda #$02
	sta VCE_CR
	VDC R_HSR, $0B02
	VDC R_HDR, $3F3F
	VDC_B R_HSR, $0B02
	VDC_B R_HDR, $3F3F
	DELAY COMMAND - 8 - 2 * 15 - 2 * 24 - 4
	jmp end_line

; The last line with fast dots has only 256 of them, so it ends before the clock changes
dots_width:
	DELAY 60
	VDC R_HDR, NORMAL_HDR
	VDC_B R_HDR, NORMAL_HDR
	DELAY COMMAND - 60 - 15 - 24 - 4
	jmp end_line

dots_slow:
	DELAY 210
	stz VCE_CR
	VDC R_HSR, NORMAL_HSR
	VDC_B R_HSR, NORMAL_HSR
	DELAY COMMAND - 210 - 6 - 15 - 24 - 4
	jmp end_line

; With an HDW of 4 characters, the VDC A has time for three displays in a line, and each one is a new row
three_displays:
	VDC R_HDR, $0303
	DELAY COMMAND - 15 - 4
	jmp end_line

one_display:
	VDC R_HDR, NORMAL_HDR
	DELAY COMMAND - 15 - 4
	jmp end_line
