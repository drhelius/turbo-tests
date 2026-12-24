; How long the CPU waits for the VRAM. A request of the CPU waits for the next free slot of the VDC, and the next access of the
; CPU to the VRAM waits for the end of that request
;
; The slots are at fixed dots of the line, and the position of the CPU cycles in the line changes in each power-on. So the
; tests add the waits of several starts, one cycle later each time, until the positions repeat. The total is always the same

ROM_ID		= $48
	.include "suite.asm"

rom_title:
	db "VRAM WAITS", 0

rom_tests:
	TEST "ONE WRITE", test_one
	TEST "WRITE", test_write
	TEST "READ", test_read
	TEST "WORK BETWEEN", test_gap
	TEST "WRITE, 512 PIX.", test_write_512
	TEST "READ, 512 PIX.", test_read_512
	TEST "MODES 1 AND 2", test_mode1
	TEST "MODE 1 BLANK", test_mode1_blank
	TEST "MODE 3 BLANK", test_mode3_blank
	TEST "MODE 3 BURST", test_mode3_burst
	TEST "MODE 3 ROW", test_mode3
	TEST "WHO WAITS", test_who
	TEST "PORT READS", test_ports
	TEST "SPRITE TIME", test_sprites
	TEST "HIDDEN SPRITES", test_hidden
	TEST "HIDDEN LAYERS", test_layers
	TEST "MODE CHANGE", test_change
	TESTS_END

V		= VRAM_FREE
ROW		= 100
BLANK		= 232
ROW_CYCLE	= 200

MODE	.macro
	VDC R_MWR, \1
	VDC R_MARR, V
	VDC R_MAWR, V
	jsr frame_wait
	.endm

; The first access does not wait, also in the worst place
test_one:
	MODE $0010
	WAITS row_one, ROW, ROW_CYCLE, 30, 4
	CHECK_CYCLES 0
	MODE $0013
	WAITS row_one, ROW, ROW_CYCLE, 30, 4
	CHECK_CYCLES 0
	rts

row_one:
	RASTER ROW + 2
	st0 #R_VWR
	st2 #$00
	jmp STREAM

; A write to VWR, and the low byte of the next word
WRITE_ROW	.macro
	st0 #R_RCR
	st1 #64 + ROW + 2
	st0 #R_CR
	st1 #CR_RASTER + \1
	st0 #R_VWR
	st2 #$00
	st1 #$00
	jmp STREAM
	.endm

row_write:
	WRITE_ROW CR_BG

sprites_write:
	WRITE_ROW CR_BG + CR_SPRITES

burst_write:
	WRITE_ROW 0

blank_write:
	RASTER BLANK + 2
	st0 #R_VWR
	st2 #$00
	st1 #$00
	jmp STREAM

; A write to MARR, that reads a word, and another write to MARR
row_read:
	RASTER ROW + 2
	st0 #R_MARR
	st2 #HIGH(V)
	st1 #$00
	jmp STREAM

blank_read:
	RASTER BLANK + 2
	st0 #R_MARR
	st2 #HIGH(V)
	st1 #$00
	jmp STREAM

test_write:
	MODE $0010
	WAITS row_write, ROW, ROW_CYCLE, 35, 8
	CHECK_CONSOLE 20, 23
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 8
	CHECK_CONSOLE 20, 23
	rts

test_read:
	MODE $0010
	WAITS row_read, ROW, ROW_CYCLE, 35, 8
	CHECK_CONSOLE 31, 33
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 8
	CHECK_CONSOLE 31, 33
	rts

; The VDC works while the CPU does other things, so the wait is shorter
test_gap:
	MODE $0010
	WAITS .two, ROW, ROW_CYCLE, 37, 8
	CHECK_CONSOLE 5, 7
	WAITS .four, ROW, ROW_CYCLE, 39, 8
	CHECK_CYCLES 0
	rts
.two:
	RASTER ROW + 2
	st0 #R_VWR
	st2 #$00
	nop
	st1 #$00
	jmp STREAM
.four:
	RASTER ROW + 2
	st0 #R_VWR
	st2 #$00
	nop
	nop
	st1 #$00
	jmp STREAM

; With dots of 2 clocks the slots come faster
test_write_512:
	jsr display_512
	MODE $0010
	WAITS row_write, ROW, ROW_CYCLE, 35, 4
	CHECK_CONSOLE 0, 1
	rts

test_read_512:
	jsr display_512
	MODE $0010
	WAITS row_read, ROW, ROW_CYCLE, 35, 4
	CHECK_CONSOLE 2, 3
	rts

display_512:
	lda #$02
	sta VCE_CR
	VDC R_HSR, $0B05
	VDC R_HDR, $033F
	rts

; In the modes 1 and 2, the CPU has one slot every 8 dots while the VDC reads the background
test_mode1:
	MODE $0011
	WAITS row_write, ROW, ROW_CYCLE, 35, 32
	CHECK_CONSOLE 208, 219
	WAITS row_read, ROW, ROW_CYCLE, 35, 32
	CHECK_CONSOLE 293, 304
	MODE $0012
	WAITS row_write, ROW, ROW_CYCLE, 35, 32
	CHECK_CONSOLE 208, 219
	rts

; In the blank they have the slots of the mode 0. A read takes one dot more
test_mode1_blank:
	MODE $0011
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 8
	CHECK_CONSOLE 20, 23
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 8
	CHECK_CONSOLE 41, 44
	rts

; The mode 3 has one slot every 4 dots, and only when the VDC does not read the background
test_mode3_blank:
	MODE $0013
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 16
	CHECK_CONSOLE 147, 152
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 16
	CHECK_CONSOLE 189, 195
	rts

; Without background and sprites in the complete frame, the rows are like the blank
test_mode3_burst:
	MODE $0013
	stz <run_cr
	VDC R_CR, $0000
	DELAY 60000
	DELAY 60000
	DELAY 60000
	WAITS burst_write, ROW, ROW_CYCLE, 35, 16
	CHECK_CONSOLE 147, 152
	rts

; In a row the wait lasts until the VDC finishes the background
test_mode3:
	MODE $0013
	WAITS row_write, ROW, ROW_CYCLE, 35, 1
	CHECK_RANGE 232, 233
	WAITS row_write, ROW, ROW_CYCLE + 100, 35, 1
	CHECK_RANGE 132, 133
	rts

; In the mode 3, after a request: which accesses wait for it
WHO	.macro
	WAITS \1, ROW, ROW_CYCLE, \2, 1
	CHECK_RANGE \3, \4
	.endm

REQUEST	.macro
	RASTER ROW + 2
	st0 #R_VWR
	st2 #$00
	.endm

test_who:
	MODE $0013
	WHO .mawr_low, 40, 227, 228
	WHO .mawr_high, 40, 227, 228
	WHO .marr_low, 40, 227, 228
	WHO .vwr_high, 35, 232, 233
	WHO .read_low, 36, 231, 232
	WHO .read_high, 36, 231, 232
	WHO .status, 36, 0, 0
	WHO .select, 35, 0, 0
	WHO .scroll, 45, 0, 0
	rts
.mawr_low:
	REQUEST
	st0 #R_MAWR
	st1 #$00
	jmp STREAM
.mawr_high:
	REQUEST
	st0 #R_MAWR
	st2 #HIGH(V)
	jmp STREAM
.marr_low:
	REQUEST
	st0 #R_MARR
	st1 #$00
	jmp STREAM
.vwr_high:
	REQUEST
	st2 #$00
	jmp STREAM
.read_low:
	REQUEST
	lda VDC_DL
	jmp STREAM
.read_high:
	REQUEST
	lda VDC_DH
	jmp STREAM
.status:
	REQUEST
	lda VDC_SR
	jmp STREAM
.select:
	REQUEST
	st0 #R_BXR
	jmp STREAM
.scroll:
	REQUEST
	st0 #R_BXR
	st1 #$00
	st2 #$00
	jmp STREAM

; The read of the high byte asks for the next word, and the next read waits for it. With another register selected there is no
; request and no wait
test_ports:
	MODE $0010
	WAITS .reads, ROW, ROW_CYCLE, 37, 8
	CHECK_CONSOLE 20, 23
	WAITS .other, ROW, ROW_CYCLE, 37, 8
	CHECK_CYCLES 0
	MODE $0013
	WAITS .marr, ROW, ROW_CYCLE, 41, 1
	CHECK_CYCLES 0
	rts
.reads:
	RASTER ROW + 2
	st0 #R_VWR
	lda VDC_DH
	lda VDC_DL
	jmp STREAM
.other:
	RASTER ROW + 2
	st0 #R_BXR
	lda VDC_DH
	lda VDC_DL
	jmp STREAM
.marr:
	RASTER ROW + 2
	st0 #R_MARR
	st1 #$00
	st2 #HIGH(V)
	lda VDC_DL
	jmp STREAM

; The VDC reads the sprites of the next row just after the background, 4 dots for each cell of 16 pixels
test_sprites:
	lda #CR_BG + CR_SPRITES
	sta <run_cr
	lda #8
	ldx #64
	jsr sprites_set
	MODE $0013
	WAITS sprites_write, ROW, ROW_CYCLE, 35, 1
	CHECK_RANGE 281, 282
	lda #12
	ldx #64
	jsr sprites_set
	MODE $0013
	WAITS sprites_write, ROW, ROW_CYCLE, 35, 1
	CHECK_RANGE 303, 304
	rts

; They take their time also when CR disables the sprites, or when they are outside the picture
test_hidden:
	lda #8
	ldx #64
	jsr sprites_set
	MODE $0013
	WAITS row_write, ROW, ROW_CYCLE, 35, 1
	CHECK_RANGE 281, 282
	lda #CR_BG + CR_SPRITES
	sta <run_cr
	lda #8
	ldx #0
	jsr sprites_set
	MODE $0013
	WAITS sprites_write, ROW, ROW_CYCLE, 35, 1
	CHECK_RANGE 281, 282
	rts

; A = number of sprites of 16x16 in the row of the test, X = horizontal position
sprites_set:
	sta <data
	VDC R_MAWR, VRAM_SATB
	st0 #R_VWR
	ldy #64
.sprite:
	lda #LOW(ROW + 64 - 7)
	dec <data
	bpl .visible
	cla
.visible:
	sta VDC_DL
	stz VDC_DH
	stx VDC_DL
	stz VDC_DH
	st1 #LOW(V / 32)
	st2 #HIGH(V / 32)
	st1 #$80
	st2 #$00
	dey
	bne .sprite
	VDC R_DVSSR, VRAM_SATB
	rts

; The VDC decides before the picture if it reserves the time of the background. When a program hides both layers in the
; middle of the picture, the CPU waits the same
test_layers:
	MODE $0013
	WAITS .hide, ROW - 2, ROW_CYCLE, 35, 1
	CHECK_RANGE 232, 233
	rts
.hide:
	st0 #R_CR
	st1 #$00
	DELAY 2 * 455 - 10
	WRITE_ROW 0

; The VDC takes the mode for the next frame when the vertical blank starts. A change in the picture waits until then. In the
; mode 3 a write in a row is still pending after 100 cycles, and in the mode 0 it is not
test_change:
	MODE $0010
	RUN .change, ROW - 2, ROW_CYCLE
	lda <data
	CHECK $00
	RUN .write, ROW, ROW_CYCLE
	lda <data
	CHECK SR_BUSY
	rts
.change:
	st0 #R_MWR
	st1 #$13
	DELAY 2 * 455 - 10
.write:
	st0 #R_VWR
	st1 #$00
	st2 #$00
	DELAY 100
	lda VDC_SR
	and #SR_BUSY
	sta <data
	rts
