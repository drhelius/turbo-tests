ROM_ID		= $88
	.include "hw.inc"
	.include "macros.inc"
	.include "art.inc"

STATE		= RAM_RESULTS + 9
NUMBER		= RAM_RESULTS + 12
DISPLAY		= CR_BG + CR_SPRITES + CR_BLANK
HOLD		= 60

	.zp
	.org $2000
value:		ds 2
mode:		ds 1
frames:		ds 1
runs:		ds 2
length:		ds 1
palette:	ds 1
warmup:		ds 1

	.code
	.bank BANK_NOPS
	.org NOPS
	ds 900, $EA
nops_end:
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
	dw ignore, ignore, ignore, ignore, start
	.org $E000
	.include "startup.asm"
	.include "video.asm"
	.include "font.asm"

start:
	sei
	csh
	lda #$FF
	tam #0
	VCE_ADDRESS 0
	lda #COLOR_BACK
	sta VCE_DL
	stz VCE_DH
	VCE_ADDRESS $100
	lda #COLOR_BACK
	sta VCE_DL
	stz VCE_DH
	jmp reset

ignore:
	rti

results_main:
	lda #1
	sta STATE
	lda <supergrafx
	sta RAM_RESULTS + 13
	lda #6
	tam #2
	inc a
	tam #3
	inc a
	tam #4
	inc a
	tam #5
	lda art_end
	cmp #ROM_ID
	beq .loaded
	PRINT 1, 12, "THE ROM IS NOT COMPLETE"
.stop:
	bra .stop
.loaded:
	VDC R_CR, CR_BLANK
	lda #4
	sta VCE_CR
	jsr wait_blank
	jsr wait_blank
	VDC R_MAWR, 0
	st0 #R_VWR
	ldy #32
	clx
.clear:
	st1 #0
	st2 #0
	dex
	bne .clear
	dey
	bne .clear
	VDC R_MAWR, MAP_BASE
	st0 #R_VWR
	tia MAPS_DATA, VDC_DL, MAPS_SIZE
	VDC R_MAWR, TILE_BASE
	st0 #R_VWR
	tia TILES_DATA, VDC_DL, TILES_SIZE
	VDC R_MAWR, $6000
	st0 #R_VWR
	tia CELLS_DATA, VDC_DL, CELLS_SIZE
	VDC R_MAWR, VRAM_SATB
	st0 #R_VWR
	tia .sprite, VDC_DL, 8
	VCE_ADDRESS 0
	ldx #16
.red:
	tia OFF_DATA, VCE_DL, 32
	dex
	bne .red
	tia LABEL_DATA, VCE_DL, LABEL_SIZE
	VDC R_DCR, $03
	lda #6
	sta <warmup
	jsr wait_blank
	jsr prepare
	jmp change
.sprite:
	dw 96 + 64, 112 + 32, $0300, $1180

wait_blank:
	lda VDC_SR
.wait:
	lda VDC_SR
	and #SR_BLANK
	beq .wait
	rts

prepare:
	VDC R_MAWR, VRAM_SATB + 2
	st0 #R_VWR
	lda <mode
	sta VDC_DL
	st2 #$03
	VDC R_DVSSR, VRAM_SATB
	rts

change:
	jsr set_mode
	jsr wait_blank
	VDC R_CR, DISPLAY
	VDC R_BXR, 1024 - 128
	VDC R_BYR, 512 - 112
	ldx <mode
	txa
	lsr a
	lsr a
	lsr a
	inc a
	sta NUMBER
	lda #HOLD
	sta <frames
	jsr load_map
	bra picture

frame:
	DELAY 58000
	jsr set_mode
	jsr wait_blank
	lda <frames
	cmp #HOLD / 2
	bne .same
	ldx NUMBER
	st0 #R_BXR
	lda SCROLL_X_DATA - 1,x
	sta VDC_DH
	st0 #R_BYR
	lda SCROLL_Y_DATA - 1,x
	sta VDC_DH
.same:
	lda <warmup
	beq picture
	dec <warmup
	bne picture
	lda #2
	sta STATE
picture:
	ldx <mode
	st0 #R_MWR
	lda MODES_DATA + 1,x
	sta VDC_DL
	dec <frames
	bne frame
	lda <mode
	clc
	adc #8
	cmp #MODES_SIZE
	bcc .next
	cla
.next:
	sta <mode
	jsr prepare
	DELAY 58000
	jmp change

set_mode:
	ldx <mode
	st0 #R_MWR
	lda MODES_DATA,x
	sta VDC_DL
	rts

load_map:
	lda <palette
	sta VCE_AL
	stz VCE_AH
	tia OFF_DATA, VCE_DL, OFF_SIZE
	lda MODES_DATA + 7,x
	sta <palette
	sta VCE_AL
	stz VCE_AH
	lda MODES_DATA + 4,x
	sta <runs
	lda MODES_DATA + 5,x
	sta <runs + 1
	lda MODES_DATA + 6,x
	sta <length
	st0 #R_SOUR
	lda MODES_DATA + 2,x
	sta VDC_DL
	lda MODES_DATA + 3,x
	sta VDC_DH
.sat:
	lda VDC_SR
	and #SR_SATB
	beq .sat
	cly
.copy:
	st0 #R_DESR
	lda [runs],y
	sta VDC_DL
	iny
	lda [runs],y
	sta VDC_DH
	iny
	st0 #R_LENR
	lda [runs],y
	sta VDC_DL
	iny
	lda [runs],y
	sta VDC_DH
	iny
.wait:
	lda VDC_SR
	and #SR_COPY
	beq .wait
	cpy <length
	bne .copy
	ldx #48
.colors:
	lda [runs],y
	sta VCE_DL
	iny
	lda [runs],y
	sta VCE_DH
	iny
	dex
	bne .colors
	rts
