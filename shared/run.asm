; Runs code at an exact CPU cycle of a line, and measures when an interrupt comes
;
; RUN code, line, cycle
;	Runs the code at that cycle, with the interrupts disabled. The code ends with RTS. The line is the one of the display,
;	from 0. The cycle 0 is the one in which the CPU takes the raster interrupt of the line, near the end of the line
;	before. The first cycle possible is 164, and it can go over to the next lines, with 455 cycles in each one
;
; TIME code, line, cycle, length
;	The code ends with JMP STREAM, and length is its number of cycles without that JMP. value is the cycle, counted like
;	the one of the start, in which the CPU takes the next interrupt. It is $FFFF if there was none
;
; TIME runs the code twice. The interrupt stops a stream of NOPs, so its place in the stream gives the time, and the
; second run enters the stream one cycle later to see the odd cycles too
;
; Synchronization: the raster interrupt comes four lines apart, exactly 1820 cycles, two times more. A stream of NOPs leaves
; the second one 0 or 1 cycles late. Its handler has an odd length, so the number of NOPs before the third one tells both
; cases apart, and the third handler removes the difference. The number of NOPs can only have two values. If it has
; another one, the CPU cycles are wrong and the result of the test is SYNC

RUN_FIRST	= 164
RUN_END		= 18
RUN_NONE	= $FFFF
SYNC_LATE	= 874
RUN_TIMEOUT	= $01
RUN_SYNC	= $02

	.zp
irq1_hook:	ds 2
timer_hook:	ds 2
brk_hook:	ds 2
timeout_hook:	ds 2
run_code:	ds 2
run_line:	ds 2
run_cycle:	ds 2
run_raster:	ds 6
run_loops:	ds 2
run_fine:	ds 1
run_cr:		ds 1
run_cr2:	ds 1
run_mask:	ds 1
run_odd:	ds 1
run_stack:	ds 1
run_tag:	ds 2
run_error:	ds 1
irq_total:	ds 1
run_status:	ds 1
run_status2:	ds 1
run_source:	ds 1
run_count:	ds 2
data:		ds 16

	.code

irq1_entry:
	jmp [irq1_hook]
timer_entry:
	jmp [timer_hook]
brk_entry:
	jmp [brk_hook]
nmi_entry:
	rti

; run_cr is the CR while the code runs, run_cr2 the one of the VDC B after it, and run_mask the interrupts that are disabled
run_defaults:
	stz <run_error
	stz <irq_total
	lda #$07
	sta IRQ_MASK
	stz <run_odd
	lda #CR_BG
	sta <run_cr
	sta <run_cr2
	lda #IRQ_2 + IRQ_TIMER
	sta <run_mask
	tii .hooks, irq1_hook, 6
	rts
.hooks:
	dw nmi_entry, nmi_entry, nmi_entry

time:
	stz <run_odd
	jsr run
	jsr .add
	inc <run_odd
	jsr run
	stz <run_odd
	jsr .add
	lda <run_cycle
	clc
	adc <value
	sta <value
	lda <run_cycle + 1
	adc <value + 1
	sta <value + 1
	rts
.add:
	lda <run_count + 1
	inc a
	beq .none
	lda <run_count
	clc
	adc <value
	sta <value
	lda <run_count + 1
	adc <value + 1
	sta <value + 1
	rts
.none:
	pla
	pla
	stz <run_odd
	lda #LOW(RUN_NONE)
	sta <value
	lda #HIGH(RUN_NONE)
	sta <value + 1
	rts

run:
	sei
	csh
	tsx
	stx <run_stack
	stz <run_status
	stz <run_source
	stz <run_tag
	stz <run_tag + 1
	lda #LOW(RUN_NONE)
	sta <run_count
	lda #HIGH(RUN_NONE)
	sta <run_count + 1
; The delay is 32 cycles for each loop, and the rest
	lda <run_cycle
	sec
	sbc #RUN_FIRST
	sta <run_loops
	lda <run_cycle + 1
	sbc #0
	tay
	lda <run_loops
	and #$1F
	asl a
	sta <run_fine
	tya
	ldx #5
.shift:
	lsr a
	ror <run_loops
	dex
	bne .shift
	sta <run_loops + 1
; The raster interrupts: 8 lines before, 4 lines before and the line
	lda <run_line
	clc
	adc #64 - 8
	sta <run_raster
	lda <run_line + 1
	adc #0
	sta <run_raster + 1
	clx
.raster:
	lda <run_raster,x
	clc
	adc #4
	sta <run_raster + 2,x
	lda <run_raster + 1,x
	adc #0
	sta <run_raster + 3,x
	inx
	inx
	cpx #4
	bne .raster
	lda #IRQ_2 + IRQ_TIMER
	sta IRQ_MASK
	lda #LOW(run_timeout)
	sta <timeout_hook
	lda #HIGH(run_timeout)
	sta <timeout_hook + 1
	st0 #R_RCR
	lda <run_raster
	sta VDC_DL
	lda <run_raster + 1
	sta VDC_DH
	lda #LOW(run_line1)
	sta <irq1_hook
	lda #HIGH(run_line1)
	sta <irq1_hook + 1
	st0 #R_CR
	lda <run_cr
	and #CR_BG + CR_SPRITES
	ora #CR_RASTER
	sta VDC_DL
	st2 #$00
	lda VDC_SR
	clx
	cly
	cli
.wait:
	dex
	bne .wait
	dey
	bne .wait
run_timeout:
	sei
	csh
	lda <run_source
	bne run_finish
	lda #RUN_TIMEOUT
	sta <run_error
	bra run_finish

run_return:
	sei
	csh
run_finish:
	ldx <run_stack
	txs
	st0 #R_CR
	lda <run_cr
	and #CR_BG + CR_SPRITES
	sta VDC_DL
	st2 #$00
	lda VDC_SR
	.ifdef SUPERGRAFX_ONLY
	lda VDC2_SR
	sta <run_status2
	lda #R_CR
	sta VDC2_AR
	lda <run_cr2
	sta VDC2_DL
	stz VDC2_DH
	.endif
	stz TIMER_CTRL
	stz IRQ_REQUEST
	lda #IRQ_2 + IRQ_TIMER
	sta IRQ_MASK
	lda <run_tag + 1
	cmp #HIGH(NOPS + SYNC_LATE)
	bne .lost
	lda <run_tag
	cmp #LOW(NOPS + SYNC_LATE)
	beq .end
	inc a
	cmp #LOW(NOPS + SYNC_LATE)
	beq .end
.lost:
	lda #RUN_SYNC
	sta <run_error
.end:
	rts

run_line1:
	lda VDC_SR
	ldx <run_stack
	txs
	st0 #R_RCR
	lda <run_raster + 2
	sta VDC_DL
	lda <run_raster + 3
	sta VDC_DH
	lda #LOW(run_line2)
	sta <irq1_hook
	lda #HIGH(run_line2)
	sta <irq1_hook + 1
	cli
	jmp NOPS

run_line2:
	lda VDC_SR
	ldx <run_stack
	txs
	st0 #R_RCR
	lda <run_raster + 4
	sta VDC_DL
	lda <run_raster + 5
	sta VDC_DH
	lda #LOW(run_line3)
	sta <irq1_hook
	lda #HIGH(run_line3)
	sta <irq1_hook + 1
	sax
	cli
	jmp NOPS

run_line3:
	lda VDC_SR
	tsx
	lda RAM_STACK + 3,x
	sta <run_tag + 1
	lda RAM_STACK + 2,x
	sta <run_tag
	ldx <run_stack
	txs
	cmp #LOW(NOPS + SYNC_LATE)
	beq .late
	sax
.late:
; From here every path takes the same time
	st0 #R_CR
	lda <run_cr
	sta VDC_DL
	lda #LOW(run_observe)
	sta <irq1_hook
	sta <timer_hook
	lda #HIGH(run_observe)
	sta <irq1_hook + 1
	sta <timer_hook + 1
	inc <run_source
	lda <run_mask
	sta IRQ_MASK
	lda #HIGH(run_return - 1)
	pha
	lda #LOW(run_return - 1)
	pha
	ldx <run_fine
.loop:
	lda <run_loops
	sec
	sbc #1
	sta <run_loops
	lda <run_loops + 1
	sbc #0
	sta <run_loops + 1
	nop
	nop
	nop
	bcs .loop
	jmp [run_fines,x]

; The end of the code of TIME
STREAM:
	lda <run_odd
	beq .even
	sax
.even:
	cli
	jmp NOPS

; run_status is the status of the VDC, run_status2 the one of the VDC B at the end, and run_source the request that was in $1403
run_observe:
	csh
	lda IRQ_REQUEST
	sta <run_source
	lda VDC_SR
	sta <run_status
	tsx
	lda RAM_STACK + 2,x
	sta <run_count
	lda RAM_STACK + 3,x
	sec
	sbc #HIGH(NOPS)
	sta <run_count + 1
	jmp run_finish

run_fine_0:	RUN_FINE 0
run_fine_1:	RUN_FINE 1
run_fine_2:	RUN_FINE 2
run_fine_3:	RUN_FINE 3
run_fine_4:	RUN_FINE 4
run_fine_5:	RUN_FINE 5
run_fine_6:	RUN_FINE 6
run_fine_7:	RUN_FINE 7
run_fine_8:	RUN_FINE 8
run_fine_9:	RUN_FINE 9
run_fine_10:	RUN_FINE 10
run_fine_11:	RUN_FINE 11
run_fine_12:	RUN_FINE 12
run_fine_13:	RUN_FINE 13
run_fine_14:	RUN_FINE 14
run_fine_15:	RUN_FINE 15
run_fine_16:	RUN_FINE 16
run_fine_17:	RUN_FINE 17
run_fine_18:	RUN_FINE 18
run_fine_19:	RUN_FINE 19
run_fine_20:	RUN_FINE 20
run_fine_21:	RUN_FINE 21
run_fine_22:	RUN_FINE 22
run_fine_23:	RUN_FINE 23
run_fine_24:	RUN_FINE 24
run_fine_25:	RUN_FINE 25
run_fine_26:	RUN_FINE 26
run_fine_27:	RUN_FINE 27
run_fine_28:	RUN_FINE 28
run_fine_29:	RUN_FINE 29
run_fine_30:	RUN_FINE 30
run_fine_31:	RUN_FINE 31

run_fines:
	dw run_fine_0, run_fine_1, run_fine_2, run_fine_3, run_fine_4, run_fine_5, run_fine_6, run_fine_7
	dw run_fine_8, run_fine_9, run_fine_10, run_fine_11, run_fine_12, run_fine_13, run_fine_14, run_fine_15
	dw run_fine_16, run_fine_17, run_fine_18, run_fine_19, run_fine_20, run_fine_21, run_fine_22, run_fine_23
	dw run_fine_24, run_fine_25, run_fine_26, run_fine_27, run_fine_28, run_fine_29, run_fine_30, run_fine_31
