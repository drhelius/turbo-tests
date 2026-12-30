; How long the CPU waits for the VRAM. A request of the CPU waits for the next free slot of the VDC, and the next access of the
; CPU to the VRAM waits for the end of that request
;
; The slots are at fixed dots of the line, and the position of the CPU cycles in the line changes in each power-on. So the
; tests add the waits of several starts, one cycle later each time, until the positions repeat. With the usual delay the
; total is always the same
;
; After a wait, some consoles let the CPU go on some clocks later than others. The test WRITE finds that delay, that the
; ROM shows under the list and leaves in $220F, and the other tests use it to know the correct totals

SHOW_ALIGNMENT	= 1
SHOW_DELAY	= 1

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
	TEST "1 AND 2, BLANK", test_mode1_blank
	TEST "MODE 3 BLANK", test_mode3_blank
	TEST "MODE 3 BURST", test_mode3_burst
	TEST "MODE 3 ROW", test_mode3
	TEST "WHO WAITS", test_who
	TEST "PORT READS", test_ports
	TEST "SPRITE TIME", test_sprites
	TEST "HIDDEN SPRITES", test_hidden
	TEST "HIDDEN LAYERS", test_layers
	TEST "MODE CHANGE", test_change
	TEST "MODE LIMIT", test_mode_limit
	TEST "BURST LIMIT", test_burst_limit
	TEST "BUSY TIME", test_busy
	TEST "1 AND 2, 512", test_mode1_512
	TEST "512, BLANK", test_blank_512
	TESTS_END

	.zp
table:		ds 2

	.code

V		= VRAM_FREE
ROW		= 100
BLANK		= 232
ROW_CYCLE	= 200

; CHECK_CYCLES with the value for the delay of the console, from 0 to 4 clocks. If the delay is not the usual one, each access can
; have a different one, so the totals from the delay before it to the one after it are correct
CHECK_DELAY	.macro
	lda #LOW(.table\@)
	sta <table
	lda #HIGH(.table\@)
	sta <table + 1
	jsr check_delay
	bra .end\@
.table\@:
	dw \1, \2, \3, \4, \5
.end\@:
	.endm

; CHECK_RANGE of one wait. If the delay is not the usual one, it can be one cycle longer
CHECK_WAIT	.macro
	lda <near
	beq .usual\@
	CHECK_RANGE \1, (\2) + 1
	bra .end\@
.usual\@:
	CHECK_RANGE \1, \2
.end\@:
	.endm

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
	jsr delay_find
	CHECK_DELAY 20, 23, 25, 28, 31
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 8
	CHECK_DELAY 20, 23, 25, 28, 31
	rts

check_delay:
	lda <delay
	clc
	adc <near
	asl a
	tay
	lda [table],y
	sta <last
	iny
	lda [table],y
	sta <last + 1
	lda <delay
	sec
	sbc <near
	asl a
	tay
	iny
	lda [table],y
	tax
	dey
	lda [table],y
	jmp check_range

test_read:
	MODE $0010
	WAITS row_read, ROW, ROW_CYCLE, 35, 8
	CHECK_DELAY 31, 33, 36, 39, 41
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 8
	CHECK_DELAY 31, 33, 36, 39, 41
	rts

; The VDC works while the CPU does other things, so the wait is shorter
test_gap:
	MODE $0010
	WAITS .two, ROW, ROW_CYCLE, 37, 8
	CHECK_DELAY 5, 7, 8, 10, 12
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
	CHECK_DELAY 0, 1, 1, 1, 2
	rts

test_read_512:
	jsr display_512
	MODE $0010
	WAITS row_read, ROW, ROW_CYCLE, 35, 4
	CHECK_DELAY 2, 3, 5, 6, 7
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
	CHECK_DELAY 208, 219, 229, 240, 251
	WAITS row_read, ROW, ROW_CYCLE, 35, 32
	CHECK_DELAY 293, 304, 315, 325, 336
	MODE $0012
	WAITS row_write, ROW, ROW_CYCLE, 35, 32
	CHECK_DELAY 208, 219, 229, 240, 251
	WAITS row_read, ROW, ROW_CYCLE, 35, 32
	CHECK_DELAY 293, 304, 315, 325, 336
	rts

; In the blank they have the slots of the mode 0. A read takes one dot more
test_mode1_blank:
	MODE $0011
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 8
	CHECK_DELAY 20, 23, 25, 28, 31
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 8
	CHECK_DELAY 41, 44, 47, 49, 52
	MODE $0012
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 8
	CHECK_DELAY 20, 23, 25, 28, 31
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 8
	CHECK_DELAY 41, 44, 47, 49, 52
	rts

; The mode 3 has one slot every 4 dots, and only when the VDC does not read the background
test_mode3_blank:
	MODE $0013
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 16
	CHECK_DELAY 147, 152, 157, 163, 168
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 16
	CHECK_DELAY 189, 195, 200, 205, 211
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
	CHECK_DELAY 147, 152, 157, 163, 168
	rts

; In a row the wait lasts until the VDC finishes the background
test_mode3:
	MODE $0013
	WAITS row_write, ROW, ROW_CYCLE, 35, 1
	CHECK_WAIT 232, 233
	WAITS row_write, ROW, ROW_CYCLE + 100, 35, 1
	CHECK_WAIT 132, 133
	rts

; In the mode 3, after a request: which accesses wait for it
WHO	.macro
	WAITS \1, ROW, ROW_CYCLE, \2, 1
	CHECK_WAIT \3, \4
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
	WAITS .status, ROW, ROW_CYCLE, 36, 1
	CHECK_CYCLES 0
	WAITS .select, ROW, ROW_CYCLE, 35, 1
	CHECK_CYCLES 0
	WAITS .scroll, ROW, ROW_CYCLE, 45, 1
	CHECK_CYCLES 0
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
	CHECK_DELAY 20, 23, 25, 28, 31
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
	CHECK_WAIT 281, 282
	lda #12
	ldx #64
	jsr sprites_set
	MODE $0013
	WAITS sprites_write, ROW, ROW_CYCLE, 35, 1
	CHECK_WAIT 303, 304
	rts

; They take their time also when CR disables the sprites, or when they are outside the picture
test_hidden:
	lda #8
	ldx #64
	jsr sprites_set
	MODE $0013
	WAITS row_write, ROW, ROW_CYCLE, 35, 1
	CHECK_WAIT 281, 282
	lda #CR_BG + CR_SPRITES
	sta <run_cr
	lda #8
	ldx #0
	jsr sprites_set
	MODE $0013
	WAITS sprites_write, ROW, ROW_CYCLE, 35, 1
	CHECK_WAIT 281, 282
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
	CHECK_WAIT 232, 233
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

; A write in a row of the next picture. In the mode 3 it is still pending after 40 cycles, unless the frame is in burst mode.
; \1 is the row of the raster interrupt before the change, and \2 the cycle where the change ends
NEXT_PICTURE	.macro
wait\@	= (262 - (\1) + ROW) * 455 + ROW_CYCLE - (\2) - 4
	DELAY wait\@
	jmp busy_read
	.endm

busy_read:
	st0 #R_VWR
	st1 #$00
	st2 #$00
	DELAY 40
	lda VDC_SR
	and #SR_BUSY
	sta <data
	rts

; The last write to the field VM of MWR in time for the next frame ends in the cycle 98 or 99 after the raster interrupt of the row 224
MODE_AT	.macro
	MODE \1
	RUN .code\@, 223, 455 + (\3) - 10
	bra .end\@
.code\@:
	st0 #R_MWR
	st1 #\2
	NEXT_PICTURE 224, \3
.end\@:
	lda <data
	CHECK \4
	.endm

test_mode_limit:
	MODE_AT $0010, $13, 95, SR_BUSY
	MODE_AT $0010, $13, 103, $00
	MODE_AT $0013, $10, 95, $00
	MODE_AT $0013, $10, 103, SR_BUSY
	rts

; The VDC looks at the two layers in the line before VDS, 26 lines before the picture. If both are disabled, the VRAM is free in
; the complete frame, also if they are enabled later. After that moment it is late to disable them
;
; BURST_AT first CR, second CR, cycle, expected
;	The cycle is the end of the write, from the raster interrupt of the row 236
BURST_AT	.macro
	VDC R_CR, \1
	lda #\1
	sta <run_cr
	DELAY 60000
	DELAY 60000
	DELAY 60000
	RUN .code\@, 235, 455 + (\3) - 10
	bra .end\@
.code\@:
	st0 #R_CR
	st1 #\2
	DELAY 2000 - 10
	st0 #R_CR
	st1 #CR_BG
	NEXT_PICTURE 236, (\3) + 2000
.end\@:
	lda <data
	CHECK \4
	.endm

test_burst_limit:
	VDC R_MWR, $0013
	BURST_AT CR_BG, 0, 84, $00
	BURST_AT CR_BG, 0, 92, SR_BUSY
	BURST_AT 0, CR_BG, 84, SR_BUSY
	BURST_AT 0, CR_BG, 92, $00
	BURST_AT 0, CR_SPRITES, 84, SR_BUSY
	rts

; The busy flag goes off when the VDC has done the work, some clocks before the CPU can use the VRAM again. Eight starts, one
; cycle later each time, are all the positions of the slots. The status is read some cycles after the request, and the test
; counts how many times the flag is still on
;
; BUSY code, count
BUSY	.macro
	lda #LOW(\1)
	sta <run_code
	lda #HIGH(\1)
	sta <run_code + 1
	jsr busy_count
	CHECK_CYCLES \2
	.endm

BUSY_CODE	.macro
	st0 #\1
	st2 #HIGH(V)
	.if (\2) = 3
	sax
	.endif
	.if (\2) = 2
	nop
	.endif
	.if (\2) = 4
	nop
	nop
	.endif
	lda VDC_SR
	jmp busy_add
	.endm

test_busy:
	MODE $0010
	BUSY .write_0, 8
	BUSY .write_2, 2
	BUSY .write_3, 0
	BUSY .read_2, 6
	BUSY .read_3, 3
	BUSY .read_4, 0
	rts
.write_0:	BUSY_CODE R_VWR, 0
.write_2:	BUSY_CODE R_VWR, 2
.write_3:	BUSY_CODE R_VWR, 3
.read_2:	BUSY_CODE R_MARR, 2
.read_3:	BUSY_CODE R_MARR, 3
.read_4:	BUSY_CODE R_MARR, 4

busy_add:
	and #SR_BUSY
	beq .end
	inc <data
.end:
	rts

busy_count:
	stz <data
	lda #ROW
	sta <run_line
	stz <run_line + 1
	lda #ROW_CYCLE
	sta <run_cycle
	stz <run_cycle + 1
.next:
	jsr run
	inc <run_cycle
	lda <run_cycle
	cmp #ROW_CYCLE + 8
	bne .next
	lda <data
	sta <value
	stz <value + 1
	rts

; The modes 1 and 2 with dots of 2 clocks. The CPU has one slot every 8 dots here too, 16 clocks. The modes of the sprites, in the
; bits 2 and 3 of MWR, do not change this. The two last writes start one cycle apart, just before and just after a slot
test_mode1_512:
	jsr display_512
	MODE $0011
	WAITS row_write, ROW, ROW_CYCLE, 35, 16
	CHECK_DELAY 30, 35, 39, 43, 48
	WAITS row_read, ROW, ROW_CYCLE, 35, 16
	CHECK_DELAY 51, 56, 61, 67, 72
	MODE $001A
	WAITS row_write, ROW, ROW_CYCLE, 35, 16
	CHECK_DELAY 30, 35, 39, 43, 48
	WAITS row_read, ROW, ROW_CYCLE, 35, 16
	CHECK_DELAY 51, 56, 61, 67, 72
	WAITS row_write, ROW, 208, 35, 1
	CHECK_WAIT 0, 0
	WAITS row_write, ROW, 209, 35, 1
	CHECK_WAIT 4, 5
	rts

; In the blank they have the slots of the mode 0, and a read takes one dot more
test_blank_512:
	jsr display_512
	MODE $0011
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 4
	CHECK_DELAY 0, 1, 1, 1, 2
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 4
	CHECK_DELAY 5, 6, 7, 9, 10
	MODE $001A
	WAITS blank_write, BLANK, ROW_CYCLE, 35, 4
	CHECK_DELAY 0, 1, 1, 1, 2
	WAITS blank_read, BLANK, ROW_CYCLE, 35, 4
	CHECK_DELAY 5, 6, 7, 9, 10
	rts
