; The two VDCs of the SuperGrafx together. They are two complete chips with the same dots, and they share only the interrupt

SUPERGRAFX_ONLY	= 1
SHOW_ALIGNMENT	= 1
SHOW_DELAY	= 1
MEASURE_DELAY	= 1

ROM_ID		= $70
	.include "suite.asm"

rom_title:
	db "TWO VDCS", 0

rom_tests:
	TEST "OWN REGISTERS", test_registers
	TEST "OWN INCREMENT", test_increment
	TEST "RASTER OF B", test_raster
	TEST "BLANK OF B", test_blank
	TEST "ONE STATUS", test_status
	TEST "TWO REQUESTS", test_requests
	TEST "SECOND ENTRY", test_entry
	TEST "OTHER HEIGHT", test_height
	TEST "WAITS OF B", test_waits
	TEST "MODE 3 IN B", test_mode3
	TEST "NO SHARED WAIT", test_alone
	TEST "BURST IN B", test_burst
	TEST "TWO COPIES", test_copies
	TEST "OWN SPRITES", test_sprites
	TEST "HIDDEN VDCS", test_hidden
	TEST "VPC NO WAIT", test_vpc
	TEST "B FIRST", test_b_first
	TEST "COLLISION OF B", test_collision
	TESTS_END

V		= VRAM_FREE
ROW		= 100
BLANK		= 232
ROW_CYCLE	= 200
COPY_IRQ	= $02

; ST0, ST1 and ST2 go to the VDC B between these two, in 8 and 6 cycles
TO_B	.macro
	lda #1
	sta VPC_SELECT
	.endm

TO_A	.macro
	stz VPC_SELECT
	.endm

WORD_FROM	.macro
	lda \1
	sta <value
	lda \1 + 1
	sta <value + 1
	CHECK_WORD \2
	.endm

SPRITE_AT	.macro
	VDC R_MAWR, VRAM_SATB + 4 * (\1)
	st0 #R_VWR
	st1 #64 + 100
	st2 #$00
	st1 #32 + 100
	st2 #$00
	st1 #LOW(V / 32)
	st2 #HIGH(V / 32)
	st1 #$80
	st2 #$00
	VDC R_DVSSR, VRAM_SATB
	.endm

; The VDC B with the same display as the VDC A, and an empty table of sprites. \1 is its MWR, and \2 its VDR
DISPLAY_B	.macro
	TO_B
	VDC R_MWR, \1
	VDC R_VDR, \2
	TO_A
	jsr display_b
	.endm

display_b:
	TO_B
	VDC R_CR, $0000
	VDC R_HSR, $0202
	VDC R_HDR, $031F
	VDC R_VSR, $1702
	VDC R_VCR, $000C
	VDC R_BXR, $0000
	VDC R_BYR, $0000
	VDC R_RCR, $0000
	VDC R_DCR, $0000
	VDC R_MAWR, VRAM_SATB
	st0 #R_VWR
	clx
.word:
	st1 #$00
	st2 #$00
	dex
	bne .word
	VDC R_DVSSR, VRAM_SATB
	VDC R_CR, CR_BG
	VDC R_MARR, V
	VDC R_MAWR, V
	TO_A
	VDC R_MAWR, V
	jsr frame_wait
	lda VDC2_SR
	rts

; A selected register, or an address, of one VDC is not the one of the other
test_registers:
	DISPLAY_B $0010, 223
	VDC R_MAWR, V
	VDC_B R_MAWR, V + $0100
	st0 #R_VWR
	lda #R_VWR
	sta VDC2_AR
	st1 #$11
	lda #$22
	sta VDC2_DL
	st2 #$A1
	lda #$B2
	sta VDC2_DH
	lda #R_BXR
	sta VDC2_AR
	st1 #$33
	st2 #$A3
	VDC R_MARR, V
	VDC_B R_MARR, V + $0100
	lda #R_VWR
	sta VDC2_AR
	st0 #R_VWR
	WORD_FROM VDC_DL, $A111
	WORD_FROM VDC2_DL, $B222
	WORD_FROM VDC_DL, $A333
	rts

; The increment of the address is 1 in the VDC A and 32 in the VDC B
test_increment:
	DISPLAY_B $0010, 223
	VDC_B R_CR, CR_BG + $0800
	jsr .fill_b
	VDC_B R_MARR, V + 32
	lda #R_VWR
	sta VDC2_AR
	WORD_FROM VDC2_DL, $5501
	VDC_B R_MARR, V + 96
	lda #R_VWR
	sta VDC2_AR
	WORD_FROM VDC2_DL, $5503
	VDC R_MAWR, V
	st0 #R_VWR
	st1 #$00
	st2 #$44
	st1 #$01
	st2 #$44
	VDC R_MARR, V + 1
	st0 #R_VWR
	WORD_FROM VDC_DL, $4401
	VDC_B R_CR, CR_BG
	rts
.fill_b:
	VDC_B R_MAWR, V
	lda #R_VWR
	sta VDC2_AR
	clx
.word:
	stx VDC2_DL
	lda #$55
	sta VDC2_DH
	inx
	cpx #4
	bne .word
	rts

; The raster interrupt of the VDC B in the row of the VDC A comes in the same cycle
RASTER_B	.macro
	TO_B
	RASTER \1
	TO_A
	.endm

raster_b:
	RASTER_B ROW + 1
	jmp STREAM

test_raster:
	DISPLAY_B $0010, 223
	TIME raster_b, ROW, 200, 34
	CHECK_CYCLES 455
	lda <run_status
	CHECK $00
	lda <run_status2
	CHECK SR_RASTER
	TIME .last, 187, 200, 34
	CHECK_CYCLES 455 * 3
	rts
.last:
	RASTER_B 190
	jmp STREAM

blank_b:
	TO_B
	st0 #R_CR
	st1 #CR_BG + CR_BLANK
	TO_A
	jmp STREAM

test_blank:
	DISPLAY_B $0010, 223
	TIME blank_b, 220, 200, 24
	CHECK_RANGE 4 * 455 + 99, 4 * 455 + 100
	lda <run_status
	CHECK $00
	lda <run_status2
	CHECK SR_BLANK
	rts

; Each status has only the events of its VDC, and a read clears only them. $1403 has the request of both
test_status:
	DISPLAY_B $0010, 223
	RUN .code, ROW, 200
	lda <data
	CHECK SR_RASTER
	lda <data + 1
	CHECK IRQ_1
	lda <data + 2
	CHECK SR_RASTER
	lda <data + 3
	CHECK $00
	lda <data + 4
	CHECK $00
	rts
.code:
	RASTER ROW + 1
	RASTER_B ROW + 1
	DELAY 455
	lda VDC_SR
	sta <data
	lda IRQ_REQUEST
	and #IRQ_1
	sta <data + 1
	lda VDC2_SR
	sta <data + 2
	lda IRQ_REQUEST
	and #IRQ_1
	sta <data + 3
	lda VDC_SR
	ora VDC2_SR
	sta <data + 4
	rts

; A request of one VDC only
test_requests:
	DISPLAY_B $0010, 223
	RUN .code_a, ROW, 200
	lda <data
	CHECK SR_RASTER
	lda <data + 1
	CHECK $00
	RUN .code_b, ROW, 200
	lda <data
	CHECK $00
	lda <data + 1
	CHECK SR_RASTER
	rts
.code_a:
	RASTER ROW + 1
	bra .read
.code_b:
	RASTER_B ROW + 1
.read:
	DELAY 455
	lda VDC_SR
	sta <data
	lda VDC2_SR
	sta <data + 1
	rts

; Both ask in the same row. A handler that reads one status is called again, and one that reads both is not
test_entry:
	DISPLAY_B $0010, 223
	lda #LOW(.one)
	sta <data + 1
	lda #HIGH(.one)
	sta <data + 2
	RUN .code, ROW, 200
	lda <data
	CHECK 2
	lda #LOW(.both)
	sta <data + 1
	lda #HIGH(.both)
	sta <data + 2
	RUN .code, ROW, 200
	lda <data
	CHECK 1
	rts
.code:
	lda <data + 1
	sta <irq1_hook
	lda <data + 2
	sta <irq1_hook + 1
	stz <data
	RASTER ROW + 1
	RASTER_B ROW + 1
	cli
	DELAY 700
	sei
	rts
.one:
	pha
	inc <data
	lda <data
	cmp #1
	bne .second
	lda VDC_SR
	pla
	rti
.second:
	cmp #2
	bne .stuck
	lda VDC2_SR
	pla
	rti
.both:
	pha
	inc <data
	lda <data
	cmp #1
	bne .stuck
	lda VDC_SR
	lda VDC2_SR
	pla
	rti
.stuck:
	lda #$07
	sta IRQ_MASK
	pla
	rti

; The VDC B has 200 rows and the VDC A 224. Each one has its own vertical blank
test_height:
	DISPLAY_B $0010, 199
	VDC_B R_VCR, $0030
	jsr frame_wait
	TIME blank_b, 196, 200, 24
	CHECK_RANGE 4 * 455 + 99, 4 * 455 + 100
	lda <run_status2
	CHECK SR_BLANK
	TIME blank_a, 220, 200, 10
	CHECK_RANGE 4 * 455 + 99, 4 * 455 + 100
	lda <run_status
	CHECK SR_BLANK
	rts

blank_a:
	st0 #R_CR
	st1 #CR_BG + CR_BLANK
	jmp STREAM

; The totals of the waits of vram.pce in a SuperGrafx, in the VDC B
write_b:
	RASTER ROW + 2
	TO_B
	st0 #R_VWR
	st2 #$00
	st1 #$00
	TO_A
	jmp STREAM

read_b:
	RASTER ROW + 2
	TO_B
	st0 #R_MARR
	st2 #HIGH(V)
	st1 #$00
	TO_A
	jmp STREAM

blank_write_b:
	RASTER BLANK + 2
	TO_B
	st0 #R_VWR
	st2 #$00
	st1 #$00
	TO_A
	jmp STREAM

test_waits:
	DISPLAY_B $0010, 223
	WAITS write_b, ROW, ROW_CYCLE, 49, 8
	CHECK_CYCLES 23
	WAITS read_b, ROW, ROW_CYCLE, 49, 8
	CHECK_CYCLES 33
	WAITS blank_write_b, BLANK, ROW_CYCLE, 49, 8
	CHECK_CYCLES 23
	rts

; The VDC B in the mode 3, and the VDC A in the mode 0
test_mode3:
	DISPLAY_B $0013, 223
	WAITS write_b, ROW, ROW_CYCLE, 49, 1
	CHECK_RANGE 224, 225
	WAITS blank_write_b, BLANK, ROW_CYCLE, 49, 16
	CHECK_CYCLES 152
	WAITS .write_a, ROW, ROW_CYCLE, 35, 8
	CHECK_CYCLES 23
	rts
.write_a:
	RASTER ROW + 2
	st0 #R_VWR
	st2 #$00
	st1 #$00
	jmp STREAM

; While one VDC has a request that cannot finish, the CPU can use the other one
test_alone:
	VDC R_MWR, $0013
	VDC R_MAWR, V
	DISPLAY_B $0010, 223
	WAITS .a_then_b, ROW, ROW_CYCLE, 44, 1
	CHECK_CYCLES 0
	VDC R_MWR, $0010
	DISPLAY_B $0013, 223
	WAITS .b_then_a, ROW, ROW_CYCLE, 44, 1
	CHECK_CYCLES 0
	RUN .busy, ROW, ROW_CYCLE
	lda <data
	CHECK $00
	lda <data + 1
	CHECK SR_BUSY
	rts
.a_then_b:
	RASTER ROW + 2
	st0 #R_VWR
	st2 #$00
	lda #R_VWR
	sta VDC2_AR
	sta VDC2_DL
	jmp STREAM
.b_then_a:
	RASTER ROW + 2
	lda #R_VWR
	sta VDC2_AR
	sta VDC2_DH
	st0 #R_VWR
	st1 #$00
	jmp STREAM
.busy:
	lda #R_VWR
	sta VDC2_AR
	sta VDC2_DH
	DELAY 40
	lda VDC_SR
	and #SR_BUSY
	sta <data
	lda VDC2_SR
	and #SR_BUSY
	sta <data + 1
	rts

; Without background and sprites in the VDC B, only its rows are like the blank. The code of TIME enables the layers of B
; again at the end, so the measure is the first one after two frames
test_burst:
	VDC R_MWR, $0013
	VDC R_MAWR, V
	DISPLAY_B $0013, 223
	VDC_B R_CR, $0000
	jsr frame_wait
	RUN .busy, ROW, ROW_CYCLE
	lda <data
	CHECK SR_BUSY
	lda <data + 1
	CHECK $00
	rts
.busy:
	st0 #R_VWR
	st2 #$00
	lda #R_VWR
	sta VDC2_AR
	sta VDC2_DH
	DELAY 40
	lda VDC_SR
	and #SR_BUSY
	sta <data
	lda VDC2_SR
	and #SR_BUSY
	sta <data + 1
	rts

; A copy inside each VRAM at the same time. They end in the same cycle as one alone, and each status has its own end
COPY	.macro
	VDC R_SOUR, V
	VDC R_DESR, V + $0400
	VDC R_LENR, 127
	.endm

test_copies:
	DISPLAY_B $0010, 223
	VDC R_DCR, COPY_IRQ
	VDC_B R_DCR, COPY_IRQ
	TIME .alone, 223, 200, 45
	CHECK_CYCLES 1245
	VDC_B R_DCR, $0000
	TIME .together, 223, 200, 104
	CHECK_CYCLES 1245
	lda <run_status
	CHECK SR_COPY
	VDC R_DCR, $0000
	VDC_B R_DCR, COPY_IRQ
	TIME .together, 223, 200, 104
	CHECK_CYCLES 1245
	lda <run_status
	CHECK $00
	lda <run_status2
	CHECK SR_COPY
	VDC R_DCR, COPY_IRQ
	TIME .together, 223, 200, 104
	CHECK_CYCLES 1245
	lda <run_status
	CHECK SR_COPY
	lda <run_status2
	CHECK SR_COPY
	rts
.alone:
	COPY
	jmp STREAM
.together:
	COPY
	TO_B
	COPY
	TO_A
	jmp STREAM

; The sprite 0 of one VDC does not touch the sprites of the other one
test_sprites:
	DISPLAY_B $0010, 223
	lda #$33
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	jsr .solid_a
	TO_B
	jsr .solid_a
	TO_A
	SPRITE_AT 0
	TO_B
	SPRITE_AT 0
	TO_A
	jsr .look
	lda <data
	CHECK $00
	lda <data + 1
	CHECK $00
	TO_B
	SPRITE_AT 1
	TO_A
	jsr .look
	lda <data
	CHECK $00
	lda <data + 1
	CHECK SR_COLLISION
	SPRITE_AT 1
	jsr .look
	lda <data
	CHECK SR_COLLISION
	lda <data + 1
	CHECK SR_COLLISION
	TO_B
	VDC R_MAWR, VRAM_SATB
	VDC R_VWR, 0
	VDC R_DVSSR, VRAM_SATB
	TO_A
	VDC R_MAWR, VRAM_SATB + 4
	VDC R_VWR, 0
	VDC R_DVSSR, VRAM_SATB
	jsr .look
	lda <data
	CHECK 0
	lda <data + 1
	CHECK 0
	lda #$11
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	rts
.solid_a:
	VDC R_MAWR, V
	st0 #R_VWR
	ldx #64
.word:
	st1 #$FF
	st2 #$FF
	dex
	bne .word
	rts
.look:
	jsr frame_wait
	VDC R_CR, CR_BG + CR_SPRITES + CR_COLLISION
	VDC_B R_CR, CR_BG + CR_SPRITES + CR_COLLISION
	lda VDC_SR
	lda VDC2_SR
	DELAY 60000
	DELAY 60000
	DELAY 60000
	lda VDC_SR
	and #SR_COLLISION
	sta <data
	lda VDC2_SR
	and #SR_COLLISION
	sta <data + 1
	VDC R_CR, CR_BG
	VDC_B R_CR, CR_BG
	rts

; The VPC does not show the VDCs, but they work as always
test_hidden:
	DISPLAY_B $0010, 223
	stz VPC_PRIORITY
	stz VPC_PRIORITY + 1
	jsr frame_wait
	TIME raster_b, ROW, 200, 34
	CHECK_CYCLES 455
	WAITS write_b, ROW, ROW_CYCLE, 49, 8
	CHECK_CYCLES 23
	TIME blank_a, 220, 200, 10
	CHECK_RANGE 4 * 455 + 99, 4 * 455 + 100
	lda #$22
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	jsr frame_wait
	TIME raster_b, ROW, 200, 34
	CHECK_CYCLES 455
	WAITS write_b, ROW, ROW_CYCLE, 49, 8
	CHECK_CYCLES 23
	lda #$11
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	rts

ASK_BOTH	.macro
	st0 #R_VWR
	st2 #$00
	lda #R_VWR
	sta VDC2_AR
	sta VDC2_DH
	.endm

; The VPC never makes the CPU wait, also while both VDCs have a request that cannot finish
test_vpc:
	VDC R_MWR, $0013
	VDC R_MAWR, V
	DISPLAY_B $0013, 223
	WAITS .read, ROW, ROW_CYCLE, 56, 1
	CHECK_CYCLES 0
	WAITS .write, ROW, ROW_CYCLE, 56, 1
	CHECK_CYCLES 0
	WAITS .width, ROW, ROW_CYCLE, 56, 1
	CHECK_CYCLES 0
	RUN .busy, ROW, ROW_CYCLE
	lda <data
	CHECK SR_BUSY
	lda <data + 1
	CHECK SR_BUSY
	rts
.read:
	RASTER ROW + 2
	ASK_BOTH
	lda VPC_PRIORITY
	lda VPC_SELECT
	jmp STREAM
.write:
	RASTER ROW + 2
	ASK_BOTH
	lda VPC_PRIORITY
	sta VPC_PRIORITY
	jmp STREAM
.width:
	RASTER ROW + 2
	ASK_BOTH
	lda VPC_WINDOW1
	sta VPC_WINDOW1
	jmp STREAM
.busy:
	RASTER ROW + 2
	ASK_BOTH
	lda VPC_PRIORITY
	lda VPC_SELECT
	lda VDC_SR
	and #SR_BUSY
	sta <data
	lda VDC2_SR
	and #SR_BUSY
	sta <data + 1
	rts

; The same as ONE STATUS in the other order. The request stays until the program has read both
test_b_first:
	DISPLAY_B $0010, 223
	RUN .code, ROW, 200
	lda <data
	CHECK SR_RASTER
	lda <data + 1
	CHECK IRQ_1
	lda <data + 2
	CHECK SR_RASTER
	lda <data + 3
	CHECK $00
	rts
.code:
	RASTER ROW + 1
	RASTER_B ROW + 1
	DELAY 455
	lda VDC2_SR
	sta <data
	lda IRQ_REQUEST
	and #IRQ_1
	sta <data + 1
	lda VDC_SR
	sta <data + 2
	lda IRQ_REQUEST
	and #IRQ_1
	sta <data + 3
	rts

; Two sprites touch at the left edge of the row 100. The interrupt comes in the same cycle in both VDCs: first with only A in the
; picture, then with only B, and then with none of them
test_collision:
	DISPLAY_B $0010, 223
	VDC R_MAWR, V
	jsr .dot
	TO_B
	VDC R_MAWR, V
	jsr .dot
	TO_A
	jsr frame_wait
	lda #CR_BG + CR_SPRITES
	sta <run_cr
	sta <run_cr2
	VDC_B R_CR, CR_BG + CR_SPRITES
	TIME .a, 99, 200, 10
	CHECK_CYCLES 588
	lda <run_status
	CHECK SR_COLLISION
	lda #$22
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	TIME .b, 99, 200, 24
	CHECK_CYCLES 588
	lda <run_status2
	CHECK SR_COLLISION
	stz VPC_PRIORITY
	stz VPC_PRIORITY + 1
	TIME .b, 99, 200, 24
	lda #$11
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	CHECK_CYCLES 588
	rts
.a:
	st0 #R_CR
	st1 #CR_BG + CR_SPRITES + CR_COLLISION
	jmp STREAM
.b:
	TO_B
	st0 #R_CR
	st1 #CR_BG + CR_SPRITES + CR_COLLISION
	TO_A
	jmp STREAM
.dot:
	st0 #R_VWR
	st1 #$00
	st2 #$80
	ldx #63
.word:
	st1 #$00
	st2 #$00
	dex
	bne .word
	VDC R_MAWR, VRAM_SATB
	st0 #R_VWR
	ldx #2
.sprite:
	st1 #64 + 100
	st2 #$00
	st1 #32
	st2 #$00
	st1 #LOW(V / 32)
	st2 #HIGH(V / 32)
	st1 #$80
	st2 #$00
	dex
	bne .sprite
	VDC R_DVSSR, VRAM_SATB
	rts
