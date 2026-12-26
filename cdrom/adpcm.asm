; The ADPCM memory with the usual sequences. No routine writes in $180A before the last write has finished, because two writes too close can
; block the ones that come later until the console is off. After a write that does not end, a_blocked stays on and nothing writes again

AD_LIMIT	= 250

	.zp
a_low:		ds 1
a_high:		ds 1
a_temp:		ds 1
a_blocked:	ds 1

	.code

; 6 * A + 13 cycles with its JSR and the LDA #
delay:
	dec a
	bne delay
	rts

; More than 100 cycles, enough for an access to end
ad_wait:
	pha
	lda #16
	jsr delay
	pla
	rts

ad_reset:
	stz AD_DMA
	bbs0 <a_blocked, .blocked
	jsr ad_ready
	lda #AD_CLEAR
	sta AD_CONTROL
	jsr ad_wait
	stz AD_CONTROL
	stz AD_RATE
	jsr ad_wait
	bra ad_rest
.blocked:
	stz AD_CONTROL
	rts

; The playback goes on for some time after a stop. This waits until nothing is busy, 0.14 seconds at most
ad_rest:
	phx
	phy
	clx
	cly
.wait:
	lda AD_STATUS
	and #AD_PLAYING + AD_WRITING + AD_READING
	beq .end
	dey
	bne .wait
	dex
	bne .wait
.end:
	ply
	plx
	rts

; Waits for the end of a write, 4000 cycles at most, and then the next check shows TIME. It keeps the registers
ad_ready:
	pha
	lda AD_STATUS
	and #AD_WRITING
	bne .busy
	pla
	rts
.busy:
	phy
	cly
.wait:
	lda AD_STATUS
	and #AD_WRITING
	beq .end
	dey
	bne .wait
	lda #1
	sta <run_error
	sta <a_blocked
.end:
	ply
	pla
	rts

; It does not write after a write that did not end, and the next check shows TIME
ad_put:
	jsr ad_ready
	bbs0 <a_blocked, .blocked
	sta AD_DATA
	jsr ad_wait
	jmp ad_ready
.blocked:
	pha
	jsr drive_error
	pla
	rts

ad_get:
	lda AD_DATA
	jmp ad_wait

ad_address:
	lda <a_low
	sta AD_ADDRESS
	lda <a_high
	sta AD_ADDRESS + 1
	rts

; The next ad_put goes to a_high:a_low
ad_write:
	jsr ad_address
	lda #$03
	sta AD_CONTROL
	jsr ad_wait
	lda #$02
	sta AD_CONTROL
	jsr ad_wait
	stz AD_CONTROL
	jmp ad_wait

; The next ad_get comes from a_high:a_low. The two reads here give older bytes
ad_read:
	jsr ad_address
	lda #$08
	sta AD_CONTROL
	jsr ad_wait
	lda AD_DATA
	jsr ad_wait
	stz AD_CONTROL
	jsr ad_wait
	lda AD_DATA
	jmp ad_wait

; Each read and write changes the length, so this is the last step before a playback
ad_length:
	jsr ad_address
	lda #AD_LENGTH
	sta AD_CONTROL
	jsr ad_wait
	stz AD_CONTROL
	jmp ad_wait

; The flags: bits 2 and 3 of $1803, half and end, and bit 0 of $180C, end
ad_flags:
	lda CD_FLAGS
	and #FLAG_HALF + FLAG_END
	sta <a_temp
	lda AD_STATUS
	and #AD_END
	ora <a_temp
	rts
