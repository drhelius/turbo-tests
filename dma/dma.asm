SHOW_ALIGNMENT	= 1

ROM_ID		= $50
	.include "suite.asm"

SOURCE		= $5000
TARGET		= $6000
COPY_IRQ	= $02
SOURCE_DOWN	= $04
TARGET_DOWN	= $08
COLUMN_FOUND	= 14

rom_title:
	db "VRAM DMA", 0

rom_tests:
	TEST "COPY", test_copy
	TEST "ZERO LENGTH", test_zero
	TEST "DIRECTIONS", test_directions
	TEST "OVERLAP", test_overlap
	TEST "NEXT COPY", test_next
	TEST "INTERRUPT", test_interrupt
	TEST "WAIT FOR BLANK", test_blank
	TEST "BURST MODE", test_burst
	TEST "PENDING CHANGE", test_pending
	TEST "LENR IN COPY", test_length
	TEST "LENR AFTER", test_after
	TEST "CPU ACCESS", test_cpu
	TEST "WORD TIME", test_time
	TEST "MODE 3 TIME", test_time3
	TEST "LAST SLOT", test_slot
	TEST "LAST WORD", test_last
	TEST "CANCEL", test_cancel
	TEST "LOST REQUEST", test_request
	TEST "LIVE DIRECTION", test_direction
	TEST "LOST WRITES", test_writes
	TEST "MODE 3 WRITES", test_writes3
	TEST "LENR WRITES", test_lengths
	TESTS_END

	.zp
positions:	ds 1
reg:		ds 1
index:		ds 1
lost:		ds 2
split:		ds 1
phase:		ds 1
extra:		ds 1
place:		ds 1
first:		ds 1
late:		ds 1
limit:		ds 1
table:		ds 2

	.bss
samples:	ds 64
original:	ds 130
moved:		ds 64

	.code

COPY	.macro
	VDC R_SOUR, \1
	VDC R_DESR, \2
	VDC R_LENR, (\3) - 1
	.endm

WORD_AT	.macro
	VDC R_MARR, \1
	st0 #R_VWR
	lda VDC_DL
	sta <value
	lda VDC_DH
	sta <value + 1
	CHECK_WORD \2
	.endm

prepare:
	VDC R_DCR, 0
	VDC R_MAWR, SOURCE
	st0 #R_VWR
	clx
.fill:
	stx VDC_DL
	st2 #$A5
	inx
	bne .fill
	VDC R_MAWR, TARGET
	st0 #R_VWR
.clear:
	st1 #0
	st2 #0
	inx
	bne .clear
	VDC R_SOUR, SOURCE
	VDC R_DESR, TARGET
	lda VDC_SR
	rts

test_copy:
	jsr prepare
	COPY SOURCE, TARGET + 1, 4
	jsr frame_wait
	WORD_AT TARGET + 1, $A500
	WORD_AT TARGET + 2, $A501
	WORD_AT TARGET + 3, $A502
	WORD_AT TARGET + 4, $A503
	WORD_AT TARGET, 0
	WORD_AT TARGET + 5, 0
	rts

test_zero:
	jsr prepare
	VDC R_LENR, 0
	jsr frame_wait
	WORD_AT TARGET, $A500
	WORD_AT TARGET + 1, 0
	rts

test_directions:
	jsr prepare
	VDC R_DCR, SOURCE_DOWN
	COPY SOURCE + 7, TARGET, 4
	jsr frame_wait
	WORD_AT TARGET, $A507
	WORD_AT TARGET + 3, $A504
	VDC R_DCR, TARGET_DOWN
	COPY SOURCE, TARGET + 11, 4
	jsr frame_wait
	WORD_AT TARGET + 11, $A500
	WORD_AT TARGET + 8, $A503
	VDC R_DCR, SOURCE_DOWN + TARGET_DOWN
	COPY SOURCE + 7, TARGET + 19, 4
	jsr frame_wait
	WORD_AT TARGET + 19, $A507
	WORD_AT TARGET + 16, $A504
	rts

test_overlap:
	jsr prepare
	COPY SOURCE, SOURCE + 1, 8
	jsr frame_wait
	WORD_AT SOURCE + 1, $A500
	WORD_AT SOURCE + 2, $A500
	WORD_AT SOURCE + 8, $A500
	WORD_AT SOURCE + 9, $A509
	VDC R_DCR, SOURCE_DOWN + TARGET_DOWN
	COPY SOURCE + 23, SOURCE + 24, 8
	jsr frame_wait
	WORD_AT SOURCE + 24, $A517
	WORD_AT SOURCE + 17, $A510
	WORD_AT SOURCE + 16, $A510
	rts

test_next:
	jsr prepare
	VDC R_LENR, 3
	jsr frame_wait
	WORD_AT TARGET + 3, $A503
	WORD_AT TARGET + 4, 0
	VDC R_LENR, 3
	jsr frame_wait
	WORD_AT TARGET + 4, $A504
	WORD_AT TARGET + 7, $A507
	WORD_AT TARGET + 8, 0
	rts

test_interrupt:
	jsr prepare
	jsr frame_wait
	VDC R_LENR, 3
	DELAY 200
	lda VDC_SR
	and #SR_COPY
	CHECK 0
	VDC R_DCR, COPY_IRQ
	VDC R_LENR, 3
	DELAY 200
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK IRQ_1
	lda VDC_SR
	and #SR_COPY
	CHECK SR_COPY
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK 0
	lda VDC_SR
	and #SR_COPY
	CHECK 0
	rts

test_blank:
	jsr prepare
	RUN display_copy, 100, 200
	lda <data
	CHECK 0
	WORD_AT TARGET, 0
	jsr frame_wait
	WORD_AT TARGET, $A500
	WORD_AT TARGET + 3, $A503
	rts

test_burst:
	jsr prepare
	stz <run_cr
	VDC R_CR, 0
	DELAY 62000
	DELAY 62000
	RUN display_copy, 100, 200
	WORD_AT TARGET, $A500
	WORD_AT TARGET + 3, $A503
	lda <data
	CHECK SR_COPY
	rts

display_copy:
	VDC R_DCR, COPY_IRQ
	VDC R_LENR, 3
	DELAY 200
	lda VDC_SR
	and #SR_COPY
	sta <data
	rts

test_pending:
	jsr prepare
	RUN .change, 100, 200
	jsr frame_wait
	WORD_AT TARGET, 0
	WORD_AT TARGET + 16, $A507
	WORD_AT TARGET + 19, $A504
	WORD_AT TARGET + 20, 0
	rts
.change:
	VDC R_LENR, 7
	VDC R_SOUR, SOURCE + 7
	VDC R_DESR, TARGET + 16
	VDC R_DCR, SOURCE_DOWN
	st0 #R_LENR
	st1 #3
	rts

COPY_START	.macro
	lda #LOW((\1) - 1)
	sta <data
	lda #HIGH((\1) - 1)
	sta <data + 1
	TIME timed_copy, 223, 200, 55
	.endm

; RUN with a start of 200, 205, 210 or 215, for each place of the writes
RUN_AT	.macro
	lda #LOW(\1)
	sta <run_code
	lda #HIGH(\1)
	sta <run_code + 1
	lda #\2
	sta <run_line
	stz <run_line + 1
	lda <place
	asl a
	asl a
	clc
	adc <place
	adc #200
	sta <run_cycle
	stz <run_cycle + 1
	jsr run
	.endm

; RUN of the first position of a sweep. The place 3 uses the samples of the 0, one cycle before
RUN_POSITION	.macro
	lda #200
	ldx <place
	cpx #3
	bne .start\@
	dec a
.start\@:
	sta <first
	RUN_SWEEP \1
	.endm

RUN_SWEEP	.macro
	lda #LOW(\1)
	sta <run_code
	lda #HIGH(\1)
	sta <run_code + 1
	lda #223
	sta <run_line
	stz <run_line + 1
	lda <first
	sta <run_cycle
	stz <run_cycle + 1
	jsr run
	.endm

; The counter is alive during a copy. A write is kept only in a small part of each word, and the twelve writes, at intervals
; of 15 master clocks, visit twelve different places of the 16 that a word has. The start depends on place, so the last one
; is always in the clock where the VDC writes the counter back with the first timing, which keeps it. The second timing loses it, and
; then the write before it is the one that counts, one word sooner
KEEP_LENR	.macro
	.if (\1) = 1
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	st1 #\2
	.else
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	st2 #\2
	.endif
	.endm

test_length:
	jsr prepare
	stz <phase
	stz <extra
	stz <late
	VDC R_DCR, COPY_IRQ
	COPY_START 1
	CHECK_RANGE 560, 561
	lda <value
	cmp #LOW(561)
	beq .three
	inc <phase
.three:
	COPY_START 3
	lda <phase
	bne .last
	CHECK_RANGE 571, 572
	lda <value
	cmp #LOW(572)
	beq .copy
	inc <phase
	bra .copy
.last:
	CHECK_CYCLES 571
	inc <phase
.copy:
	jsr find_place
	jsr prepare
	RUN_AT .shorter, 223
	lda #130
	sta <limit
	jsr count_words
	sta <data
	lda <place
	clc
	adc #30
	cmp <data
	bne .words
	inc <late
	dec a
.words:
	inc a
	tax
	lda <data
	jsr check_byte
	jsr frame_wait
	WORD_AT TARGET + 63, 0
	jsr prepare
	RUN .longer, 223, 200
	WORD_AT TARGET + 63, $A53F
	WORD_AT TARGET + 128, $A580
	jsr test_clock
; The alignment and the timing, beside the name
	ldx #COLUMN_FOUND
	ldy <test_row
	jsr text_at
	lda <phase
	clc
	adc #'A'
	jsr text_char
	lda <late
	clc
	adc #'1'
	jsr text_char
	lda <extra
	beq .shown
	lda #'+'
	jsr text_char
.shown:
	rts
.shorter:
	VDC R_LENR, 63
	DELAY 400
	KEEP_LENR 1, 7
	DELAY 400
	rts
.longer:
	VDC R_LENR, 63
	DELAY 400
	KEEP_LENR 2, 1
	DELAY 2000
	rts

; In some consoles the writes reach the VDC one clock later than the alignment of the interrupts predicts. A write to SOUR in the
; last cycle before the lost ones finds it, because then it is lost too. place is the alignment of the writes, from 0 to 3. The
; place 3 is the 0 one cycle later
find_place:
	lda <phase
	sta <place
	jsr prepare
	lda #R_SOUR
	sta <reg
	jsr reset_copy
	ldx <phase
	lda .cycles,x
	sta <first
	RUN_SWEEP redirect
	jsr read_split
	ldx <run_error
	bne .check
	cmp #32
	bne .check
	inc <extra
	inc <place
	tax
	jmp check_byte
.check:
	pha
	ldy <phase
	lda .words,y
	tax
	pla
	jmp check_byte
.cycles:
	db 207, 212, 201
.words:
	db 10, 11, 9

; Eight words asked for in the vertical blank. The second request is five cycles later, exactly in the clock that only one of the
; timings accepts for the same first word
test_clock:
	jsr prepare
	VDC R_DCR, COPY_IRQ
	lda #7
	sta <data
	stz <data + 1
	lda #LOW(537)
	jsr .time
	ldx #LOW(646)
	jsr .check
	lda #LOW(542)
	jsr .time
	ldx #LOW(652)
	lda <late
	beq .check
	ldx #LOW(646)
.check:
	txa
	cpx #LOW(652)
	beq .start
	clc
	adc <extra
.start:
	clc
	adc <data + 2
	ldx #HIGH(646)
	jmp check_cycles
.time:
	pha
	lda <place
	asl a
	asl a
	clc
	adc <place
	sta <data + 2
	pla
	clc
	adc <data + 2
	sta <run_cycle
	lda #HIGH(537)
	sta <run_cycle + 1
	lda #LOW(timed_copy)
	sta <run_code
	lda #HIGH(timed_copy)
	sta <run_code + 1
	lda #223
	sta <run_line
	stz <run_line + 1
	lda #LOW(55 + RUN_END)
	sta <value
	stz <value + 1
	jmp time

; The low byte alone asks for nothing. The counter is $FFFF after the last word, so then the high byte alone asks for 256 words. The
; test cannot write the low byte between both copies
test_after:
	jsr prepare
	VDC R_MAWR, SOURCE + 259
	VDC R_VWR, $1234
	VDC R_VWR, $5678
	VDC R_MAWR, TARGET + 259
	VDC R_VWR, 0
	VDC R_VWR, 0
	jsr frame_wait
	st0 #R_LENR
	st1 #$40
	DELAY 300
	WORD_AT TARGET, 0
	VDC R_LENR, 3
	DELAY 300
	WORD_AT TARGET + 4, 0
	st0 #R_LENR
	st2 #0
	DELAY 1800
	WORD_AT TARGET + 4, $A504
	WORD_AT TARGET + 259, $1234
	WORD_AT TARGET + 260, 0
	rts

test_cpu:
	jsr prepare
	jsr frame_wait
	VDC R_MAWR, TARGET + 128
	VDC R_LENR, 127
	lda VDC_SR
	sta <data
	VDC R_VWR, $1234
	lda VDC_SR
	sta <data + 1
	st1 #$78
	st2 #$56
	DELAY 100
	lda VDC_SR
	sta <data + 2
	WORD_AT TARGET + 128, $1234
	WORD_AT TARGET + 129, $5678
	WORD_AT TARGET + 127, $A57F
	lda <data
	and #SR_BUSY
	CHECK 0
	lda <data + 1
	and #SR_BUSY
	CHECK SR_BUSY
	lda <data + 2
	and #SR_BUSY
	CHECK 0
	rts

COPY_TIME	.macro
	COPY_START \1
	CHECK_CYCLES \2
	.endm

timed_copy:
	VDC R_SOUR, SOURCE
	VDC R_DESR, TARGET
	st0 #R_LENR
	lda <data
	sta VDC_DL
	lda <data + 1
	sta VDC_DH
	jmp STREAM

test_time:
	jsr prepare
	VDC R_DCR, COPY_IRQ
	COPY_TIME 2, 566
	COPY_TIME 8, 598
	COPY_TIME 32, 726
	COPY_TIME 128, 1245
	COPY_TIME 512, 3328
	rts

test_time3:
	jsr prepare
	VDC R_MWR, $13
	jsr frame_wait
	VDC R_DCR, COPY_IRQ
	COPY_TIME 1, 566
	COPY_TIME 16, 726
	COPY_TIME 64, 1245
	COPY_TIME 256, 3328
	rts

test_slot:
	jsr prepare
	RUN .copy, 261, 435
	WORD_AT TARGET, $A500
	jsr prepare
	RUN .copy, 261, 437
	WORD_AT TARGET, 0
	jsr frame_wait
	WORD_AT TARGET, 0
	rts
.copy:
	VDC R_LENR, 0
	DELAY 150
	rts

test_last:
	jsr prepare
	RUN .copy, 261, 402
	WORD_AT TARGET + 3, $A503
	WORD_AT TARGET + 4, 0
	lda <data
	and #SR_COPY
	CHECK SR_COPY
	rts
.copy:
	VDC R_DCR, COPY_IRQ
	VDC R_LENR, 3
	DELAY 150
	lda VDC_SR
	sta <data
	rts

test_cancel:
	jsr prepare
	RUN .copy, 261, 402
	WORD_AT TARGET + 3, $A503
	WORD_AT TARGET + 4, 0
	lda <data
	and #SR_COPY
	CHECK 0
	jsr frame_wait
	WORD_AT TARGET + 4, 0
	VDC R_LENR, 1
	DELAY 200
	WORD_AT TARGET + 4, $A504
	WORD_AT TARGET + 5, $A505
	WORD_AT TARGET + 6, 0
	rts
.copy:
	VDC R_DCR, COPY_IRQ
	VDC R_LENR, 4
	DELAY 150
	lda VDC_SR
	sta <data
	rts

test_request:
	jsr prepare
	RUN .copy, 261, 417
	WORD_AT TARGET + 3, $A503
	WORD_AT TARGET + 4, 0
	jsr frame_wait
	WORD_AT TARGET + 4, 0
	WORD_AT TARGET + 7, 0
	jsr prepare
	RUN .later, 261, 417
	WORD_AT TARGET + 4, 0
	jsr frame_wait
	WORD_AT TARGET + 4, $A504
	WORD_AT TARGET + 7, $A507
	WORD_AT TARGET + 8, 0
	rts
.copy:
	VDC R_LENR, 31
	DELAY 22
	VDC R_LENR, 3
	DELAY 150
	rts
.later:
	VDC R_LENR, 31
	DELAY 200
	VDC R_LENR, 3
	rts

test_direction:
	jsr prepare
	RUN .copy, 223, 200
	WORD_AT TARGET, $A500
	WORD_AT TARGET + 8, $A508
	WORD_AT TARGET + 9, $A509
	WORD_AT TARGET + 10, $A508
	WORD_AT TARGET + 15, $A503
	rts
.copy:
	VDC R_LENR, 15
	DELAY 375
	st0 #R_DCR
	st1 #SOURCE_DOWN
	DELAY 100
	rts

; The alignment and the timing come from test 10, and these tests have to agree with both
CHECK_LOST	.macro
	lda #\2
	clc
	adc <late
	tax
	lda <\1
	jsr check_byte
	.endm

test_writes:
	lda #16
	sta <positions
	jsr prepare
	jsr sweep
	CHECK_LOST lost, 3
	CHECK_LOST lost + 1, 3
	lda #LOW(normal)
	sta <table
	lda #HIGH(normal)
	sta <table + 1
	jmp check_samples

test_writes3:
	lda #32
	sta <positions
	jsr prepare
	VDC R_MWR, $13
	jsr frame_wait
	jsr sweep
	CHECK_LOST lost, 11
	CHECK_LOST lost + 1, 11
	lda #LOW(wide)
	sta <table
	lda #HIGH(wide)
	sta <table + 1
	jmp check_samples

sweep:
	stz <index
	stz <lost
	stz <lost + 1
	lda #R_SOUR
	sta <reg
	jsr .register
	lda <run_error
	bne .end
	inc <reg
.register:
	jsr reset_copy
	RUN_POSITION redirect
.sample:
	lda <run_error
	bne .end
	jsr read_split
	ldx <index
	sta samples,x
	cmp #32
	bne .next
	lda <reg
	sec
	sbc #R_SOUR
	tax
	inc <lost,x
.next:
	inc <index
	inc <run_cycle
	lda <run_cycle
	sec
	sbc <first
	cmp <positions
	beq .end
	jsr reset_copy
	jsr run
	bra .sample
.end:
	rts

reset_copy:
	VDC R_MAWR, TARGET
	jsr .clear
	VDC R_MAWR, TARGET + $80
	jsr .clear
	VDC R_SOUR, SOURCE
	VDC R_DESR, TARGET
	rts
.clear:
	st0 #R_VWR
	ldx #33
.loop:
	st1 #0
	st2 #0
	dex
	bne .loop
	rts

redirect:
	VDC R_LENR, 31
	DELAY 370
	lda <reg
	sta VDC_AR
	st1 #$80
	DELAY 400
	rts

read_split:
	VDC R_MARR, TARGET
	st0 #R_VWR
	tai VDC_DL, original, 64
	VDC R_MARR, TARGET + $80
	st0 #R_VWR
	tai VDC_DL, moved, 64
	clx
.prefix:
	txa
	lsr a
	cmp original,x
	bne .split
	lda original + 1,x
	cmp #$A5
	bne .split
	inx
	inx
	cpx #64
	bne .prefix
	lda #32
	sta <split
	cly
	bra .clear
.split:
	txa
	lsr a
	sta <split
	lda <reg
	cmp #R_DESR
	beq .destination
	lda #$80
.source:
	cmp original,x
	bne .bad
	inc a
	ldy original + 1,x
	cpy #$A5
	bne .bad
	inx
	inx
	cpx #64
	bne .source
	cly
	bra .clear
.destination:
	cly
.tail:
	lda original,x
	ora original + 1,x
	bne .bad
	txa
	lsr a
	cmp moved,y
	bne .bad
	lda moved + 1,y
	cmp #$A5
	bne .bad
	iny
	iny
	inx
	inx
	cpx #64
	bne .tail
.clear:
	cpy #64
	beq .good
	lda moved,y
	bne .bad
	iny
	bra .clear
.good:
	lda <split
	rts
.bad:
	lda #$FF
	rts

check_samples:
	lda <positions
	asl a
	bra check_table
check_sixteen:
	lda #16
check_table:
	sta <index
	lda <late
	beq .timing
	lda #3
.timing:
	ldx <place
	cpx #3
	beq .place
	clc
	adc <place
.place:
	tax
	beq .start
.advance:
	lda <table
	clc
	adc <index
	sta <table
	bcc .next
	inc <table + 1
.next:
	dex
	bne .advance
.start:
	cly
.check:
	phy
	lda [table],y
	tax
	lda samples,y
	jsr check_byte
	ply
	iny
	cpy <index
	bne .check
	rts

normal:
	db  9, 9,32,10,10,10,10,10,32,11,11,11,11,32,12,12
	db 32, 9, 9, 9, 9,32,10,10,10,10,32,11,11,11,11,11
	db  9, 9,32,10,10,10,10,32,11,11,11,11,11,32,12,12
	db  9, 9, 9, 9, 9,32,10,10,10,10,32,11,11,11,11,32
	db  9, 9,32,10,10,10,10,32,11,11,11,11,32,12,12,12
	db  9, 9, 9, 9,32,10,10,10,10,10,32,11,11,11,11,32
	db  9, 9,32,32,10,10,10,10,32,11,11,11,11,32,12,12
	db 32, 9, 9, 9, 9,32,10,10,10,10,32,32,11,11,11,11
	db  9, 9,32,10,10,10,10,32,32,11,11,11,11,32,12,12
	db 32, 9, 9, 9, 9,32,10,10,10,10,32,11,11,11,11,32
	db  9, 9,32,10,10,10,10,32,11,11,11,11,32,32,12,12
	db  9, 9, 9, 9,32,32,10,10,10,10,32,11,11,11,11,32

wide:
	db 32, 5, 5, 5, 5, 5, 5, 5,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32
	db  4, 4,32,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32, 7, 7, 7, 7, 7
	db  5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32
	db  4, 4,32,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7
	db  5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32,32
	db  4, 4,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7
	db 32, 5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32
	db  4, 4,32,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7
	db 32, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32
	db  4, 4,32,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7
	db  5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7, 7,32,32,32,32
	db  4, 4,32,32,32,32, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7

; The same with the low byte of LENR. A sample is the number of words of the copy, 32 if the write was lost
test_lengths:
	lda #16
	sta <positions
	lda #66
	sta <limit
	jsr prepare
	stz <index
	stz <lost
	jsr reset_copy
	RUN_POSITION .write
.sample:
	lda <run_error
	beq .count
	CHECK 0
	rts
.count:
	jsr count_words
	ldx <index
	sta samples,x
	cmp #32
	bne .next
	inc <lost
.next:
	inc <index
	inc <run_cycle
	lda <index
	cmp <positions
	beq .check
	jsr reset_copy
	jsr run
	bra .sample
.check:
	CHECK_LOST lost, 11
	lda #LOW(lengths)
	sta <table
	lda #HIGH(lengths)
	sta <table + 1
	jmp check_sixteen
.write:
	VDC R_LENR, 31
	DELAY 372
	st0 #R_LENR
	st1 #11
	DELAY 400
	rts

; The words that follow the sequence, or $FF if there is something after them or if they arrive at the limit, which is in bytes
count_words:
	VDC R_MARR, TARGET
	st0 #R_VWR
	tai VDC_DL, original, 130
	clx
.count:
	txa
	lsr a
	cmp original,x
	bne .rest
	lda original + 1,x
	cmp #$A5
	bne .rest
	inx
	inx
	cpx <limit
	bne .count
	bra .bad
.rest:
	stx <split
	lsr <split
.zero:
	lda original,x
	bne .bad
	inx
	cpx <limit
	bne .zero
	lda <split
	rts
.bad:
	lda #$FF
	rts

lengths:
	db 32,32,32,32,21,32,32,32,32,22,22,32,32,32,23,23
	db 32,32,32,21,21,32,32,32,32,22,32,32,32,32,23,23
	db 32,32,32,21,21,32,32,32,22,22,32,32,32,32,23,32
	db 32,32,32,32,21,32,32,32,32,22,22,32,32,32,32,23
	db 32,32,32,32,21,32,32,32,32,22,32,32,32,32,23,23
	db 32,32,32,21,21,32,32,32,32,22,32,32,32,32,23,32
