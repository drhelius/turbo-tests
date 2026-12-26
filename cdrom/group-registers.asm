; REGISTERS

registers_ready:
	rts

registers_tests:
	TEST "MASK BITS", registers_mask
	TEST "NO COPIES", registers_copies
	TEST "SUBCODE FLAG", registers_flag
	TEST "TWO REQUESTS", registers_two
	TEST "DRIVE REQUESTS", registers_drive

	.zp
g_index:	ds 1

	.code

; The bits 2 to 6 of $1802 read back
registers_mask:
	stz <g_index
.value:
	ldy <g_index
	lda .values,y
	sta CD_MASK
	lda CD_MASK
	and #$7C
	pha
	lda .values,y
	tax
	pla
	jsr check_byte
	inc <g_index
	lda <g_index
	cmp #7
	bne .value
	stz CD_MASK
	rts
.values:
	db $04, $08, $10, $20, $40, $7C, $00

; $1810 to $181F are not the first sixteen registers, and $1800 and $1802 are 0 here. $1818 and $181A are not read, because $1808 and $180A
; change with a read
registers_copies:
	lda CD_BUS
	and #$F8
	CHECK $00
	lda CD_MASK
	and #$7C
	CHECK $00
	stz <g_index
.register:
	ldy <g_index
	ldx .places,y
	lda CD_BUS,x
	CHECK $FF
	inc <g_index
	lda <g_index
	cmp #14
	bne .register
	rts
.places:
	db $10, $11, $12, $13, $14, $15, $16, $17, $19, $1B, $1C, $1D, $1E, $1F

; Waits for a new byte of the subcode. C set if it does not come in 2 seconds
subcode_wait:
	jsr clock_mark
.wait:
	lda CD_FLAGS
	and #FLAG_SUBCODE
	bne .end
	jsr clock_elapsed
	cmp #HIGH(14000)
	bcc .wait
	jmp drive_error
.end:
	clc
	rts

; The bit 4 comes after a read of $1807, so the next byte is 974 cycles away
subcode_first:
	lda CD_SUBCODE
	bra subcode_wait

; The bytes do not come: the test ends, and this check shows TIME
subcode_missing:
	stz CD_MASK
	cla
	CHECK FLAG_SUBCODE
	rts

; A = the request IRQ2 in $1403
irq2_look:
	lda IRQ_REQUEST
	and #IRQ_2
	rts

; The bit 4 comes, $1803 does not remove it, and $1807 does. Two reads of $1807 give the same byte if a new one did not come, 16 times because
; many bytes are equal. The bit 4 of $1802 lets it ask for IRQ2
registers_flag:
	jsr drive_quiet
	OR_END
	jsr subcode_first
	OR_JUMP subcode_missing
	lda CD_FLAGS
	and #FLAG_SUBCODE
	CHECK FLAG_SUBCODE
	lda CD_FLAGS
	and #FLAG_SUBCODE
	CHECK FLAG_SUBCODE
	jsr subcode_first
	OR_JUMP subcode_missing
	lda CD_SUBCODE
	lda CD_FLAGS
	and #FLAG_SUBCODE
	CHECK $00
	lda #16
	sta <g_index
.pair:
	jsr subcode_first
	OR_JUMP subcode_missing
	ldx CD_SUBCODE
	lda CD_SUBCODE
	jsr check_byte
	dec <g_index
	bne .pair
	jsr subcode_first
	OR_JUMP subcode_missing
	jsr irq2_look
	CHECK $00
	lda #FLAG_SUBCODE
	sta CD_MASK
	jsr subcode_first
	OR_JUMP subcode_missing
	jsr irq2_look
	CHECK IRQ_2
	stz CD_MASK
	jsr irq2_look
	CHECK $00
	lda #FLAG_SUBCODE
	sta CD_MASK
	jsr subcode_first
	OR_JUMP subcode_missing
	lda CD_SUBCODE
	jsr irq2_look
	CHECK $00
	stz CD_MASK
.end:
	rts

; The end of the ADPCM and the subcode ask at the same time, so the request stays until the two are removed, in the two orders
registers_two:
	jsr drive_quiet
	OR_END
	stz <a_low
	stz <a_high
	jsr ad_length
	jsr ad_get
	lda #FLAG_END + FLAG_SUBCODE
	sta CD_MASK
	jsr subcode_first
	OR_JUMP subcode_missing
	lda CD_FLAGS
	and #FLAG_END + FLAG_SUBCODE
	ldx CD_SUBCODE
	ldy IRQ_REQUEST
	sty <g_index
	CHECK FLAG_END + FLAG_SUBCODE
	lda <g_index
	and #IRQ_2
	CHECK IRQ_2
	lda #1
	sta <a_low
	stz <a_high
	jsr ad_length
	lda CD_SUBCODE
	jsr irq2_look
	CHECK $00
	jsr ad_get
	jsr ad_get
	jsr subcode_first
	OR_JUMP subcode_missing
	jsr ad_length
	jsr irq2_look
	ldx CD_SUBCODE
	ldy IRQ_REQUEST
	sty <g_index
	CHECK IRQ_2
	lda <g_index
	and #IRQ_2
	CHECK $00
	stz CD_MASK
.end:
	rts

; The bit 6 with a byte of data on the bus, and the bit 5 with the status. Each one asks for IRQ2 only with its bit in $1802
registers_drive:
	COMMAND_SEND .first
	bcs .blocked
	jsr data_wait
	OR_END
	lda #FLAG_DATA
	ldx #FLAG_STATUS
	jsr .look
	lda #4
	sta <g_index
.byte:
	jsr bus_acknowledge
	bcs .blocked
	jsr bus_wait
	bcs .blocked
	dec <g_index
	bne .byte
	CHECK BUS_BSY + BUS_REQ + KIND_STATUS
	lda #FLAG_STATUS
	ldx #FLAG_DATA
	jsr .look
	jmp drive_rest
.blocked:
	jmp test_block
.end:
	rts
; A = the bit that has to be on, and X = the other one
.look:
	stx <r_index
	pha
	lda CD_FLAGS
	and #FLAG_STATUS + FLAG_DATA
	plx
	phx
	jsr check_byte
	lda <r_index
	sta CD_MASK
	jsr irq2_look
	CHECK $00
	pla
	sta CD_MASK
	jsr irq2_look
	CHECK IRQ_2
	stz CD_MASK
	rts
.first:
	db $DE, $00, $00, $00, $00, $00, $00, $00, $00, $00
