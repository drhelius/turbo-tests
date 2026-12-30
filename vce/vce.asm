; The HuC6260: the palette, the length of the lines and the frames, and changes of the dot clock

SHOW_ALIGNMENT	= 1

ROM_ID		= $30
	.include "suite.asm"

rom_title:
	db "VCE", 0

rom_tests:
	TEST "COLORS", test_colors
	TEST "NEXT COLOR", test_next
	TEST "LAST COLOR", test_wrap
	TEST "ADDRESS BYTES", test_address
	TEST "HALF A COLOR", test_half
	TEST "BLOCK COPY", test_block
	TEST "LINE LENGTH", test_line
	TEST "262 AND 263", test_frame
	TEST "264 LINES", test_264
	TEST "NEVER 265", test_265
	TEST "FRAME DEADLINE", test_deadline
	TEST "SAME CLOCK", test_same
	TEST "FASTER DOTS", test_faster
	TEST "SLOWER DOTS", test_slower
	TEST "SPLIT COLOR", test_split
	TEST "SAME WRITES", test_writes
	TESTS_END

ROW		= 100
C		= $01C0
RAM_COLORS	= RAM_FREE
RAM_COPY	= RAM_FREE + $0400
FRAME_262	= $00
FRAME_263	= $04

; Writes a color, and the address goes to the next one
COLOR	.macro
	lda #LOW(\1)
	sta VCE_DL
	lda #HIGH(\1)
	sta VCE_DH
	.endm

; Reads a color, without the seven bits that do not exist
COLOR_IS	.macro
	lda VCE_DL
	sta <value
	lda VCE_DH
	and #$01
	sta <value + 1
	CHECK_WORD \1
	.endm

; Four colors from C
colors:
	VCE_ADDRESS C
	COLOR $0111
	COLOR $0022
	COLOR $0133
	COLOR $0044
	VCE_ADDRESS C
	rts

test_colors:
	jsr colors
	COLOR_IS $0111
	COLOR_IS $0022
	COLOR_IS $0133
	COLOR_IS $0044
	rts

; A read or a write of the high byte goes to the next color. One of the low byte does not
test_next:
	jsr colors
	lda VCE_DL
	lda VCE_DL
	lda VCE_DL
	CHECK $11
	lda VCE_DH
	lda VCE_DL
	CHECK $22
	lda VCE_DH
	lda VCE_DH
	COLOR_IS $0044
	jsr colors
	lda #$55
	sta VCE_DL
	lda #$66
	sta VCE_DL
	stz VCE_DH
	lda #1
	sta VCE_DH
	VCE_ADDRESS C
	COLOR_IS $0066
	COLOR_IS $0122
	COLOR_IS $0133
	rts

; After the color $1FF comes the color $000
test_wrap:
	VCE_ADDRESS $01FF
	COLOR $0077
	COLOR $012A
	COLOR $0088
	VCE_ADDRESS $01FF
	COLOR_IS $0077
	COLOR_IS $012A
	COLOR_IS $0088
	VCE_ADDRESS $0000
	COLOR_IS $012A
	COLOR_IS $0088
	rts

; A program can write only one byte of the address, also between the two bytes of a color. The high byte has one bit
test_address:
	jsr colors
	lda #LOW(C + 2)
	sta VCE_AL
	COLOR_IS $0133
	lda #LOW(C + 1)
	sta VCE_AL
	lda VCE_DL
	CHECK $22
	lda #LOW(C + 3)
	sta VCE_AL
	COLOR_IS $0044
	VCE_ADDRESS $00C0
	COLOR $0055
	lda #LOW(C)
	sta VCE_AL
	lda #$FF
	sta VCE_AH
	COLOR_IS $0111
	rts

; Each byte of a color changes when it is written, and the other one keeps its value
test_half:
	jsr colors
	lda #$99
	sta VCE_DL
	VCE_ADDRESS C
	COLOR_IS $0199
	VCE_ADDRESS C + 1
	lda #$01
	sta VCE_DH
	VCE_ADDRESS C + 1
	COLOR_IS $0122
	rts

; The complete palette with TIA, and back with TAI. The copy has to be equal, except for the unused bits
test_block:
	clx
.fill:
	txa
	lsr a
	eor #$5A
	sta RAM_COLORS,x
	sta RAM_COLORS + $0200,x
	eor #$80
	sta RAM_COLORS + $0100,x
	sta RAM_COLORS + $0300,x
	inx
	stz RAM_COLORS,x
	stz RAM_COLORS + $0100,x
	lda #1
	sta RAM_COLORS + $0200,x
	sta RAM_COLORS + $0300,x
	inx
	bne .fill
	VCE_ADDRESS $0000
	tia RAM_COLORS, VCE_DL, $0400
	VCE_ADDRESS $0000
	tai VCE_DL, RAM_COPY, $0400
	jsr video_palette
	stz <data
	clx
.compare:
	lda RAM_COLORS,x
	eor RAM_COPY,x
	sta <data + 1
	lda RAM_COLORS + $0100,x
	eor RAM_COPY + $0100,x
	ora <data + 1
	sta <data + 1
	lda RAM_COLORS + $0200,x
	eor RAM_COPY + $0200,x
	ora <data + 1
	sta <data + 1
	lda RAM_COLORS + $0300,x
	eor RAM_COPY + $0300,x
	ora <data + 1
	sta <data + 1
	txa
	and #$01
	beq .low
	lda <data + 1
	and #$01
	sta <data + 1
.low:
	lda <data + 1
	ora <data
	sta <data
	inx
	bne .compare
	lda <data
	CHECK $00
	rts

; A line has 455 CPU cycles with the four values of the dot clock. With the value 3 the dots move one clock from a line to the
; next one, and the interrupt with them
next_row:
	RASTER ROW + 1
	jmp STREAM

DISPLAY	.macro
	lda #\1
	sta VCE_CR
	VDC R_HSR, \2
	VDC R_HDR, \3
	jsr frame_wait
	.endm

test_line:
	TIME next_row, ROW, 200, 20
	CHECK_CYCLES 455
	DISPLAY $01, $0303, $062B
	TIME next_row, ROW, 200, 20
	CHECK_CYCLES 455
	DISPLAY $02, $0B02, $053F
	TIME next_row, ROW, 200, 20
	CHECK_CYCLES 455
	DISPLAY $03, $0B02, $053F
	TIME next_row, ROW, 200, 20
	CHECK_RANGE 454, 456
	rts

; The lines of a frame, from the row 220 to the row 10 of the next one. The code writes the control register up to three
; times, with a delay between the writes
;
; FRAME first value, second value, cycle, third value, cycle, lines
;	The cycles are the ends of the writes, from the raster interrupt of the row 230
FRAME	.macro
	lda #\1
	sta <data
	lda #\2
	sta <data + 1
	lda #\4
	sta <data + 2
	bra .run\@
.code\@:
	RASTER 10
	st0 #R_RCR
	st2 #$00
	lda <data
	sta VCE_CR
	lda <data + 1
	DELAY 455 * 10 + (\3) - 200 - 50
	sta VCE_CR
	lda <data + 2
	DELAY (\5) - (\3) - 10
	sta VCE_CR
	DELAY 6000 - (\5)
	jmp STREAM
.run\@:
	TIME .code\@, 220, 200, 455 * 10 - 200 + 6000
	CHECK_CYCLES (\6 - 210) * 455
	.endm

test_frame:
	FRAME FRAME_262, FRAME_262, 0, FRAME_262, 2000, 262
	FRAME FRAME_263, FRAME_263, 0, FRAME_263, 2000, 263
	rts

; The VCE looks at the bit at the start of the line 255. If it is 1, it looks again one line later. If it is 0 then, the frame
; has 264 lines
test_264:
	FRAME FRAME_263, FRAME_262, 300, FRAME_262, 2000, 264
; The frame after it is normal
	TIME .code, 220, 200, 18000
	CHECK_CYCLES (262 - 210) * 455
	FRAME FRAME_262, FRAME_263, 300, FRAME_263, 2000, 262
	rts
.code:
	RASTER 10
	st0 #R_RCR
	st2 #$00
	DELAY 18000 - 30
	jmp STREAM

; There is no third look
test_265:
	FRAME FRAME_263, FRAME_262, 300, FRAME_263, 700, 264
	FRAME FRAME_263, FRAME_262, 300, FRAME_263, 1100, 264
	rts

; The last write in time for a look ends in the cycle 54 or 55 after the raster interrupt of the row 230 or 231
test_deadline:
	FRAME FRAME_263, FRAME_262, 53, FRAME_262, 2000, 262
	FRAME FRAME_263, FRAME_262, 57, FRAME_262, 2000, 264
	FRAME FRAME_263, FRAME_262, 455 + 53, FRAME_262, 2000, 264
	FRAME FRAME_263, FRAME_262, 455 + 57, FRAME_262, 2000, 263
	FRAME FRAME_262, FRAME_263, 53, FRAME_263, 2000, 263
	FRAME FRAME_262, FRAME_263, 57, FRAME_263, 2000, 262
	rts

; Another dot clock during 48 cycles in the middle of a row. The VDC counts dots, so the raster interrupt of the next row
; moves by the dots that were added or lost
;
; CLOCK value, usual value
CLOCK	.macro
	lda #\1
	sta <data
	lda #\2
	sta <data + 1
	TIME clock_code, ROW, 200, 20 + 10 + 48
	.endm

clock_code:
	RASTER ROW + 1
	lda <data
	sta VCE_CR
	DELAY 38
	lda <data + 1
	sta VCE_CR
	jmp STREAM

; The same value does not move it. In the SuperGrafx, any write can move it one cycle
test_same:
	CLOCK 0, 0
	lda <supergrafx
	bne .sgx
	CHECK_CYCLES 455
	rts
.sgx:
	CHECK_RANGE 454, 456
	rts

; 144 clocks are 36 dots of 4 clocks, 48 of 3 clocks or 72 of 2 clocks
test_faster:
	CLOCK 1, 0
	CHECK_RANGE 455 - 17, 455 - 15
	CLOCK 2, 0
	CHECK_RANGE 455 - 49, 455 - 47
	CLOCK 3, 0
	CHECK_RANGE 455 - 49, 455 - 47
	DISPLAY $01, $0303, $062B
	CLOCK 2, 1
	CHECK_RANGE 455 - 25, 455 - 23
	rts

test_slower:
	DISPLAY $02, $0B02, $053F
	CLOCK 0, 2
	CHECK_RANGE 455 + 23, 455 + 25
	CLOCK 1, 2
	CHECK_RANGE 455 + 15, 455 + 17
	rts

; Each byte of a color goes to the address of its moment, so a new address between both puts them in different colors
test_split:
	jsr colors
	lda #$AA
	sta VCE_DL
	lda #LOW(C + 1)
	sta VCE_AL
	lda #$01
	sta VCE_DH
	COLOR_IS $0133
	VCE_ADDRESS C
	COLOR_IS $01AA
	COLOR_IS $0122
	rts

SAME_WRITE	.macro
	stz VCE_CR
	DELAY 8
	.endm

; CHECK_SAME PC Engine, first and last in the SuperGrafx
CHECK_SAME	.macro
	lda <supergrafx
	bne .sgx\@
	CHECK_CYCLES \1
	bra .end\@
.sgx\@:
	CHECK_RANGE \2, \3
.end\@:
	.endm

; Writes of the same value to the control register, 14 cycles apart, in the middle of a row. In the PC Engine they do nothing. In
; the SuperGrafx a write in the middle of a dot starts a new one. Between two writes there are 10 dots and a half, so after the
; first ones each write takes half a dot from the line, and three writes take 2 cycles
same_two:
	RASTER ROW + 1
	SAME_WRITE
	SAME_WRITE
	jmp STREAM

same_five:
	RASTER ROW + 1
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	jmp STREAM

same_eight:
	RASTER ROW + 1
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	SAME_WRITE
	jmp STREAM

test_writes:
	TIME same_two, ROW, 200, 20 + 2 * 14
	lda <value
	sta <data
	lda <value + 1
	sta <data + 1
	CHECK_SAME 455, 454, 455
	TIME same_five, ROW, 200, 20 + 5 * 14
	jsr .earlier
	CHECK_CONSOLE 0, 2
	TIME same_eight, ROW, 200, 20 + 8 * 14
	jsr .earlier
	CHECK_CONSOLE 0, 4
	rts
; How many cycles value is before data. If there was no interrupt, it stays as it is
.earlier:
	lda <value
	and <value + 1
	inc a
	beq .end
	lda <data
	sec
	sbc <value
	sta <value
	lda <data + 1
	sbc <value + 1
	sta <value + 1
.end:
	rts
