; Adds the cycles that the CPU waits for the VRAM, for several starts in consecutive cycles

	.zp
wait_total:	ds 2
wait_line:	ds 2
wait_starts:	ds 1
wait_start:	ds 2
wait_end:	ds 2

	.code

; The interrupt comes 910 cycles after the start of the line, so the cycles that are missing in the result of TIME are the wait
waits:
	sta <wait_starts
	stz <wait_total
	stz <wait_total + 1
.next:
	lda <wait_start
	sta <run_cycle
	lda <wait_start + 1
	sta <run_cycle + 1
	stz <value
	stz <value + 1
	jsr time
	lda <value
	and <value + 1
	inc a
	beq .end
	lda <wait_end
	sec
	sbc <value
	tax
	lda <wait_end + 1
	sbc <value + 1
	tay
	txa
	clc
	adc <wait_total
	sta <wait_total
	tya
	adc <wait_total + 1
	sta <wait_total + 1
	inc <wait_start
	bne .count
	inc <wait_start + 1
.count:
	dec <wait_starts
	bne .next
	lda <wait_total
	sta <value
	lda <wait_total + 1
	sta <value + 1
.end:
	rts
