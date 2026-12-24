	.zp
supergrafx:	ds 1

	.code

reset:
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
	lda #BANK_NOPS
	tam #6
	lda #BANK_TESTS
	tam #2
	inc a
	tam #3
	inc a
	tam #4
	inc a
	tam #5
	jsr psg_silence
	jsr supergrafx_check
	jsr video_init
	jsr rom_check
	bne .wrong
	.ifdef SUPERGRAFX_ONLY
	lda <supergrafx
	bne .good
	PRINT 1, 12, "THIS ROM NEEDS A SUPERGRAFX"
	bra .stop
.good:
	.endif
	jmp results_main
.wrong:
	PRINT 1, 12, "THE ROM IS NOT COMPLETE"
.stop:
	bra .stop

psg_silence:
	ldx #5
.channel:
	stx PSG_SELECT
	stz PSG_CONTROL
	dex
	bpl .channel
	stz PSG_BALANCE
	rts

; Z set if banks 1 to 5 and 31 end with their marks and the stream of NOPs is complete
rom_check:
	lda #31
	tam #3
	lda $7FFF
	cmp #ROM_ID
	bne .end
	ldx #5
.bank:
	txa
	tam #3
	ora #ROM_ID
	cmp $7FFF
	bne .end
	dex
	bne .bank
	stz <text_pointer
	lda #HIGH(NOPS)
	sta <text_pointer + 1
	cly
.nop:
	lda [text_pointer],y
	cmp #$EA
	bne .end
	iny
	bne .same
	inc <text_pointer + 1
.same:
	lda <text_pointer + 1
	cmp #HIGH(nops_end)
	bne .nop
	cpy #LOW(nops_end)
	bne .nop
.end:
	php
	lda #3
	tam #3
	plp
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
	lda #R_DCR
	sta VDC2_AR
	stz VDC2_DL
	stz VDC2_DH
	lda VDC2_SR
.end:
	lda #3
	tam #3
	stz RAM_FREE
	rts
