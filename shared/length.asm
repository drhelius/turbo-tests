; Measures the length of some instructions with the timer, without the video
;
;	MEASURE
;	lda $3000
;	CYCLES 5
;
; The code between both macros runs two times with the interrupts disabled, and then a stream of NOPs runs until the timer
; interrupt. A longer code leaves less NOPs. The second time enters the stream one cycle later, to see the odd cycles too.
; The same without code gives the reference. The code can use A, X, Y and up to 1800 cycles. If there is no interrupt, or if
; it comes before the end of the code, the result is NONE

LENGTH_CALL	= 9

	.zp
length_code:	ds 2
length_next:	ds 2
length_stack:	ds 1
length_run:	ds 1
length_counts:	ds 8

	.code

; It takes the address of the code from the stack. The runs 0 and 1 have no code
length_begin:
	pla
	sta <length_code
	pla
	sta <length_code + 1
	inc <length_code
	bne .stack
	inc <length_code + 1
.stack:
	phx
	phx
	phx
	phx
	tsx
	stx <length_stack
	tii length_hooks, irq1_hook, 8
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	stz <length_run
length_start:
	ldx <length_stack
	txs
	stz TIMER_CTRL
	DELAY 40
	stz IRQ_REQUEST
	lda #1
	sta TIMER_COUNT
	sta TIMER_CTRL
	bbs1 <length_run, .code
	jsr length_end
.code:
	jmp [length_code]
length_hooks:
	dw nmi_entry, length_irq, nmi_entry, length_timeout

length_end:
	pla
	sta <length_next
	pla
	sta <length_next + 1
	bbs7 <length_run, length_missing
	bbr0 <length_run, .even
	sxy
.even:
	cli
	jmp NOPS

length_timeout:
	sei
	csh
	stz TIMER_CTRL
	stz IRQ_REQUEST
	bbs1 <length_run, length_missing
	smb7 <length_run
	ldx <length_stack
	txs
	jmp [length_code]
length_missing:
	lda <length_stack
	clc
	adc #4
	tax
	txs
	lda #LOW(RUN_NONE)
	sta <value
	lda #HIGH(RUN_NONE)
	sta <value + 1
	jmp length_exit

length_irq:
	csh
	tsx
	lda <length_run
	asl a
	tay
	lda RAM_STACK + 2,x
	sta length_counts,y
	lda RAM_STACK + 3,x
	sec
	sbc #HIGH(NOPS)
	sta length_counts + 1,y
	cmp #$20
	bcs length_timeout
	ora length_counts,y
	beq length_timeout
	inc <length_run
	bbs2 <length_run, .last
	jmp length_start
.last:
	stz TIMER_CTRL
	stz IRQ_REQUEST
	lda <length_stack
	clc
	adc #4
	tax
	txs
; value = run 0 + run 1 - run 2 - run 3, less the cycles that only the runs with code have
	lda <length_counts + 0
	clc
	adc <length_counts + 2
	sta <value
	lda <length_counts + 1
	adc <length_counts + 3
	sta <value + 1
	lda <value
	sec
	sbc #LENGTH_CALL
	sta <value
	lda <value + 1
	sbc #0
	sta <value + 1
	clx
.subtract:
	lda <value
	sec
	sbc <length_counts + 4,x
	sta <value
	lda <value + 1
	sbc <length_counts + 5,x
	sta <value + 1
	inx
	inx
	cpx #4
	bne .subtract
length_exit:
	inc <length_next
	bne .return
	inc <length_next + 1
.return:
	jmp [length_next]
