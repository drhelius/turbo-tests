; When the CPU takes an interrupt, what it saves, and the instructions that change the masks and the requests

ROM_ID		= $20
	.include "suite.asm"

rom_title:
	db "INTERRUPTS", 0

rom_tests:
	TEST "ENTRY", test_entry
	TEST "ENTRY CYCLES", test_cycles
	TEST "PRIORITY", test_priority
	TEST "MASK", test_mask
	TEST "VDC REQUEST", test_vdc
	TEST "LEVEL", test_level
	TEST "AFTER CLI", test_cli
	TEST "AFTER PLP", test_plp
	TEST "AFTER RTI", test_rti
	TEST "AFTER $1402", test_after_mask
	TEST "BRK FIRST", test_brk
	TEST "DECISION", test_decision
	TEST "VIDEO DECISION", test_video
	TEST "BLOCK DECISION", test_block
	TEST "SLOW DECISION", test_slow
	TEST "SEI RACE", test_sei
	TEST "MASK RACE", test_mask_race
	TEST "ACK RACE", test_ack_race
	TEST "STATUS RACE", test_status_race
	TEST "VRAM WAIT", test_wait
	TEST "TWO ACCESSES", test_two
	TEST "SLOW STATUS", test_slow_status
	TESTS_END

MEMORY		= RAM_FREE
CPU_B		= $10
CPU_D		= $08
CPU_I		= $04
CPU_C		= $01

	.zp
irq_count:	ds 1
irq_x:		ds 1
irq_p:		ds 1
irq_address:	ds 2
irq_order:	ds 2

	.code

HOOK	.macro
	lda #LOW(\2)
	sta <\1
	lda #HIGH(\2)
	sta <\1 + 1
	.endm

; A timer request that stays pending, with the timer stopped and the interrupts disabled in the CPU
timer_request:
	sei
	stz TIMER_CTRL
	stz TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	DELAY 1100
	stz TIMER_CTRL
	stz <irq_count
	stz <irq_x
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	HOOK timer_hook, timer_note
	clx
	rts

; Counts the interrupt, and keeps X and the stacked status and address
timer_note:
	stz IRQ_REQUEST
	IRQ_LIMIT
	inc <irq_count
	stx <irq_x
	pla
	sta <irq_p
	pla
	sta <irq_address
	pla
	sta <irq_address + 1
	pha
	lda <irq_address
	pha
	lda <irq_p
	pha
	rti

; The stack has the address of the next instruction, and the status without B. The handler starts with I set and D clear
test_entry:
	jsr timer_request
	HOOK timer_hook, .handler
	sed
	sec
	cli
	nop
.next:
	sei
	php
	cld
	pla
	and #CPU_D + CPU_C
	sta <data + 1
	lda <irq_address
	CHECK LOW(.next)
	lda <irq_address + 1
	CHECK HIGH(.next)
	lda <irq_p
	and #CPU_B + CPU_D + CPU_I + CPU_C
	CHECK CPU_D + CPU_C
	lda <data
	and #CPU_D + CPU_I
	CHECK CPU_I
	lda <data + 1
	CHECK CPU_D + CPU_C
	rts
.handler:
	php
	pla
	sta <data
	jmp timer_note

; The CPU needs 8 cycles to go to the handler. A vertical blank gives a request that stays, and the handler disables it
test_cycles:
	jsr blank_request
	MEASURE
	lda #LOW(.handler)
	sta <irq1_hook
	lda #HIGH(.handler)
	sta <irq1_hook + 1
	lda #IRQ_2
	sta IRQ_MASK
	cli
	nop
	sei
	CYCLES 4 * 3 + 2 + 5 + 2 + 2 + (8 + 7 + 2 + 5 + 7) + 2
	lda VDC_SR
	rts
.handler:
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	rti

; A request of the VDC that stays pending until a read of its status
blank_request:
	sei
	VDC R_CR, CR_BG + CR_BLANK
	lda VDC_SR
	DELAY 60000
	DELAY 60000
	rts

; With both requests pending, the timer goes first
test_priority:
	jsr blank_request
	jsr timer_request
	HOOK timer_hook, .timer
	HOOK irq1_hook, .vdc
	lda #IRQ_2
	sta IRQ_MASK
	stz <irq_order
	stz <irq_order + 1
	cli
	nop
	nop
	sei
	lda <irq_count
	CHECK 2
	lda <irq_order
	CHECK IRQ_TIMER
	lda <irq_order + 1
	CHECK IRQ_1
	rts
.timer:
	stz IRQ_REQUEST
	lda #IRQ_TIMER
	bra .note
.vdc:
	lda VDC_SR
	lda #IRQ_1
.note:
	ldx <irq_count
	cpx #2
	bcc .record
	lda #$07
	sta IRQ_MASK
	bra .count
.record:
	sta <irq_order,x
.count:
	inc <irq_count
	rti

; $1402 disables a source. The request waits and is visible in $1403
test_mask:
	jsr timer_request
	lda #$07
	sta IRQ_MASK
	cli
	nop
	nop
	lda <irq_count
	CHECK 0
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	nop
	nop
	sei
	lda <irq_count
	CHECK 1
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK $00
	rts

; $1403 shows the request of the VDC. A write to $1403 does not clear it, and a read of the status does. A write to CR that
; disables the source does not clear a request that already came
test_vdc:
	jsr blank_request
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK IRQ_1
	stz IRQ_REQUEST
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK IRQ_1
	st0 #R_CR
	st1 #CR_BG
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK IRQ_1
	lda VDC_SR
	and #SR_BLANK
	CHECK SR_BLANK
	lda IRQ_REQUEST
	and #IRQ_1
	CHECK $00
	lda VDC_SR
	and #SR_BLANK
	CHECK $00
	rts

; The input of the VDC is a level. If the handler does not read the status, the interrupt comes again after RTI, before any
; other instruction
test_level:
	jsr blank_request
	HOOK irq1_hook, .handler
	lda #IRQ_2 + IRQ_TIMER
	sta IRQ_MASK
	stz <irq_count
	clx
	cli
	inx
	inx
	inx
	sei
	lda <irq_count
	CHECK 3
	lda <irq_x
	CHECK 1
	rts
.handler:
	inc <irq_count
	stx <irq_x
	lda <irq_count
	cmp #3
	bcc .end
	bne .stuck
	lda VDC_SR
	rti
.stuck:
	lda #$07
	sta IRQ_MASK
.end:
	rti

; With a request pending, exactly one more instruction runs after CLI, also if it is SEI
test_cli:
	jsr timer_request
	cli
	inx
	inx
	inx
	sei
	lda <irq_x
	CHECK 1
	jsr timer_request
	cli
	sei
	inx
	inx
	lda <irq_count
	CHECK 1
	lda <irq_x
	CHECK 0
	lda <irq_p
	and #CPU_I
	CHECK CPU_I
	rts

; The same after a PLP that clears I. A PLP that sets I is like SEI
test_plp:
	jsr timer_request
	cla
	pha
	plp
	inx
	inx
	inx
	sei
	lda <irq_x
	CHECK 1
	jsr timer_request
	cla
	pha
	plp
	sei
	inx
	inx
	lda <irq_count
	CHECK 1
	lda <irq_x
	CHECK 0
	jsr timer_request
	lda #CPU_I
	pha
	cli
	plp
	inx
	inx
	lda <irq_count
	CHECK 1
	lda <irq_x
	CHECK 0
	lda <irq_p
	and #CPU_I
	CHECK CPU_I
	rts

; After an RTI that clears I, no instruction runs before the interrupt
test_rti:
	jsr timer_request
	lda #HIGH(.after)
	pha
	lda #LOW(.after)
	pha
	cla
	pha
	rti
.after:
	inx
	inx
	inx
	sei
	lda <irq_count
	CHECK 1
	lda <irq_x
	CHECK 0
	rts

; A write to $1402 that enables a pending request lets one more instruction run, also if it is SEI
test_after_mask:
	jsr timer_request
	lda #$07
	sta IRQ_MASK
	lda #IRQ_1 + IRQ_2
	cli
	nop
	sta IRQ_MASK
	inx
	inx
	inx
	sei
	lda <irq_x
	CHECK 1
	jsr timer_request
	lda #$07
	sta IRQ_MASK
	lda #IRQ_1 + IRQ_2
	cli
	nop
	sta IRQ_MASK
	sei
	inx
	inx
	lda <irq_count
	CHECK 1
	lda <irq_x
	CHECK 0
	rts

; BRK sets I at once. A request that is pending waits until its RTI
test_brk:
	jsr timer_request
	HOOK brk_hook, .handler
	lda #$FF
	sta <data
	cli
	brk
	nop
	inx
	inx
	sei
	lda <data
	CHECK 0
	lda <irq_count
	CHECK 1
	lda <irq_x
	CHECK 0
	rts
.handler:
	nop
	nop
	lda <irq_count
	sta <data
	rti

; The CPU decides near the end of each instruction. The test runs one instruction 64 times, one cycle later each time,
; around a timer request, and counts how many times the interrupt comes just after it. An instruction takes all the requests
; that come between the decision before and its own one, so the count is its length, unless the decision is not at the end
;
; WINDOW, the instruction, WINDOW_END expected
WINDOW	.macro
	jsr window_begin
	.endm

WINDOW_END	.macro
	jsr window_end
	CHECK_CYCLES \1
	.endm

WINDOW_RUNS	= 64

	.zp
window_index:	ds 1
window_count:	ds 1
window_empty:	ds 1
window_requests:	ds 1
window_p:	ds 1
window_return:	ds 2

	.code

window_begin:
	pla
	sta <run_code
	pla
	sta <run_code + 1
	inc <run_code
	bne .start
	inc <run_code + 1
.start:
	HOOK timer_hook, window_irq
	stz <window_index
	stz <window_count
	stz <window_empty
	lda #CPU_I
	sta <window_p
window_next:
	sei
	csh
	stz <irq_total
	stz TIMER_CTRL
	DELAY 40
	stz IRQ_REQUEST
	stz <irq_address
	stz <irq_address + 1
	stz TIMER_COUNT
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	lda #1
	sta TIMER_CTRL
	cli
	lda <window_index
	cmp #32
	bcs .late
	DELAY 930
	bra .fine
.late:
	DELAY 930 + 32
	nop
.fine:
	lda <window_index
	and #$1F
	asl a
	tax
	lda #$07
	jmp [run_fines,x]

window_irq:
	pha
	phx
	tsx
	lda IRQ_REQUEST
	sta <window_requests
	stz IRQ_REQUEST
	IRQ_LIMIT
	lda RAM_STACK + 3,x
	sta <irq_p
	lda RAM_STACK + 4,x
	sta <irq_address
	lda RAM_STACK + 5,x
	sta <irq_address + 1
	plx
	pla
	rti

; The return address is the last byte of the JSR that follows the instruction
window_end:
	csh
	pla
	sta <window_return
	pla
	sta <window_return + 1
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	cli
	DELAY 200
	sei
	lda <irq_address
	clc
	adc #2
	tax
	lda <irq_address + 1
	adc #0
	cmp <window_return + 1
	bne .next
	cpx <window_return
	bne .next
	inc <window_count
	lda <irq_p
	and <window_p
	sta <window_p
	bbs2 <window_requests, .next
	inc <window_empty
.next:
	inc <window_index
	lda <window_index
	cmp #WINDOW_RUNS
	beq .end
	jmp window_next
.end:
	stz TIMER_CTRL
	lda <window_return + 1
	pha
	lda <window_return
	pha
	lda <window_count
	sta <value
	stz <value + 1
	rts

test_decision:
	WINDOW
	nop
	WINDOW_END 2
	WINDOW
	sax
	WINDOW_END 3
	WINDOW
	lda MEMORY
	WINDOW_END 5
	WINDOW
	sta MEMORY
	WINDOW_END 5
	WINDOW
	inc MEMORY
	WINDOW_END 7
	WINDOW
	tst #0, MEMORY
	WINDOW_END 8
	rts

; An access to the video chips has one more cycle at the end, after the decision. The next instruction gets it
test_video:
	st0 #R_BXR
	WINDOW
	lda VDC_SR
	WINDOW_END 5
	WINDOW
	lda VDC_SR
	nop
	WINDOW_END 1 + 2
	WINDOW
	sta VCE_AL
	WINDOW_END 5
	WINDOW
	st1 #$00
	WINDOW_END 4
	WINDOW
	st1 #$00
	nop
	WINDOW_END 1 + 2
	st1 #$00
	rts

; A block transfer takes no interrupt until its end, and its extra cycles are before the decision
test_block:
	WINDOW
	tii MEMORY, MEMORY + 1, 1
	WINDOW_END 17 + 6
	WINDOW
	tii MEMORY, MEMORY + 1, 4
	WINDOW_END 17 + 6 * 4
	WINDOW
	tii MEMORY, $0406, 1
	WINDOW_END 17 + 7
	WINDOW
	tii MEMORY, $0406, 1
	nop
	WINDOW_END 2
	rts

; At low speed, each cycle has the time of 4
test_slow:
	WINDOW
	csl
	nop
	nop
	WINDOW_END 4 * 2
	WINDOW
	csl
	nop
	lda MEMORY
	WINDOW_END 4 * 5
	rts

; SEI does not stop a request that comes before its decision. The interrupt comes after it, with I set in the stacked status
test_sei:
	WINDOW
	sei
	WINDOW_END 2
	lda <window_p
	and #CPU_I
	CHECK CPU_I
	WINDOW
	sei
	nop
	WINDOW_END 0
	rts

; The same with a write to $1402
test_mask_race:
	WINDOW
	lda #$07
	sta IRQ_MASK
	WINDOW_END 5
	WINDOW
	lda #$07
	sta IRQ_MASK
	nop
	WINDOW_END 0
	rts

; An acknowledge in the last cycle of an instruction can remove a request that arrives during that instruction. At high speed
; only the first of the 5 cycles still gives the interrupt, and at low speed at most 2 of 20
test_ack_race:
	WINDOW
	stz IRQ_REQUEST
	WINDOW_END 1
	WINDOW
	csl
	nop
	stz IRQ_REQUEST
	jsr window_end
	CHECK_RANGE 0, 2
	rts

; A read of the VDC status during which the raster interrupt arrives. The read takes the flag, but at high speed it does not
; stop the interrupt, and the handler finds the status empty
	.zp
status_runs:	ds 1
status_hits:	ds 1
status_empty:	ds 1
status_late:	ds 1
status_after:	ds 2

	.code
STATUS_WAIT	.macro
	HOOK irq1_hook, status_irq
	st0 #R_RCR
	st1 #64 + 101
	st0 #R_CR
	st1 #CR_BG + CR_RASTER
	cli
	DELAY 60
	.endm

test_status_race:
	HOOK run_code, .code
	HOOK status_after, .after
	jsr status_sweep
	lda <status_hits
	sta <value
	stz <value + 1
	CHECK_CYCLES 5
	lda <status_empty
	sta <value
	CHECK_CYCLES 5
	rts
.code:
	STATUS_WAIT
	lda VDC_SR
.after:
	jmp status_end

; At low speed the read is far from the end of the instruction, so it can stop the interrupt. In only one of the positions the
; request comes after the read and before the decision, and then the handler finds the flag
test_slow_status:
	HOOK run_code, .code
	HOOK status_after, .after
	jsr status_sweep
	lda <status_hits
	sta <value
	stz <value + 1
	CHECK_CYCLES 1
	lda <status_late
	sta <value
	CHECK_CYCLES 1
	rts
.code:
	STATUS_WAIT
	csl
	lda VDC_SR
.after:
	csh
	jmp status_end

; Runs the code 32 times, one cycle later each time. status_hits are the interrupts just after the read. status_empty are the ones
; of them in which only the read found the flag, and status_late the ones in which only the handler found it
status_sweep:
	lda #32
	sta <status_runs
	stz <status_hits
	stz <status_empty
	stz <status_late
	lda #100
	sta <run_line
	stz <run_line + 1
	lda #LOW(329)
	sta <run_cycle
	lda #HIGH(329)
	sta <run_cycle + 1
.next:
	stz <irq_address
	stz <irq_address + 1
	jsr run
	lda <irq_address + 1
	cmp <status_after + 1
	bne .other
	lda <irq_address
	cmp <status_after
	bne .other
	inc <status_hits
	lda <data
	and #SR_RASTER
	beq .late
	lda <data + 1
	and #SR_RASTER
	bne .other
	inc <status_empty
	bra .other
.late:
	lda <data + 1
	and #SR_RASTER
	beq .other
	inc <status_late
.other:
	inc <run_cycle
	dec <status_runs
	bne .next
	rts
status_end:
	sta <data
	DELAY 60
	sei
	rts
status_irq:
	pha
	phx
	lda VDC_SR
	sta <data + 1
	IRQ_LIMIT
	tsx
	lda RAM_STACK + 4,x
	sta <irq_address
	lda RAM_STACK + 5,x
	sta <irq_address + 1
	plx
	pla
	rti

; In the VRAM access mode 3, a second write in a row waits for more than 200 cycles. The timer request comes in the middle of
; that wait, but the CPU has decided before it, so one more instruction runs
test_wait:
	stz <irq_count
	lda #$FF
	sta <irq_x
	VDC R_MWR, $0013
	VDC R_MAWR, $2000
	jsr frame_wait
	RUN .code, 98, 199
	lda <irq_count
	CHECK 1
	lda <irq_x
	CHECK 1
	rts
.code:
	HOOK timer_hook, .handler
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	st0 #R_VWR
	stz TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	clx
	cli
	ds 440, $EA
	st2 #$00
	st1 #$00
	inx
	inx
	inx
	inx
	ds 200, $EA
	sei
	rts
.handler:
	stz IRQ_REQUEST
	stz TIMER_CTRL
	stx <irq_x
	inc <irq_count
	IRQ_LIMIT
	rti

; The extra cycle of the last access is after the decision, and the one of an access before it is not. INC and TST have 9 cycles
; here, but TST has one more cycle after its read
test_two:
	WINDOW
	inc $0406
	WINDOW_END 8
	WINDOW
	inc $0406
	nop
	WINDOW_END 1 + 2
	WINDOW
	tsb $0406
	WINDOW_END 8
	WINDOW
	tst #1, $0406
	WINDOW_END 9
	WINDOW
	tst #1, $0406
	nop
	WINDOW_END 2
	rts
