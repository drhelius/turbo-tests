; Shows how the CPU and the video work together in this console, under the list of the tests
;
; ALIGNMENT is the time from a raster interrupt request to the next CPU cycle: A is 1 clock, B is 2 and C is 3. It can change in
; each power-on. The busy flag of a write in eight starts, one cycle later each time, has a different pattern for each one
;
; DELAY is the number of clocks that the CPU needs to go on after a wait for the VRAM

	.zp
delay:		ds 1
near:		ds 1
timing_mask:	ds 1

	.code

TIMING_ROW	= 26
TIMING_LINE	= 100
TIMING_CYCLE	= 200
AMBER		= 4
COLOR_AMBER	= $0179

timing_show:
	jsr alignment_find
	.ifdef MEASURE_DELAY
	jsr delay_measure
	.endif
timing_print:
	VCE_ADDRESS AMBER * 16 + 1
	lda #LOW(COLOR_AMBER)
	sta VCE_DL
	lda #HIGH(COLOR_AMBER)
	sta VCE_DH
	lda #CYAN
	sta <text_palette
	PRINT NAME_COLUMN, TIMING_ROW, "ALIGNMENT "
	ldx RAM_RESULTS + 14
	lda .letters,x
	jsr .value
	.ifdef SHOW_DELAY
	lda #CYAN
	sta <text_palette
	PRINT NAME_COLUMN + 13, TIMING_ROW, "DELAY "
	lda <delay
	sta RAM_RESULTS + 15
	bmi .unknown
	clc
	adc #'0'
	bra .value
.unknown:
	lda #'?'
	.else
	rts
	.endif
.value:
	ldx #AMBER
	stx <text_palette
	jmp text_char
.letters:
	db "?ABC"

alignment_find:
	jsr run_defaults
	jsr timing_mode
	stz <timing_mask
	RUN .probe, TIMING_LINE, TIMING_CYCLE
.next:
	inc <run_cycle
	lda <run_cycle
	cmp #TIMING_CYCLE + 8
	beq .masks
	jsr run
	bra .next
.masks:
	ldx #3
	lda <run_error
	bne .unknown
.find:
	lda .patterns - 1,x
	cmp <timing_mask
	beq .end
	dex
	bne .find
	bra .end
.unknown:
	clx
.end:
	stx RAM_RESULTS + 14
	rts
.probe:
	st0 #R_VWR
	st2 #$00
	nop
	lda VDC_SR
	asl a
	asl a
	rol <timing_mask
	rts
.patterns:
	db $42, $12, $90

timing_mode:
	VDC R_MWR, $0010
	VDC R_MAWR, VRAM_FREE
	jmp frame_wait

; For the ROMs that show the delay and do not have a test for it
delay_measure:
	jsr run_defaults
	jsr timing_mode
	WAITS .write, TIMING_LINE, TIMING_CYCLE, 35, 8
	jsr delay_total
	cpx #4
	beq .unknown
	lda <value
	cmp #20
	bcc .unknown
	stx <delay
	rts
.unknown:
	lda #$FF
	sta <delay
	rts
.write:
	RASTER TIMING_LINE + 2
	st0 #R_VWR
	st2 #$00
	st1 #$00
	jmp STREAM

; The delay from the total of eight starts of a write and another one, also when the 8 waits do not have the same one. With an
; unknown total it is the usual one of the console, and the test fails
delay_find:
	stz <near
	lda <supergrafx
	sta <delay
	bne .end
	jsr delay_total
	cpx #4
	beq .end
	stx <delay
	txa
	beq .end
	inc <near
.end:
	rts

; X = the delay from the total in value, or 4 if it is not known
delay_total:
	ldx #4
	lda <run_error
	bne .end
	lda <value + 1
	bne .end
	lda <value
	clx
.next:
	cmp .totals,x
	bcc .end
	beq .end
	inx
	cpx #4
	bne .next
.end:
	rts
.totals:
	db 20, 23, 25, 31
