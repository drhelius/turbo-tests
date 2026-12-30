SHOW_ALIGNMENT	= 1

ROM_ID		= $58
	.include "suite.asm"

SAT_LIST		= $4000
EMPTY		= $4100
PIXEL		= $5000
SAT_IRQ		= $01
COPY_IRQ	= $02
REPEAT_SAT	= $10
SHOW		= CR_BG + CR_SPRITES + CR_COLLISION

rom_title:
	db "SATB", 0

rom_tests:
	TEST "MANUAL", test_manual
	TEST "DVSSR BYTES", test_bytes
	TEST "ONE SHOT", test_once
	TEST "AUTOMATIC", test_auto
	TEST "LAST ENTRY", test_last
	TEST "INTERRUPT", test_irq
	TEST "CPU ACCESS", test_cpu
	TEST "TIME 256", test_time
	TEST "TIME 352", test_352
	TEST "TIME 512", test_512
	TEST "MODE 3", test_mode
	TEST "REQUEST LIMIT", test_request
	TEST "ADDRESS LIMIT", test_address
	TEST "TABLE LIMIT", test_table
	TEST "TABLE FIRST", test_order
	TEST "BOTH PENDING", test_both
	TEST "PREEMPT COPY", test_preempt
	TEST "END ENABLE", test_end
	TESTS_END

prepare:
	VDC R_MAWR, SAT_LIST
	st0 #R_VWR
	ldx #2
	cly
.clear:
	st1 #0
	st2 #0
	dey
	bne .clear
	dex
	bne .clear
	VDC R_MAWR, PIXEL
	st0 #R_VWR
	st1 #0
	st2 #$80
	ldx #63
.zero:
	st1 #0
	st2 #0
	dex
	bne .zero
	cla
	jsr sprite
	lda #1
sprite:
	asl a
	asl a
	st0 #R_MAWR
	sta VDC_DL
	st2 #HIGH(SAT_LIST)
	st0 #R_VWR
	st1 #64 + 32
	st2 #0
	st1 #32 + 64
	st2 #0
	st1 #LOW(PIXEL / 32)
	st2 #HIGH(PIXEL / 32)
	st1 #$80
	st2 #0
	rts

see_pair:
	jsr frame_wait
	bra read_pair
next_pair:
	VDC R_CR, CR_BG + CR_BLANK
	lda VDC_SR
	clx
	ldy #40
.wait:
	lda VDC_SR
	and #SR_BLANK
	bne read_pair
	dex
	bne .wait
	dey
	bne .wait
	lda #RUN_TIMEOUT
	sta <run_error
	rts
read_pair:
	VDC R_CR, SHOW
	lda VDC_SR
	DELAY 46000
	lda VDC_SR
	and #SR_COLLISION
	rts

test_manual:
	jsr prepare
	VDC R_DVSSR, SAT_LIST
	jsr see_pair
	CHECK SR_COLLISION
	VDC R_DVSSR, EMPTY
	jsr see_pair
	CHECK 0
	rts

test_bytes:
	jsr prepare
	VDC R_DVSSR, SAT_LIST + 4
	jsr frame_wait
	st0 #R_DVSSR
	st1 #LOW(SAT_LIST)
	jsr see_pair
	CHECK 0
	st0 #R_DVSSR
	st2 #HIGH(SAT_LIST)
	jsr see_pair
	CHECK SR_COLLISION
	st0 #R_DVSSR
	st1 #4
	jsr see_pair
	CHECK SR_COLLISION
	st0 #R_DVSSR
	st2 #HIGH(SAT_LIST)
	jsr see_pair
	CHECK 0
	rts

test_once:
	jsr prepare
	VDC R_DVSSR, SAT_LIST
	jsr see_pair
	CHECK SR_COLLISION
	VDC R_MAWR, SAT_LIST
	VDC R_VWR, 0
	jsr see_pair
	CHECK SR_COLLISION
	VDC R_DVSSR, SAT_LIST
	jsr see_pair
	CHECK 0
	rts

test_auto:
	jsr prepare
	VDC R_DCR, REPEAT_SAT
	VDC R_DVSSR, SAT_LIST
	jsr next_pair
	CHECK SR_COLLISION
	VDC R_MAWR, SAT_LIST
	VDC R_VWR, 0
	jsr next_pair
	CHECK 0
	VDC R_MAWR, SAT_LIST
	VDC R_VWR, 96
	jsr next_pair
	CHECK SR_COLLISION
	rts

test_last:
	jsr prepare
	VDC R_MAWR, SAT_LIST + 4
	VDC R_VWR, 0
	VDC R_DVSSR, SAT_LIST
	jsr see_pair
	CHECK 0
	lda #63
	jsr sprite
	VDC R_DVSSR, SAT_LIST
	jsr see_pair
	CHECK SR_COLLISION
	VDC R_MAWR, SAT_LIST + 255
	VDC R_VWR, $0880
	VDC R_DVSSR, SAT_LIST
	jsr see_pair
	CHECK 0
	rts

one_frame:
	DELAY 62000
	DELAY 62000
	rts

test_irq:
	jsr frame_wait
	VDC R_DVSSR, VRAM_SATB
	jsr one_frame
	lda VDC_SR
	and #SR_SATB
	CHECK 0
	VDC R_DCR, SAT_IRQ
	VDC R_DVSSR, VRAM_SATB
	jsr one_frame
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK IRQ_1
	lda VDC_SR
	CHECK SR_SATB
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK 0
	lda VDC_SR
	CHECK 0
	jsr one_frame
	lda VDC_SR
	CHECK 0
	rts

test_cpu:
	VDC R_MAWR, $6000
	VDC R_VWR, 0
	VDC R_MAWR, $6000
	RUN .code, 223, 200
	lda <data
	CHECK 0
	lda <data + 1
	CHECK SR_BUSY
	lda <data + 2
	CHECK 0
	VDC R_MARR, $6000
	st0 #R_VWR
	lda VDC_DL
	sta <value
	lda VDC_DH
	sta <value + 1
	CHECK_WORD $ABCD
	rts
.code:
	VDC R_DVSSR, VRAM_SATB
	DELAY 500
	lda VDC_SR
	sta <data
	VDC R_VWR, $ABCD
	lda VDC_SR
	sta <data + 1
	DELAY 1400
	lda VDC_SR
	sta <data + 2
	rts

SAT_TIME	.macro
	VDC R_DCR, SAT_IRQ
	TIME request, 223, 200, 15
	CHECK_RANGE \1, \2
	lda <run_status
	CHECK SR_SATB
	.endm

request:
	VDC R_DVSSR, VRAM_SATB
	jmp STREAM

test_time:
	SAT_TIME 1941, 1942
	VDC R_DCR, REPEAT_SAT
	TIME .auto, 223, 200, 15
	CHECK_RANGE 1941, 1942
	rts
.auto:
	VDC R_DCR, REPEAT_SAT + SAT_IRQ
	jmp STREAM

width_352:
	lda #1
	sta VCE_CR
	VDC R_HSR, $0303
	VDC R_HDR, $062B
	jmp frame_wait

width_512:
	lda #2
	sta VCE_CR
	VDC R_HSR, $0B02
	VDC R_HDR, $053F
	jmp frame_wait

test_352:
	jsr width_352
	SAT_TIME 1586, 1586
	rts

test_512:
	jsr width_512
	SAT_TIME 1246, 1247
	rts

test_mode:
	VDC R_MWR, $13
	jsr frame_wait
	SAT_TIME 3328, 3329
	jsr width_352
	SAT_TIME 2624, 2624
	jsr width_512
	SAT_TIME 1932, 1933
	rts

REQUEST_AT	.macro
	RUN late_request, 223, (\1) - 15
	lda <data
	CHECK \2
	.endm

test_request:
	VDC R_DCR, SAT_IRQ
	REQUEST_AT 500, SR_SATB
	REQUEST_AT 545, SR_SATB
	REQUEST_AT 547, 0
	jsr one_frame
	lda VDC_SR
	CHECK SR_SATB
	REQUEST_AT 600, 0
	rts

late_request:
	VDC R_DVSSR, VRAM_SATB
	DELAY 1800
	lda VDC_SR
	sta <data
	rts

ADDRESS_AT	.macro
	VDC R_DVSSR, SAT_LIST
	VDC R_DCR, REPEAT_SAT
	RUN change_list, 223, (\1) - 15
	lda <data
	CHECK \2
	.endm

test_address:
	jsr prepare
	ADDRESS_AT 500, 0
	ADDRESS_AT 555, 0
	ADDRESS_AT 557, SR_COLLISION
	ADDRESS_AT 600, SR_COLLISION
	rts

change_list:
	VDC R_DVSSR, EMPTY
	jmp observe_pair

TABLE_AT	.macro
	jsr prepare
	lda #\1
	jsr sprite
	.if (\1) > 1
	VDC R_MAWR, SAT_LIST + 4
	VDC R_VWR, 0
	.endif
	VDC R_DVSSR, SAT_LIST
	VDC R_DCR, REPEAT_SAT
	VDC R_MAWR, SAT_LIST + 4 * (\1)
	RUN change_y, 223, (\2) - 15
	lda <data
	CHECK \3
	.endm

test_table:
	TABLE_AT 0, 547, 0
	TABLE_AT 0, 549, SR_COLLISION
	TABLE_AT 31, 547, 0
	TABLE_AT 31, 549, SR_COLLISION
	TABLE_AT 63, 547, 0
	TABLE_AT 63, 549, SR_COLLISION
	rts

change_y:
	VDC R_VWR, 0
observe_pair:
	jsr read_pair
	sta <data
	rts

test_order:
	jsr prepare
	RUN .both, 223, 200
	lda <data
	CHECK SR_COLLISION
	VDC R_MARR, SAT_LIST
	st0 #R_VWR
	lda VDC_DL
	CHECK 0
	jsr next_pair
	CHECK 0
	rts
.both:
	VDC R_DCR, REPEAT_SAT
	VDC R_DVSSR, SAT_LIST
	VDC R_SOUR, EMPTY
	VDC R_DESR, SAT_LIST
	VDC R_LENR, 0
	jmp observe_pair

test_both:
	VDC R_DCR, REPEAT_SAT
	TIME .sat, 223, 200, 64
	CHECK_RANGE 1941, 1942
	lda <run_status
	CHECK SR_SATB
	TIME .copy, 223, 200, 64
	CHECK_RANGE 2032, 2033
	lda <run_status
	CHECK SR_COPY
	rts
.sat:
	VDC R_DCR, REPEAT_SAT + SAT_IRQ
	bra .start
.copy:
	VDC R_DCR, REPEAT_SAT + COPY_IRQ
	jmp .start
.start:
	VDC R_SOUR, VRAM_SATB
	VDC R_DESR, $6000
	VDC R_LENR, 15
	jmp STREAM

test_preempt:
	stz <run_cr
	VDC R_CR, 0
	jsr one_frame
	VDC R_MAWR, $60FF
	VDC R_VWR, 0
	VDC R_MAWR, $5000
	st0 #R_VWR
	clx
.fill:
	stx VDC_DL
	st2 #$A5
	inx
	bne .fill
	RUN .code, 223, 200
	lda <data
	CHECK SR_SATB
	lda <data + 1
	CHECK SR_COPY
	VDC R_MARR, $60FF
	st0 #R_VWR
	lda VDC_DL
	sta <value
	lda VDC_DH
	sta <value + 1
	CHECK_WORD $A5FF
	rts
.code:
	VDC R_DCR, REPEAT_SAT + SAT_IRQ + COPY_IRQ
	VDC R_SOUR, $5000
	VDC R_DESR, $6000
	VDC R_LENR, 255
	DELAY 1800
	lda VDC_SR
	sta <data
	DELAY 1100
	lda VDC_SR
	sta <data + 1
	rts

; The bits of DCR that enable the interrupts act at the end of the transfer, and not when the program asks for it. The end of a
; copy of 32 words is in the cycle 726 after the raster interrupt of the row 223, and the one of the table in the cycle 1941
;
; END_AT first DCR, second DCR, request, cycle, expected
;	The request runs from the cycle 200 and takes 45 cycles, and the second DCR is written at that cycle
END_AT	.macro
	RUN .code\@, 223, 200
	bra .end\@
.code\@:
	\3
	st0 #R_DCR
	st1 #\1
	DELAY (\4) - 200 - 45 - 10 - 5
	st1 #\2
	DELAY 100
	lda VDC_SR
	sta <data
	rts
.end\@:
	lda <data
	CHECK \5
	.endm

COPY_REQUEST	.macro
	VDC R_SOUR, SAT_LIST
	VDC R_DESR, EMPTY + $0100
	VDC R_LENR, 31
	.endm

SAT_REQUEST	.macro
	VDC R_DVSSR, SAT_LIST
	DELAY 30
	.endm

test_end:
	jsr prepare
	END_AT 0, COPY_IRQ, COPY_REQUEST, 706, SR_COPY
	END_AT 0, COPY_IRQ, COPY_REQUEST, 746, 0
	END_AT COPY_IRQ, 0, COPY_REQUEST, 706, 0
	END_AT COPY_IRQ, 0, COPY_REQUEST, 746, SR_COPY
	END_AT 0, SAT_IRQ, SAT_REQUEST, 1920, SR_SATB
	END_AT 0, SAT_IRQ, SAT_REQUEST, 1960, 0
	END_AT SAT_IRQ, 0, SAT_REQUEST, 1920, 0
	END_AT SAT_IRQ, 0, SAT_REQUEST, 1960, SR_SATB
	rts
