ROM_ID		= $50
	.include "suite.asm"

SOURCE		= $5000
TARGET		= $6000
COPY_IRQ	= $02
SOURCE_DOWN	= $04
TARGET_DOWN	= $08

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

; The counter is alive during a copy. A write is kept only in a small part of each word, and the twelve writes, at intervals
; of 15 master clocks, visit twelve different places of the 16 that a word has. The last one is always kept, when 23 words are done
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
	RUN .shorter, 223, 200
	WORD_AT TARGET + 15, $A50F
	WORD_AT TARGET + 30, $A51E
	WORD_AT TARGET + 31, 0
	WORD_AT TARGET + 63, 0
	jsr frame_wait
	WORD_AT TARGET + 63, 0
	jsr prepare
	RUN .longer, 223, 200
	WORD_AT TARGET + 63, $A53F
	WORD_AT TARGET + 128, $A580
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
	lda #LOW((\1) - 1)
	sta <data
	lda #HIGH((\1) - 1)
	sta <data + 1
	TIME timed_copy, 223, 200, 55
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

	.zp
positions:	ds 1
reg:		ds 1
index:		ds 1
lost:		ds 2
split:		ds 1
phase:		ds 1
table:		ds 2

	.bss
samples:	ds 64
original:	ds 66
moved:		ds 64

	.code

test_writes:
	stz <phase
	lda #16
	sta <positions
	jsr prepare
	jsr sweep
	lda <lost
	CHECK 3
	lda <lost + 1
	CHECK 3
	lda #LOW(normal)
	sta <table
	lda #HIGH(normal)
	sta <table + 1
	lda samples + 8
	cmp #32
	beq .check
	inc <phase
	lda samples + 12
	cmp #32
	bne .check
	inc <phase
.check:
	jsr check_samples
	lda <test_failed
	beq .end
	lda #$FF
	sta <phase
.end:
	rts

test_writes3:
	lda #32
	sta <positions
	jsr prepare
	VDC R_MWR, $13
	jsr frame_wait
	jsr sweep
	lda <lost
	CHECK 11
	lda <lost + 1
	CHECK 11
	lda #LOW(wide)
	sta <table
	lda #HIGH(wide)
	sta <table + 1
	lda <phase
	bpl .check
	stz <phase
	lda samples
	cmp #32
	beq .guess
	inc <phase
	lda samples + 28
	cmp #32
	bne .guess
	inc <phase
.guess:
	jsr check_samples
	lda <test_failed
	beq .end
	lda #$FF
	sta <phase
.end:
	rts
.check:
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
	RUN redirect, 223, 200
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
	sbc #200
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
	ldx <phase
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

wide:
	db 32, 5, 5, 5, 5, 5, 5, 5,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32
	db  4, 4,32,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32, 7, 7, 7, 7, 7
	db  5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32
	db  4, 4,32,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7
	db  5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32, 7, 7, 7, 7, 7, 7, 7,32,32,32,32
	db  4, 4,32,32,32, 5, 5, 5, 5, 5, 5, 5,32,32,32,32, 6, 6, 6, 6, 6, 6, 6,32,32,32,32, 7, 7, 7, 7, 7

; The same with the low byte of LENR. A sample is the number of words of the copy, 32 if the write was lost
test_lengths:
	lda #16
	sta <positions
	jsr prepare
	stz <index
	stz <lost
	jsr reset_copy
	RUN .write, 223, 200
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
	lda <lost
	CHECK 11
	lda #LOW(lengths)
	sta <table
	lda #HIGH(lengths)
	sta <table + 1
	lda <phase
	bpl .samples
	stz <phase
	lda samples + 3
	cmp #32
	beq .samples
	inc <phase
	lda samples + 8
	cmp #32
	beq .samples
	inc <phase
.samples:
	jmp check_sixteen
.write:
	VDC R_LENR, 31
	DELAY 372
	st0 #R_LENR
	st1 #11
	DELAY 400
	rts

; The words that follow the sequence, or $FF if there is something after them
count_words:
	VDC R_MARR, TARGET
	st0 #R_VWR
	tai VDC_DL, original, 66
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
	cpx #64
	bne .count
.rest:
	stx <split
	lsr <split
.zero:
	lda original,x
	bne .bad
	inx
	cpx #66
	bne .zero
.end:
	lda <split
	rts
.bad:
	lda #$FF
	rts

lengths:
	db 32,32,32,32,21,32,32,32,32,22,22,32,32,32,23,23
	db 32,32,32,21,21,32,32,32,32,22,32,32,32,32,23,23
	db 32,32,32,21,21,32,32,32,22,22,32,32,32,32,23,32
