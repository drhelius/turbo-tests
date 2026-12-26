; Runs all the groups of tests, with a page for each one. At the end it shows the totals and the tests that did not pass, in pages that change
; by themselves
;
; The results in RAM, for programs. Each test has always the same number:
;
; $2200 "TURBOTST"
; $2208 version of this format, 1
; $2209 state: 1 running, 2 finished
; $220A number of tests that ran
; $220B tests that did not pass
; $220C test that is running, from 1
; $220D 1 in a SuperGrafx
; $2210 8 bytes for each test: state (0 did not run, 1 pass, 2 fail, 3 the hardware did not answer in time, 4 not in this console, 5 it
;	could not start, and the value is the error of the drive), checks, checks that failed, first check that failed, value (2 bytes) and expected value (2 bytes)

GROUP_SIZE	= 6
GROUP_PLAYBACK	= 2
GROUP_TRANSFER	= 3
PASS_COLUMN	= 21
FAIL_COLUMN	= 27
GROUP_ROW	= 5
LAST_ROW	= 26
PAGE_FRAMES	= 300
TEXT_BLANK	= 32

; Name, bank and number of the first test. Each bank starts with the list of the lists of its groups
GROUP	.macro
	dw \1
	db \2, \3, \4, \5
	.endm

	.zp
supergrafx:	ds 1
run_error:	ds 1
data:		ds 16
group:		ds 1
group_index:	ds 1
group_total:	ds 1
group_bad:	ds 1
group_count:	ds 1
group_pointer:	ds 2
list_left:	ds 1
list_title:	ds 1
absent:		ds 1
w_pointer:	ds 2

	.bss
formats:	ds 96

	.code

main:
	sei
	csh
	cld
	lda #$FF
	tam #0
	lda #$F8
	tam #1
	ldx #$FF
	txs
	lda #$07
	sta IRQ_MASK
	stz TIMER_CTRL
	stz IRQ_REQUEST
	stz $2000
	tii $2000, $2001, $1FFF
	lda #BANK_FIRST + BANK_LIBRARY
	tam #6
	jsr psg_silence
	jsr supergrafx_check
	jsr video_init
	tii .signature, RAM_RESULTS, 9
	lda <supergrafx
	sta RAM_RESULTS + 13
	jsr banks_check
	beq .good
	PRINT 1, 12, "THE PROGRAM IS NOT COMPLETE"
.stop:
	bra .stop
.good:
	jsr run_all
	jmp show_results
.signature:
	db "TURBOTST", 1

psg_silence:
	ldx #5
.channel:
	stx PSG_SELECT
	stz PSG_CONTROL
	dex
	bpl .channel
	stz PSG_BALANCE
	rts

; Z set if the banks have their marks
banks_check:
	ldx #7
.bank:
	txa
	ora #BANK_FIRST
	tam #2
	txa
	ora #BANK_ID
	cmp $5FFF
	bne .end
	dex
	bne .bank
.end:
	rts

; Only the SuperGrafx has a different RAM in the bank $F9. There, the VDC A is on the screen and the VDC B is quiet
supergrafx_check:
	lda #$F9
	tam #3
	stz RAM_FREE
	lda #$5A
	sta RAM_FREE + $4000
	lda RAM_FREE
	bne .end
	inc <supergrafx
	lda #$11
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	stz VPC_WINDOW1
	stz VPC_WINDOW1 + 1
	stz VPC_WINDOW2
	stz VPC_WINDOW2 + 1
	stz VPC_SELECT
	lda #R_CR
	sta VDC2_AR
	stz VDC2_DL
	stz VDC2_DH
	lda VDC2_SR
.end:
	stz RAM_FREE
	rts

; Called before each test. An ADPCM memory that does not work is only an error of its groups
run_defaults:
	stz TIMER_CTRL
	lda #$07
	sta IRQ_MASK
	jsr clock_start
	jsr unit_reset
	stz <run_error
; The groups of the ADPCM do not run after a write that did not end, and the one of the playback needs its unit
	lda <group
	beq .end
	cmp #GROUP_TRANSFER + 1
	bcs .end
	bbs0 <a_blocked, .memory
	cmp #GROUP_PLAYBACK
	bne .end
	lda <w_unit
	ora <w_unit + 1
	bne .end
	lda #LOW(unit_need)
	ldx #HIGH(unit_need)
	bra .change
.memory:
	lda #LOW(memory_need)
	ldx #HIGH(memory_need)
.change:
	sta <test_code
	stx <test_code + 1
.end:
	rts

screen_clear:
	VDC R_CR, $0000
	VDC R_MAWR, $0000
	st0 #R_VWR
	clx
	ldy #8
.word:
	st1 #LOW(TILE_FONT)
	st2 #HIGH(TILE_FONT)
	dex
	bne .word
	dey
	bne .word
	jmp video_reset

; The bank of the group, its first test and its list
group_open:
	lda <group
	asl a
	sta <group_index
	asl a
	clc
	adc <group_index
	sta <group_index
	tax
	lda groups + 2,x
	ora #BANK_FIRST
	tam #2
	lda groups + 3,x
	tay
	lda $4000,y
	sta <test_pointer
	lda $4001,y
	sta <test_pointer + 1
; The record: 8 * number + RAM_RESULTS + 16
	stz <test_record + 1
	lda groups + 4,x
	asl a
	rol <test_record + 1
	asl a
	rol <test_record + 1
	asl a
	rol <test_record + 1
	adc #LOW(RAM_RESULTS + 16)
	sta <test_record
	lda <test_record + 1
	adc #HIGH(RAM_RESULTS + 16)
	sta <test_record + 1
	lda groups + 5,x
	sta <group_count
	rts

group_title:
	jsr screen_clear
	lda #CYAN
	sta <text_palette
	PRINT NAME_COLUMN, 1, "TURBO TESTS - "
	jsr group_name
	PRINT RESULT_COLUMN, 3, " #   GOT   EXP"
	stz <text_palette
	lda <supergrafx
	bne .supergrafx
	PRINT NAME_COLUMN, 3, "PC ENGINE"
	rts
.supergrafx:
	PRINT NAME_COLUMN, 3, "SUPERGRAFX"
	rts

group_name:
	ldx <group_index
	lda groups,x
	sta <text_pointer
	lda groups + 1,x
	sta <text_pointer + 1
	jmp text_string

; At the end, a $DA stops the audio that a test could leave
run_all:
	stz RAM_RESULTS + 16
	tii RAM_RESULTS + 16, RAM_RESULTS + 17, RAM_WORK - RAM_RESULTS - 17
	lda #RESULT_RUNNING
	sta RAM_RESULTS + 9
	stz <group
.group:
	jsr group_run
	inc <group
	lda <group
	cmp #GROUPS
	bne .group
	stz <group
	jsr run_defaults
	jsr drive_stop
	jsr results_add
	lda #RESULT_FINISHED
	sta RAM_RESULTS + 9
	rts

group_run:
	jsr group_open
	jsr group_title
	ldx <group_index
	lda groups + 4,x
	sta RAM_RESULTS + 10
	lda #FIRST_ROW
	sta <test_row
	stz <absent
	jsr group_ready
.test:
	lda <group_count
	beq .end
	dec <group_count
	lda [test_pointer]
	sta <test_code
	ldy #1
	lda [test_pointer],y
	sta <test_code + 1
	lda <test_pointer
	clc
	adc #2
	sta <test_pointer
	bcc .run
	inc <test_pointer + 1
.run:
	lda <absent
	bne .skip
	jsr result_run
	lda <test_record
	pha
	sec
	sbc #8
	sta <test_record
	lda <test_record + 1
	pha
	sbc #0
	sta <test_record + 1
	jsr result_format
	lda <test_format
	sta [w_pointer]
	pla
	sta <test_record + 1
	pla
	sta <test_record
	bra .test
.skip:
	jsr result_skip
	bra .test
.end:
	jmp unit_reset

; A group sets absent if its hardware is not there. The code before the list
group_ready:
	ldx <group_index
	ldy groups + 3,x
	lda $4002,y
	sta <test_code
	lda $4003,y
	sta <test_code + 1
	jmp [test_code]

result_skip:
	inc RAM_RESULTS + 10
	jsr result_name
	tya
	sec
	adc <test_pointer
	sta <test_pointer
	bcc .record
	inc <test_pointer + 1
.record:
	lda #TEST_ABSENT
	sta [test_record]
	lda <test_record
	clc
	adc #8
	sta <test_record
	bcc .show
	inc <test_record + 1
.show:
	ldx #RESULT_COLUMN
	ldy <test_row
	jsr text_at
	lda #LOW(text_none)
	sta <text_pointer
	lda #HIGH(text_none)
	sta <text_pointer + 1
	inc <test_row
	jmp text_string

; Counts the tests of the group: group_total the ones that ran and group_bad the ones that did not pass
group_add:
	jsr group_open
	stz <group_total
	stz <group_bad
.test:
	lda <group_count
	beq .end
	dec <group_count
	lda [test_record]
	beq .next
	cmp #TEST_ABSENT
	beq .next
	inc <group_total
	cmp #TEST_PASS
	beq .next
	inc <group_bad
.next:
	lda <test_record
	clc
	adc #8
	sta <test_record
	bcc .test
	inc <test_record + 1
	bra .test
.end:
	rts

results_add:
	lda <group
	pha
	stz RAM_RESULTS + 10
	stz RAM_RESULTS + 11
	stz <group
.group:
	jsr group_add
	lda <group_total
	clc
	adc RAM_RESULTS + 10
	sta RAM_RESULTS + 10
	lda <group_bad
	clc
	adc RAM_RESULTS + 11
	sta RAM_RESULTS + 11
	inc <group
	lda <group
	cmp #GROUPS
	bne .group
	pla
	sta <group
	rts

; The totals, and the tests that did not pass
show_results:
	jsr totals_show
	lda RAM_RESULTS + 11
	bne .pages
.stop:
	bra .stop
.pages:
	jsr page_wait
	jsr failures_show
	bra show_results

page_wait:
	lda #LOW(PAGE_FRAMES)
	sta <k_delay
	lda #HIGH(PAGE_FRAMES)
	sta <k_delay + 1
.frame:
	jsr frame_wait
	lda <k_delay
	bne .low
	dec <k_delay + 1
	bmi .end
.low:
	dec <k_delay
	bra .frame
.end:
	rts

totals_show:
	jsr screen_clear
	lda #CYAN
	sta <text_palette
	PRINT NAME_COLUMN, 1, "TURBO TESTS - CD-ROM"
	PRINT PASS_COLUMN - 2, 3, "PASS"
	PRINT FAIL_COLUMN - 2, 3, "FAIL"
	stz <group
.group:
	stz <text_palette
	jsr group_add
	lda <group
	clc
	adc #GROUP_ROW
	sta <test_row
	tay
	ldx #NAME_COLUMN
	jsr text_at
	jsr group_name
	lda <group_total
	beq .empty
	sec
	sbc <group_bad
	ldx <group_bad
	jsr totals_counts
	bra .next
.empty:
	ldx #PASS_COLUMN - 2
	ldy <test_row
	jsr text_at
	lda #LOW(text_none)
	sta <text_pointer
	lda #HIGH(text_none)
	sta <text_pointer + 1
	jsr text_string
.next:
	inc <group
	lda <group
	cmp #GROUPS
	bne .group
	stz <text_palette
	PRINT NAME_COLUMN, GROUP_ROW + GROUPS + 1, "TOTAL"
	lda #GROUP_ROW + GROUPS + 1
	sta <test_row
	lda RAM_RESULTS + 10
	sec
	sbc RAM_RESULTS + 11
	ldx RAM_RESULTS + 11

; A = passed, X = failed
totals_counts:
	phx
	pha
	ldx #PASS_COLUMN
	ldy <test_row
	jsr text_at
	lda #GREEN
	sta <text_palette
	pla
	jsr text_decimal
	ldx #FAIL_COLUMN
	ldy <test_row
	jsr text_at
	plx
	txa
	beq .good
	ldy #RED
	sty <text_palette
	jmp text_decimal
.good:
	stz <text_palette
	jmp text_decimal

; The name of a group, and its tests that did not pass
failures_show:
	stz <group
	lda RAM_RESULTS + 11
	sta <list_left
	jsr failures_page
.group:
	jsr group_open
	stz <list_title
.test:
	lda <group_count
	beq .next
	dec <group_count
	lda [test_record]
	beq .skip
	cmp #TEST_PASS
	beq .skip
	cmp #TEST_ABSENT
	beq .skip
	jsr failures_line
	bra .test
.skip:
	jsr result_next
	bra .test
.next:
	inc <group
	lda <group
	cmp #GROUPS
	bne .group
	jmp page_wait

failures_page:
	jsr screen_clear
	lda #CYAN
	sta <text_palette
	PRINT NAME_COLUMN, 1, "TURBO TESTS - CD-ROM"
	PRINT RESULT_COLUMN, 3, " #   GOT   EXP"
	lda #FIRST_ROW + 1
	sta <test_row
	rts

failures_line:
	lda <list_title
	bne .row
	lda <test_row
	cmp #LAST_ROW - 1
	bcc .title
	jsr .new
.title:
	inc <list_title
	lda #CYAN
	sta <text_palette
	ldx #NAME_COLUMN
	ldy <test_row
	jsr text_at
	jsr group_name
	inc <test_row
.row:
	lda <test_row
	cmp #LAST_ROW
	bcc .show
	jsr .new
	bra .title
.show:
	cly
.copy:
	lda [test_record],y
	sta test_state,y
	iny
	cpy #8
	bne .copy
	jsr result_format
	lda [w_pointer]
	sta <test_format
	lda <test_pointer
	clc
	adc #2
	sta <test_pointer
	bcc .name
	inc <test_pointer + 1
.name:
	jsr result_name
	jsr result_show
	inc <test_row
	lda <test_pointer
	sec
	sbc #2
	sta <test_pointer
	bcs .end
	dec <test_pointer + 1
.end:
	jmp result_next
.new:
	jsr page_wait
	jmp failures_page

; The place in RAM of the format of the values of test_record: one byte for each test
result_format:
	lda <test_record + 1
	sec
	sbc #HIGH(RAM_RESULTS)
	sta <w_pointer + 1
	lda <test_record
	lsr <w_pointer + 1
	ror a
	lsr <w_pointer + 1
	ror a
	lsr <w_pointer + 1
	ror a
	clc
	adc #LOW(formats)
	sta <w_pointer
	lda #HIGH(formats)
	adc #0
	sta <w_pointer + 1
	rts

; The next test in the list of the group and in the records
result_next:
	ldy #1
.name:
	iny
	lda [test_pointer],y
	bne .name
	tya
	sec
	adc <test_pointer
	sta <test_pointer
	bcc .record
	inc <test_pointer + 1
.record:
	lda <test_record
	clc
	adc #8
	sta <test_record
	bcc .end
	inc <test_record + 1
.end:
	rts

text_none:
	db "NONE", 0

; Name, bank, place of its list in the bank, number of the first test and tests
groups:
	GROUP name_registers, 1, 0, 0, 5
	GROUP name_memory, 2, 0, 5, 9
	GROUP name_playback, 3, 0, 14, 10
	GROUP name_transfer, 5, 0, 24, 4
	GROUP name_commands, 1, 4, 28, 6
	GROUP name_data, 5, 4, 34, 6
	GROUP name_audio, 6, 0, 40, 7
	GROUP name_sound, 6, 4, 47, 8
	GROUP name_card, 7, 0, 55, 7
groups_end:
GROUPS		= (groups_end - groups) / GROUP_SIZE
name_registers:	db "REGISTERS", 0
name_memory:	db "ADPCM MEMORY", 0
name_playback:	db "ADPCM PLAYBACK", 0
name_transfer:	db "ADPCM TRANSFER", 0
name_commands:	db "COMMANDS", 0
name_data:	db "DATA", 0
name_audio:	db "CD AUDIO", 0
name_sound:	db "SOUND, SUBCODE", 0
name_card:	db "ARCADE CARD", 0
