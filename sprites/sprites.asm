SHOW_ALIGNMENT	= 1

ROM_ID		= $60
	.include "suite.asm"

SHAPE		= $4000
DOT		= $4200
WIDE_DOT	= $4280
TWO_DOTS	= $4300
PLANE2		= $4380
CLEAR_CELL	= $43C0
BOTH		= CR_BG + CR_SPRITES
CONTACT		= BOTH + CR_COLLISION
EVENTS		= CONTACT + CR_OVERFLOW
WIDE		= $0100
FLIP_X		= $0800
FLIP_Y		= $8000
TALL		= $2000
ROW		= 64

rom_title:
	db "SPRITES", 0

rom_tests:
	TEST "COLLISION", test_collision
	TEST "SPRITE ZERO", test_zero
	TEST "ENABLE", test_enable
	TEST "16X16", test_small
	TEST "16X32 AND 16X64", test_tall
	TEST "32X16 AND 32X32", test_wide
	TEST "32X64", test_large
	TEST "HORIZONTAL FLIP", test_x
	TEST "VERTICAL FLIP", test_y
	TEST "BOTH FLIPS", test_xy
	TEST "PLANES", test_planes
	TEST "CELL LIMIT", test_limit
	TEST "HALF SPRITE", test_half
	TEST "272 PIXELS", test_272
	TEST "SLOW ACCESS", test_slow
	TEST "OVERFLOW TIME", test_overflow
	TEST "COLLISION TIME", test_time
	TEST "PIXEL STEPS", test_steps
	TEST "TWO CONTACTS", test_two
	TEST "ENABLE LIMITS", test_deadline
	TEST "PATTERN BITS", test_bits
	TEST "CLIPPING", test_clipping
	TESTS_END

	.zp
point:		ds 1
point_x:	ds 1
point_y:	ds 1
flip_x_mask:	ds 1
flip_y_mask:	ds 1
count:		ds 1
width_flag:	ds 1
pixel:		ds 1
alignment:	ds 1

	.code

SPRITE	.macro
	VDC R_MAWR, VRAM_SATB + 4 * (\1)
	st0 #R_VWR
	st1 #LOW((\3) + 64)
	st2 #HIGH((\3) + 64)
	st1 #LOW((\2) + 32)
	st2 #HIGH((\2) + 32)
	st1 #LOW((\4) / 32)
	st2 #HIGH((\4) / 32)
	st1 #LOW(\5)
	st2 #HIGH(\5)
	.endm

MARK	.macro
	VDC R_MAWR, \1
	VDC R_VWR, \2
	.endm

prepare:
	VDC R_MAWR, SHAPE
	st0 #R_VWR
	ldy #4
	clx
.clear:
	st1 #0
	st2 #0
	dex
	bne .clear
	dey
	bne .clear
	MARK DOT, $8000
	MARK WIDE_DOT, $8000
	MARK WIDE_DOT + 64, $8000
	MARK TWO_DOTS, $8000
	MARK TWO_DOTS + 64, $0001
	MARK PLANE2 + 32, $8000
	rts

load_sprites:
	VDC R_DVSSR, VRAM_SATB
	jmp frame_wait

flags:
	jsr load_sprites
	VDC R_CR, EVENTS
read_flags:
	lda VDC_SR
	DELAY 64000
	DELAY 55500
	lda VDC_SR
	and #SR_COLLISION + SR_OVERFLOW
	rts

FLAGS_AT	.macro
	jsr flags
	CHECK \1
	.endm

test_collision:
	jsr prepare
	SPRITE 0, 64, ROW, DOT, $80
	SPRITE 1, 64, ROW, DOT, $80
	FLAGS_AT SR_COLLISION
	SPRITE 1, 65, ROW, DOT, $80
	FLAGS_AT 0
	SPRITE 1, 64, ROW + 1, DOT, $80
	FLAGS_AT 0
	SPRITE 1, 64, ROW, CLEAR_CELL, $80
	FLAGS_AT 0
	SPRITE 0, 64, ROW, DOT, 0
	SPRITE 1, 64, ROW, DOT, 0
	FLAGS_AT SR_COLLISION
	rts

test_zero:
	jsr prepare
	SPRITE 1, 48, ROW, DOT, $80
	SPRITE 63, 48, ROW, DOT, $80
	FLAGS_AT 0
	SPRITE 1, 64, ROW, DOT, $80
	SPRITE 0, 48, ROW, DOT, $80
	FLAGS_AT SR_COLLISION
	rts

test_enable:
	jsr prepare
	SPRITE 0, 64, ROW, DOT, $80
	SPRITE 1, 64, ROW, DOT, $80
	jsr load_sprites
	VDC R_CR, BOTH
	jsr read_flags
	CHECK 0
	jsr frame_wait
	VDC R_CR, CR_BG + CR_COLLISION
	jsr read_flags
	CHECK 0
	jsr frame_wait
	VDC R_CR, CR_SPRITES + CR_COLLISION
	jsr read_flags
	CHECK SR_COLLISION
	rts

shape_init:
	jsr prepare
	MARK SHAPE + 0 * 64 + 2, $4000
	MARK SHAPE + 1 * 64 + 4, $1000
	MARK SHAPE + 2 * 64 + 6, $0400
	MARK SHAPE + 3 * 64 + 8, $0100
	MARK SHAPE + 4 * 64 + 10, $0040
	MARK SHAPE + 5 * 64 + 12, $0010
	MARK SHAPE + 6 * 64 + 14, $0004
	MARK SHAPE + 7 * 64 + 1, $0001
	SPRITE 1, 48, 48, DOT, $80
	rts

PROBE	.macro
	lda #\1
	sta <point_x
	lda #\2
	sta <point_y
	jsr probe
	CHECK \3
	.endm

probe:
	VDC R_MAWR, VRAM_SATB + 4
	st0 #R_VWR
	lda <point_y
	clc
	adc #48 + 64
	sta VDC_DL
	st2 #0
	lda <point_x
	clc
	adc #48 + 32
	sta VDC_DL
	st2 #0
	jmp flags

test_small:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE, 0
	PROBE 1, 2, 1
	PROBE 19, 4, 0
	PROBE 5, 22, 0
	SPRITE 0, 48, 48, SHAPE, FLIP_X + FLIP_Y
	PROBE 14, 13, 1
	PROBE 1, 2, 0
	rts

test_tall:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE, $1000
	PROBE 1, 2, 1
	PROBE 5, 22, 1
	PROBE 3, 20, 0
	PROBE 9, 42, 0
	SPRITE 0, 48, 48, SHAPE, TALL
	PROBE 9, 42, 1
	PROBE 13, 62, 1
	PROBE 27, 44, 0
	rts

test_wide:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE, WIDE
	PROBE 1, 2, 1
	PROBE 19, 4, 1
	PROBE 23, 24, 0
	SPRITE 0, 48, 48, SHAPE, WIDE + $1000
	PROBE 5, 22, 1
	PROBE 23, 24, 1
	PROBE 9, 42, 0
	rts

test_large:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE, WIDE + TALL
	cla
	clx
	jmp scan

test_x:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE, WIDE + TALL + FLIP_X
	lda #31
	clx
	jmp scan

test_y:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE, WIDE + TALL + FLIP_Y
	cla
	ldx #63
	jmp scan

test_xy:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE, WIDE + TALL + FLIP_X + FLIP_Y
	lda #31
	ldx #63
scan:
	sta <flip_x_mask
	stx <flip_y_mask
	stz <point
.next:
	ldx <point
	lda .x,x
	eor <flip_x_mask
	sta <point_x
	lda .y,x
	eor <flip_y_mask
	sta <point_y
	jsr probe
	CHECK SR_COLLISION
	inc <point_x
	jsr probe
	CHECK 0
	dec <point_x
	inc <point_y
	jsr probe
	CHECK 0
	inc <point
	lda <point
	cmp #8
	bne .next
	rts
.x:
	db 1, 19, 5, 23, 9, 27, 13, 31
.y:
	db 2, 4, 22, 24, 42, 44, 62, 49

test_planes:
	jsr prepare
	SPRITE 0, 64, ROW, DOT, $80
	SPRITE 1, 64, ROW, PLANE2, $80
	FLAGS_AT SR_COLLISION
	VDC R_MWR, $14
	FLAGS_AT 0
	MARK VRAM_SATB + 6, PLANE2 / 32 + 1
	FLAGS_AT SR_COLLISION
	MARK VRAM_SATB + 6, PLANE2 / 32
	VDC R_MWR, $1C
	FLAGS_AT SR_COLLISION
	rts

CELLS	.macro
	lda #\1
	ldx #\2
	jsr build_row
	FLAGS_AT \3
	.endm

build_row:
	sta <count
	stx <width_flag
	VDC R_MAWR, VRAM_SATB
	st0 #R_VWR
	cly
.next:
	cpy <count
	bcs .empty
	st1 #ROW + 64
	st2 #0
	tya
	beq .hit
	inc a
	cmp <count
	beq .hit
	st1 #0
	bra .x
.hit:
	st1 #96
	bra .x
.empty:
	st1 #0
	st2 #0
	st1 #0
.x:
	st2 #0
	st1 #LOW(WIDE_DOT / 32)
	st2 #HIGH(WIDE_DOT / 32)
	st1 #$80
	lda <width_flag
	sta VDC_DH
	iny
	cpy #64
	bne .next
	rts

test_limit:
	jsr prepare
	CELLS 16, 0, 1
	CELLS 17, 0, 2
	CELLS 8, 1, 1
	CELLS 9, 1, 2
	jsr frame_wait
	VDC R_CR, CONTACT
	jsr read_flags
	CHECK 0
	rts

test_half:
	jsr prepare
	lda #16
	clx
	jsr build_row
	MARK VRAM_SATB + 63, WIDE + $80
	FLAGS_AT SR_COLLISION + SR_OVERFLOW
	MARK VRAM_SATB + 1, 112
	FLAGS_AT SR_OVERFLOW
	MARK VRAM_SATB + 4 * 14, 0
	FLAGS_AT SR_COLLISION
	rts

test_272:
	jsr prepare
	VDC R_HDR, $0321
	CELLS 12, 0, 1
	CELLS 13, 0, 2
	CELLS 16, 0, 2
	VDC R_MWR, $18
	CELLS 6, 0, 1
	CELLS 7, 0, 2
	VDC R_MWR, $1C
	CELLS 3, 0, 1
	CELLS 4, 0, 2
	rts

test_slow:
	jsr prepare
	VDC R_MWR, $14
	CELLS 16, 0, 1
	CELLS 17, 0, 2
	VDC R_MWR, $18
	CELLS 8, 0, 1
	CELLS 9, 0, 2
	VDC R_MWR, $1C
	CELLS 4, 0, 1
	CELLS 5, 0, 2
	rts

test_overflow:
	jsr prepare
	lda #17
	clx
	jsr build_row
	jsr load_sprites
	lda #BOTH + CR_OVERFLOW
	sta <run_cr
	TIME stream_start, ROW - 1, 200, 0
	CHECK_CYCLES 558
	lda <run_status
	CHECK SR_OVERFLOW
	lda #1
	sta VCE_CR
	VDC R_HSR, $0303
	VDC R_HDR, $062B
	jsr frame_wait
	TIME stream_start, ROW - 1, 200, 0
	CHECK_CYCLES 550
	lda #2
	sta VCE_CR
	VDC R_HSR, $0B02
	VDC R_HDR, $053F
	jsr frame_wait
	TIME stream_start, ROW - 1, 200, 0
	CHECK_RANGE 563, 564
	rts

stream_start:
	jmp STREAM

pair:
	SPRITE 0, 0, ROW, DOT, $80
	SPRITE 1, 0, ROW, DOT, $80
	lda #CONTACT
	sta <run_cr
	rts

PLACE	.macro
	MARK VRAM_SATB + 1, 32 + (\1)
	MARK VRAM_SATB + 5, 32 + (\1)
	jsr load_sprites
	TIME stream_start, ROW - 1, 200, 0
	.endm

test_time:
	jsr prepare
	jsr pair
	PLACE 0
	CHECK_CYCLES 588
	lda <run_status
	CHECK SR_COLLISION
	PLACE 255
	CHECK_CYCLES 928
	lda #1
	sta VCE_CR
	VDC R_HSR, $0303
	VDC R_HDR, $062B
	PLACE 1
	CHECK_RANGE 573, 574
	PLACE 351
	CHECK_RANGE 923, 924
	lda #2
	sta VCE_CR
	VDC R_HSR, $0B02
	VDC R_HDR, $053F
	PLACE 1
	CHECK_CYCLES 579
	PLACE 511
	CHECK_CYCLES 919
	rts

test_steps:
	jsr prepare
	jsr pair
	lda #63
	sta <pixel
	stz <alignment
.next:
	VDC R_MAWR, VRAM_SATB + 1
	st0 #R_VWR
	lda <pixel
	clc
	adc #32
	sta VDC_DL
	st2 #0
	VDC R_MAWR, VRAM_SATB + 5
	st0 #R_VWR
	sta VDC_DL
	st2 #0
	jsr load_sprites
	TIME stream_start, ROW - 1, 200, 0
	lda <pixel
	cmp #64
	bne .third
	lda <value
	cmp #LOW(674)
	beq .check
	lda #16
	sta <alignment
	bra .check
.third:
	cmp #65
	bne .check
	lda <alignment
	beq .check
	lda <value
	cmp #LOW(674)
	bne .check
	lda #32
	sta <alignment
.check:
	lda <pixel
	sec
	sbc #63
	clc
	adc <alignment
	tax
	lda .offsets,x
	clc
	adc #LOW(672)
	ldx #HIGH(672)
	jsr check_cycles
	inc <pixel
	lda <pixel
	cmp #79
	beq .end
	jmp .next
.end:
	rts
.offsets:
	db 0, 2, 3, 4, 6, 7, 8, 10, 11, 12, 14, 15, 16, 18, 19, 20
	db 0, 1, 3, 4, 5, 7, 8,  9, 11, 12, 13, 15, 16, 17, 19, 20
	db 0, 1, 2, 4, 5, 6, 8,  9, 10, 12, 13, 14, 16, 17, 18, 20

CONTACTS	.macro
	RUN read_contacts, ROW - 1, 455 + (\1) - 6
	lda <data
	CHECK \2
	lda <data + 1
	CHECK \3
	.endm

test_two:
	jsr prepare
	SPRITE 0, 59, ROW, TWO_DOTS, WIDE
	SPRITE 1, 59, ROW, DOT, $80
	SPRITE 2, 90, ROW, DOT, $80
	jsr load_sprites
	lda #CONTACT
	sta <run_cr
	CONTACTS 225, 1, 1
	CONTACTS 251, 1, 1
	CONTACTS 253, 1, 0
	CONTACTS 254, 1, 0
	MARK VRAM_SATB + 4, 0
	jsr load_sprites
	CONTACTS 253, 0, 1
	rts

read_contacts:
	lda VDC_SR
	sta <data
	DELAY 100
	lda VDC_SR
	sta <data + 1
	rts

GATE	.macro
	RUN enable_contact, ROW - 1, 455 + (\1) - 10
	lda <data
	CHECK \2
	.endm

; LAYER first CR, second CR, cycle, expected
;	The change ends in that cycle after the raster interrupt of the row, and the end of the row has the first value again
LAYER	.macro
	lda #\1
	sta <run_cr
	lda #\2
	sta <data + 1
	RUN change_layer, ROW - 1, 455 + (\3) - 15
	lda <data
	CHECK \4
	.endm

test_deadline:
	jsr prepare
	SPRITE 0, 90, ROW, DOT, $80
	SPRITE 1, 90, ROW, DOT, $80
	jsr load_sprites
	lda #BOTH
	sta <run_cr
	GATE 200, SR_COLLISION
	GATE 252, SR_COLLISION
	GATE 253, 0
; The bit SB acts at the start of the background of the row, in the cycles 88 and 89
	LAYER CR_BG + CR_COLLISION, CONTACT, 86, SR_COLLISION
	LAYER CR_BG + CR_COLLISION, CONTACT, 91, 0
	LAYER CONTACT, CR_BG + CR_COLLISION, 86, 0
	LAYER CONTACT, CR_BG + CR_COLLISION, 91, SR_COLLISION
; The enable of the overflow acts in its event, in the cycles 102 and 103
	lda #17
	clx
	jsr build_row
	jsr load_sprites
	LAYER BOTH, BOTH + CR_OVERFLOW, 100, SR_OVERFLOW
	LAYER BOTH, BOTH + CR_OVERFLOW, 105, 0
	rts

change_layer:
	st0 #R_CR
	lda <data + 1
	sta VDC_DL
	DELAY 250
	lda VDC_SR
	sta <data
	rts

enable_contact:
	st0 #R_CR
	st1 #CONTACT
	DELAY 100
	lda VDC_SR
	sta <data
	rts

; A large sprite ignores the low bits of the pattern number, and the heights 2 and 3 are the same
test_bits:
	jsr shape_init
	SPRITE 0, 48, 48, SHAPE + 64, WIDE
	PROBE 1, 2, 1
	PROBE 19, 4, 1
	SPRITE 0, 48, 48, SHAPE + 128, $1000
	PROBE 1, 2, 1
	PROBE 5, 22, 1
	SPRITE 0, 48, 48, SHAPE + 64 * 7, WIDE + TALL
	PROBE 1, 2, 1
	PROBE 31, 49, 1
	SPRITE 0, 48, 48, SHAPE, WIDE + $3000
	PROBE 13, 62, 1
	rts

; A sprite can be partly outside the picture. The last pixel of the pattern is alone in its corner
CORNER		= $4400

EDGE	.macro
	SPRITE 0, \1, \2, \3, $80
	SPRITE 1, \1, \2, \3, $80
	FLAGS_AT \4
	.endm

test_clipping:
	jsr prepare
	VDC R_MAWR, CORNER
	st0 #R_VWR
	ldx #64
.clear:
	st1 #0
	st2 #0
	dex
	bne .clear
	MARK CORNER + 15, $0001
	EDGE -15, ROW, CORNER, 1
	EDGE -16, ROW, CORNER, 0
	EDGE 255, ROW, DOT, 1
	EDGE 256, ROW, DOT, 0
	EDGE 100, -15, CORNER, 1
	EDGE 100, -16, CORNER, 0
	EDGE 100, 223, DOT, 1
	EDGE 100, 224, DOT, 0
	rts
