; Runs the list of tests, keeps the results in RAM and shows them
;
; The list is at MPR2, with TEST for each test and TESTS_END. A test uses these macros for its checks. The first check that
; fails is the one on the screen, with the value that it got and the value that it expected
;
; CHECK expected		A is the value, one byte. The screen shows $00
; CHECK_WORD expected		value has the 16 bits. The screen shows $0000
; CHECK_CYCLES expected		value has the 16 bits. The screen shows a decimal number, or NONE for $FFFF
; CHECK_RANGE first, last	The same with several correct values. The screen shows the nearest one
;
; The results in RAM, for programs:
;
; $2200 "TURBOTST"
; $2208 version of this format, 1
; $2209 state: 1 running, 2 finished
; $220A number of tests
; $220B tests that did not pass
; $220C test that is running, from 1
; $220D 1 in a SuperGrafx
; $220E the alignment of the CPU and the video: 1 A, 2 B, 3 C, 0 unknown. Only in the ROMs that show it
; $220F the delay of the CPU, only in the ROMs that show it
; $2210 8 bytes for each test: state (0 not finished, 1 pass, 2 fail, 3 no synchronization), checks, checks that failed,
;	first check that failed, value (2 bytes) and expected value (2 bytes)

RESULT_RUNNING	= 1
RESULT_FINISHED	= 2
TEST_PASS	= 1
TEST_FAIL	= 2
TEST_SYNC	= 3
TEST_ABSENT	= 4
TEST_BLOCKED	= 5
FORMAT_BYTE	= 0
FORMAT_WORD	= 1
FORMAT_CYCLES	= 2
FIRST_ROW	= 4
NAME_COLUMN	= 1
RESULT_COLUMN	= 17
TOTAL_COLUMN	= 23

	.zp
value:		ds 2
expected:	ds 2
last:		ds 2
test_pointer:	ds 2
test_code:	ds 2
test_record:	ds 2
test_row:	ds 1
test_state:	ds 1
test_checks:	ds 1
test_failed:	ds 1
test_first:	ds 1
test_got:	ds 2
test_wanted:	ds 2
test_format:	ds 1

	.code

check_byte:
	sta <value
	stz <value + 1
	txa
	clx
	ldy #FORMAT_BYTE
	bra check_one
check_word:
	ldy #FORMAT_WORD
	bra check_one
check_cycles:
	ldy #FORMAT_CYCLES
check_one:
	sta <last
	stx <last + 1
	bra check_both
check_range:
	ldy #FORMAT_CYCLES
check_both:
	sta <expected
	stx <expected + 1
	inc <test_checks
	lda <run_error
	bne .sync
	lda <value
	cmp <expected
	lda <value + 1
	sbc <expected + 1
	bcc .wrong
	lda <last
	cmp <value
	lda <last + 1
	sbc <value + 1
	bcs .end
	lda <last
	sta <expected
	lda <last + 1
	sta <expected + 1
.wrong:
	inc <test_failed
	lda <test_state
	cmp #TEST_PASS
	bne .end
	lda #TEST_FAIL
	bra .first
.sync:
	stz <run_error
	inc <test_failed
	lda <test_state
	cmp #TEST_PASS
	bne .end
	lda #TEST_SYNC
.first:
	sta <test_state
	lda <test_checks
	sta <test_first
	tii value, test_got, 2
	tii expected, test_wanted, 2
	sty <test_format
.end:
	rts

	.ifndef DISC
results_main:
	tii .signature, RAM_RESULTS, 9
	lda #RESULT_RUNNING
	sta RAM_RESULTS + 9
	lda <supergrafx
	sta RAM_RESULTS + 13
	lda #LOW(RAM_RESULTS + 16)
	sta <test_record
	lda #HIGH(RAM_RESULTS + 16)
	sta <test_record + 1
	lda #FIRST_ROW
	sta <test_row
	lda #CYAN
	sta <text_palette
	PRINT NAME_COLUMN, 1, "TURBO TESTS - "
	lda #LOW(rom_title)
	sta <text_pointer
	lda #HIGH(rom_title)
	sta <text_pointer + 1
	jsr text_string
	PRINT RESULT_COLUMN, 3, " #   GOT   EXP"
	stz <text_palette
	lda <supergrafx
	bne .supergrafx
	PRINT NAME_COLUMN, 3, "PC ENGINE"
	bra .list
.supergrafx:
	PRINT NAME_COLUMN, 3, "SUPERGRAFX"
.list:
	lda #LOW(rom_tests)
	sta <test_pointer
	lda #HIGH(rom_tests)
	sta <test_pointer + 1
.test:
	lda [test_pointer]
	sta <test_code
	ldy #1
	lda [test_pointer],y
	sta <test_code + 1
	ora <test_code
	beq .finished
	lda <test_pointer
	clc
	adc #2
	sta <test_pointer
	bcc .run
	inc <test_pointer + 1
.run:
	jsr result_run
	bra .test
.finished:
	.ifdef SHOW_ALIGNMENT
	jsr timing_show
	.endif
	jsr result_total
	lda #RESULT_FINISHED
	sta RAM_RESULTS + 9
.stop:
	bra .stop
.signature:
	db "TURBOTST", 1
	.endif

result_run:
	inc RAM_RESULTS + 10
	lda RAM_RESULTS + 10
	sta RAM_RESULTS + 12
	jsr result_name
	tya
	sec
	adc <test_pointer
	sta <test_pointer
	bcc .start
	inc <test_pointer + 1
.start:
	lda #TEST_PASS
	sta <test_state
	stz <test_checks
	stz <test_failed
	stz <test_first
	stz <test_got
	stz <test_got + 1
	stz <test_wanted
	stz <test_wanted + 1
	stz <data
	tii data, data + 1, 15
	jsr run_defaults
	jsr .call
	sei
	csh
	cld
	.ifdef DISC
	lda <run_error
	beq .answered
	cla
	clx
	jsr check_byte
.answered:
	.endif
	lda <test_checks
	bne .checked
	lda #TEST_FAIL
	sta <test_state
.checked:
	stz TIMER_CTRL
	stz IRQ_REQUEST
	.ifndef DISC
	jsr video_reset
	.endif
	cly
.copy:
	lda test_state,y
	sta [test_record],y
	iny
	cpy #8
	bne .copy
	lda <test_record
	clc
	adc #8
	sta <test_record
	bcc .show
	inc <test_record + 1
.show:
	lda <test_state
	cmp #TEST_PASS
	beq .counted
	inc RAM_RESULTS + 11
.counted:
	jsr result_show
	inc <test_row
	rts
.call:
	jmp [test_code]

result_name:
	stz <text_palette
	ldx #NAME_COLUMN
	ldy <test_row
	jsr text_at
	lda <test_pointer
	sta <text_pointer
	lda <test_pointer + 1
	sta <text_pointer + 1
	jmp text_string

result_show:
	ldx #RESULT_COLUMN
	ldy <test_row
	jsr text_at
	lda <test_state
	cmp #TEST_PASS
	bne .failed
	lda #GREEN
	sta <text_palette
	lda #LOW(.pass)
	ldx #HIGH(.pass)
	bra .text
.failed:
	ldx #RED
	stx <text_palette
	.ifdef DISC
	cmp #TEST_BLOCKED
	bne .time
	lda #LOW(.blocked)
	ldx #HIGH(.blocked)
	jsr .text
	lda <test_got
	ldx <test_got + 1
	jmp .value
.time:
	.endif
	cmp #TEST_SYNC
	bne .values
	lda #LOW(.sync)
	ldx #HIGH(.sync)
.text:
	sta <text_pointer
	stx <text_pointer + 1
	jmp text_string
.values:
	ldx <test_checks
	bne .number
	lda #LOW(.empty)
	ldx #HIGH(.empty)
	bra .text
.number:
	lda <test_first
	jsr text_decimal
	lda <test_got
	ldx <test_got + 1
	jsr .value
	lda <test_wanted
	ldx <test_wanted + 1
.value:
	sta <value
	stx <value + 1
	lda <test_format
	beq .byte
	cmp #FORMAT_WORD
	beq .word
	jsr text_space
	lda <value
	and <value + 1
	inc a
	bne .cycles
	lda #LOW(.none)
	ldx #HIGH(.none)
	bra .text
.cycles:
	jmp text_cycles
.word:
	jsr text_space
	lda #'$'
	jsr text_char
	lda <value + 1
	jsr text_hex
	bra .low
.byte:
	jsr text_space
	jsr text_space
	jsr text_space
	lda #'$'
	jsr text_char
.low:
	lda <value
	jmp text_hex
.none:
	db " NONE", 0
.pass:
	db "PASS", 0
.sync:
	.ifdef DISC
	db "TIME", 0
	.else
	db "SYNC", 0
	.endif
.empty:
	db "NO CHECKS", 0
	.ifdef DISC
.blocked:
	db "BLOCKED", 0
	.endif

result_total:
	stz <text_palette
	ldx #TOTAL_COLUMN
	ldy #26
	jsr text_at
	lda RAM_RESULTS + 10
	sec
	sbc RAM_RESULTS + 11
	jsr text_decimal
	lda #LOW(.of)
	sta <text_pointer
	lda #HIGH(.of)
	sta <text_pointer + 1
	jsr text_string
	lda RAM_RESULTS + 10
	jmp text_decimal
.of:
	db " OF ", 0
