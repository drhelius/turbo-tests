; One still picture. Most parts are drawn by the hardware itself, with writes of the CPU in exact cycles. Red is always an error
;
; Each timed region uses three raster interrupts. If synchronization fails, its numbers turn red and the next region continues

ROM_ID		= $78
	.include "hw.inc"
	.include "macros.inc"
	.include "art.inc"

DISPLAY		= CR_BG + CR_SPRITES
STATE		= RAM_RESULTS + 9
ERRORS		= RAM_RESULTS + 14
LINE		= 455
LOCK_END	= 90
STREAM_2	= NOPS + 874
STREAM_3	= NOPS + 862

	.zp
	.org $2000
value:		ds 2
irq_hook:	ds 2
saved_sp:	ds 1
target:		ds 1
region:		ds 1
frames:		ds 1
errors_now:	ds 1
rows:		ds 1
contacts:	ds 6
tail:		ds 2

	.code
	.bank BANK_NOPS
	.org NOPS
	ds 900, $EA
nops_end:
	jmp missed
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
	dw ignore, irq1, ignore, ignore, reset
	.org $E000
	.include "startup.asm"
	.include "video.asm"
	.include "font.asm"

ignore:
	rti
irq1:
	jmp [irq_hook]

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
	VDC R_CR, 0
	lda #4
	sta VCE_CR
	VDC R_MWR, $0058
	VDC R_MAWR, 0
	st0 #R_VWR
	tia MAP_DATA, VDC_DL, MAP_SIZE
	VDC R_MAWR, $5000
	st0 #R_VWR
	tia SOURCE_DATA, VDC_DL, SOURCE_SIZE
	VDC R_MAWR, $6000
	st0 #R_VWR
	tia CELLS_DATA, VDC_DL, CELLS_SIZE
	VDC R_MAWR, $7E00
	st0 #R_VWR
	tia SAT_DATA, VDC_DL, SAT_SIZE
	VCE_ADDRESS 0
	tia COLORS_DATA, VCE_DL, COLORS_SIZE
	VDC R_DVSSR, VRAM_SATB
	VDC R_CR, CR_BLANK
	jsr wait_blank
	jsr wait_blank
	lda #IRQ_2 + IRQ_TIMER
	sta IRQ_MASK
	lda #6
	sta <frames
	jmp prepare

wait_blank:
	lda VDC_SR
.wait:
	lda VDC_SR
	and #SR_BLANK
	beq .wait
	rts

report:
	lda <errors_now
	sta ERRORS
	VCE_ADDRESS $112
	ldx #5
.check:
	lda <contacts,x
	and #SR_COLLISION
	cmp .expected,x
	bne .set
	dex
	bpl .check
	cla
	cmp #0
.set:
	jsr color
	VCE_ADDRESS $004
	lda <tail
	and #SR_COLLISION + SR_RASTER
	cmp #SR_RASTER
	bne .edge
	lda <tail + 1
	and #SR_COLLISION + SR_RASTER
	cmp #SR_COLLISION
.edge:
	jsr color
	VCE_ADDRESS 5
	clx
.label:
	jsr .label_color
	inx
	cpx #10
	bne .label
	VCE_ADDRESS $107
	ldx #1
	jsr .label_color
	VCE_ADDRESS $10A
	ldx #5
	jmp .label_color
.label_color:
	lda .masks,x
	and <errors_now
	bne red
	lda #$CF
	sta VCE_DL
	lda #1
	sta VCE_DH
	rts
.expected:
	db 1, 1, 1, 0, 0, 1
.masks:
	db $10, $02, $20, $01, $00, $08, $04, $04, $80, $40

color:
	beq white
red:
	lda #$38
	sta VCE_DL
	stz VCE_DH
	rts
white:
	lda #$FF
	sta VCE_DL
	lda #1
	sta VCE_DH
	rts

prepare:
	VDC R_CR, DISPLAY
	VDC R_BXR, 0
	VDC R_BYR, 0
	VDC R_DVSSR, $7E00
	VDC R_DCR, $10
	VDC R_MAWR, DMA_TARGET
	st0 #R_VWR
	tia INITIAL_DATA, VDC_DL, INITIAL_SIZE
	VDC R_CR, DISPLAY + $1000
	VDC R_MAWR, ALIAS_BASE
	st0 #R_VWR
	tia RESTORE_DATA, VDC_DL, RESTORE_SIZE
	VDC R_CR, DISPLAY
	VDC R_SOUR, $5000
	VDC R_DESR, DMA_TARGET
	VCE_ADDRESS 0
	tia COLORS_DATA + 2, VCE_DL, 2
	VCE_ADDRESS $031
	lda #$CF
	sta VCE_DL
	stz VCE_DH
	stz <errors_now
	jmp picture

HOOK	.macro
	lda #LOW(\1)
	sta <irq_hook
	lda #HIGH(\1)
	sta <irq_hook + 1
	.endm

NEXT_IRQ	.macro
	ldx <saved_sp
	txs
	st0 #R_RCR
	lda <target
	clc
	adc #\1
	sta VDC_DL
	DELAY 5
	HOOK \2
	cli
	jmp NOPS
	.endm

lock:
	sta <target
	stx <region
	tsx
	stx <saved_sp
	st0 #R_RCR
	sta VDC_DL
	cmp #64
	bcs .low
	st2 #$01
	bra .arm
.low:
	st2 #$00
.arm:
	HOOK first
	VDC R_CR, DISPLAY + CR_RASTER
	lda VDC_SR
	cli
.wait:
	ldx #3
.loop:
	ds 72, $EA
	dex
	bne .loop
	dey
	bne .wait
missed:
	sei
	ldx <saved_sp
	txs
	VDC R_CR, DISPLAY
	lda VDC_SR
	lda <region
	tsb <errors_now
	sec
	rts

first:
	lda VDC_SR
	and #SR_RASTER
	beq missed
	NEXT_IRQ 4, second

second:
	lda VDC_SR
	and #SR_RASTER
	beq missed
	tsx
	lda RAM_STACK + 3,x
	cmp #HIGH(STREAM_2)
	bne missed
	lda RAM_STACK + 2,x
	cmp #LOW(STREAM_2 - 2)
	bcc missed
	cmp #LOW(STREAM_2 + 1)
	bcs missed
	NEXT_IRQ 8, third

third:
	lda VDC_SR
	and #SR_RASTER
	beq .lost
	tsx
	lda RAM_STACK + 3,x
	cmp #HIGH(STREAM_3)
	bne .lost
	lda RAM_STACK + 2,x
	cmp #LOW(STREAM_3 - 1)
	bcc .lost
	cmp #LOW(STREAM_3 + 1)
	bcs .lost
	cmp #LOW(STREAM_3)
	beq .late
	sax
.late:
	ldx <saved_sp
	txs
	VDC R_CR, DISPLAY
	clc
	rts
.lost:
	jmp missed

CROSS	.macro
	st0 #R_BXR
	st1 #\1
	DELAY 10
	st2 #\2
	.endm

PANEL_ROW	.macro
	VDC R_BXR, 64
	VDC R_BYR, 351 + 8 * (\1)
	VCE_ADDRESS $031
	lda #$CF
	sta VCE_DL
	stz VCE_DH
	VCE_ADDRESS $031
	VDC R_MAWR, ALIAS_BASE + 64 * (\1)
	st0 #R_VWR
	st1 #LOW($FF - (ALIAS_BASE / 16 + 4 * (\1)))
	DELAY 189 - 70 - 46 - 30
	st2 #$21
	DELAY 363 - 189 - 8
	lda #$38
	sta VCE_DL
	DELAY 373 - 363 - 8
	lda #$F8
	sta VCE_DL
	DELAY 410 - 373 - 8
	lda #$01
	sta VCE_DH
	DELAY LINE + 40 - 410
	.endm

ROW_PAIR	.macro
	VDC R_BXR, 8 + ((\1) & 7)
	st0 #R_BYR
	st1 #LOW(317 - 4 * (\1))
	.if (\1) = 0
	st2 #$01
	DELAY (\2) - 70 - 5
	.else
	DELAY (\2) - 65 - 5
	.endif
	st1 #LOW(317 - 4 * (\1))
	DELAY LINE + 40 - (\2)
	VDC R_BXR, 264 + ((\1) & 7)
	DELAY LINE + 40 - 55
	.endm

EIGHT_PAIRS	.macro
	ROW_PAIR (\1), \2
	ROW_PAIR (\1) + 1, \2
	ROW_PAIR (\1) + 2, \2
	ROW_PAIR (\1) + 3, \2
	ROW_PAIR (\1) + 4, \2
	ROW_PAIR (\1) + 5, \2
	ROW_PAIR (\1) + 6, \2
	ROW_PAIR (\1) + 7, \2
	.endm

picture:
	ldy #32
	ldx #$80
	lda #LOW(64 + 251)
	jsr lock
	bcc copy
	ldy #26
	jmp scroll
copy:
	DELAY 3 * LINE + 432 - LOCK_END - 15
	VDC R_LENR, 4
	ldy #16
scroll:
	ldx #2
	lda #64 + 12
	jsr lock
	bcc rectangle
	ldy #37
	jmp hold
rectangle:
	lda #8
	sta <rows
	DELAY 4 * LINE + 71 - LOCK_END - 6
.pair:
	CROSS $08, $01
	DELAY LINE + 71 - 96
	CROSS $00, $00
	dec <rows
	beq .end
	DELAY LINE + 71 - 96 - 12
	bra .pair
.end:
	ldy #11

hold:
	ldx #1
	lda #64 + 47
	jsr lock
	bcc bar
	ldy #33
	jmp touch
bar:
	lda #16
	sta <rows
	DELAY 5 * LINE + 52 - LOCK_END - 6
.row:
	VCE_ADDRESS $080
	DELAY 165 - 68
	tia RAM_FREE, VCE_DL, 36
	dec <rows
	beq .end
	DELAY LINE + 52 - 165 - 269 - 12
	bra .row
.end:
	ldy #4

touch:
	ldx #$20
	lda #64 + 77
	jsr lock
	bcc two_hits
	ldy #16
	jmp edge
two_hits:
	VDC R_CR, DISPLAY + CR_COLLISION
	DELAY LINE + 471 - LOCK_END - 15 - 6
	lda VDC_SR
	sta <contacts
	DELAY 100
	lda VDC_SR
	sta <contacts + 1
	DELAY LINE + 2 - 120
	lda VDC_SR
	sta <contacts + 2
	DELAY 100
	lda VDC_SR
	sta <contacts + 3
	DELAY LINE - 120
	lda VDC_SR
	sta <contacts + 4
	DELAY 100
	lda VDC_SR
	sta <contacts + 5
	VDC R_CR, DISPLAY
	ldy #4

edge:
	ldx #$40
	lda #64 + 91
	jsr lock
	bcc last_pixel
	ldy #29
	jmp reload
last_pixel:
	VDC R_RCR, 64 + 100
	VDC R_CR, DISPLAY + CR_COLLISION + CR_RASTER
	DELAY LINE - LOCK_END - 30
	lda VDC_SR
	sta <tail
	DELAY 12
	lda VDC_SR
	sta <tail + 1
	VDC R_CR, DISPLAY
	ldy #15

reload:
	ldx #8
	lda #64 + 112
	jsr lock
	bcc triangle
	ldy #47
	jmp bottom
triangle:
	DELAY 4 * LINE + 40 - LOCK_END
	EIGHT_PAIRS 0, 91
	EIGHT_PAIRS 8, 89
	VDC R_BXR, 0
	VDC R_BYR, 155
	ldy #5

bottom:
	VCE_ADDRESS 0
	jsr white
	ldx #4
	lda #64 + 158
	jsr lock
	bcc panels
	ldy #58
	jmp table
panels:
	DELAY 2 * LINE + 40 - LOCK_END
	PANEL_ROW 0
	PANEL_ROW 1
	PANEL_ROW 2
	PANEL_ROW 3
	PANEL_ROW 4
	PANEL_ROW 5
	PANEL_ROW 6
	PANEL_ROW 7
	PANEL_ROW 8
	PANEL_ROW 9
	PANEL_ROW 10
	PANEL_ROW 11
	PANEL_ROW 12
	PANEL_ROW 13
	PANEL_ROW 14
	PANEL_ROW 15
	VDC R_BXR, 0
	VDC R_BYR, 183
	ldy #32

table:
	ldx #$10
	lda #LOW(64 + 213)
	jsr lock
	bcc address
	VDC R_CR, DISPLAY + CR_BLANK
	jsr wait_blank
	bra finish
address:
	DELAY 2 * LINE + 551 - LOCK_END - 15
	VDC R_DVSSR, VRAM_SATB
finish:
	DELAY 4 * LINE
	jsr report
	lda <frames
	beq .next
	dec <frames
	bne .next
	lda #2
	sta STATE
.next:
	jmp prepare
