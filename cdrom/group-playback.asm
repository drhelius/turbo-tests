; ADPCM PLAYBACK. The times are in hundredths of a period at the rate 0

playback_ready:
	jmp unit_ready

playback_tests:
	TEST "RATES", playback_rates
	TEST "END", playback_end
	TEST "NO STOP", playback_on
	TEST "FREE CLOCK", playback_clock
	TEST "RATE CHANGE", playback_change
	TEST "SHORT STOP", playback_stop
	TEST "MIDDLE BYTE", playback_middle
	TEST "WRITES", playback_writes
	TEST "NEW LENGTH", playback_length
	TEST "HELD BITS", playback_held

	.zp
p_temp:		ds 1

	.code

; The unit has a very wide range, because the clock of the ADPCM is different in each console. Then 17 periods at four rates
playback_rates:
	lda <w_unit
	sta <value
	lda <w_unit + 1
	sta <value + 1
	CHECK_RANGE 1000, 1600
	lda #8
	sta <p_length
	stz <p_index
.rate:
	ldx <p_index
	lda .rates,x
	sta <p_rate
	jsr play_start
	MARK 0
	WATCH_ON W_END
	MARK 1
	CHECK_ROW 0, 1, .expected, 8
	inc <p_index
	lda <p_index
	cmp #4
	bne .rate
	rts
.rates:
	db 0, 8, 12, 14
.expected:
	dw 1700, 850, 425, 213

; For the lengths 0, 1, 2 and 8: 2N + 1 periods from the bit 3 of $180C to the end, and 2.5 more until it goes off
playback_end:
	stz <p_rate
	stz <p_index
.length:
	ldx <p_index
	lda .lengths,x
	sta <p_length
	jsr play_start
	MARK 0
	WATCH_ON W_HALF
	MARK 1
	WATCH_ON W_END
	MARK 2
	WATCH_OFF W_PLAY
	MARK 3
	CHECK_PERIODS 0, 1, 100, 6
	CHECK_ROW 0, 2, .expected, 8
	CHECK_PERIODS 2, 3, 250, 6
	inc <p_index
	lda <p_index
	cmp #4
	bne .length
	rts
.lengths:
	db 0, 1, 2, 8
.expected:
	dw 100, 300, 500, 1700

; With the bit 6 off, the half flag goes off one period after the end, and the playback continues with the next bytes. A stop 3.5 periods
; after the end of 2 bytes: 8 halves were taken, so the pointer is in the first half of the fifth byte
playback_on:
	stz <p_rate
	lda #2
	sta <p_length
	PLAN 0, 350
	jsr play_ready
	lda #AD_PLAY
	jsr play_control
	MARK 0
	WATCH_ON W_END
	MARK 1
	jsr watch_from
	WATCH_OFF W_HALF
	MARK 2
	WATCH_UNTIL 0
	stz AD_CONTROL
	lda AD_STATUS
	and #AD_PLAYING
	CHECK AD_PLAYING
	CHECK_PERIODS 0, 1, 500, 8
	CHECK_PERIODS 1, 2, 100, 6
	jsr ad_rest
	ldx #2 + 8
	jmp place_check

; X = 2 for each byte, and 1 more in its second half: the place of the pointer. The CPU has still the byte from before the playback
place_check:
	stx <p_temp
	jsr ad_get
	CHECK $08
	jsr .byte
	jsr ad_get
	jsr check_byte
	jsr .byte
	jsr ad_get
	jmp check_byte
; X = the byte with the half of p_temp and the next one
.byte:
	lda <p_temp
	lsr a
	tax
	lda sound_bytes,x
	bcc .second
	pha
	inc <p_temp
	pla
	asl a
	asl a
	asl a
	asl a
	sta <w_temp
	lda sound_bytes + 1,x
	lsr a
	lsr a
	lsr a
	lsr a
	ora <w_temp
	bra .end
.second:
	inc <p_temp
.end:
	inc <p_temp
	tax
	rts

; A start does not move the periods. After a stop, the bit 3 of $180C comes a whole number of periods later than in the last start, with any
; wait between them, and also after a reset or a write of the same rate. The value is the distance to the nearest whole number
playback_clock:
	stz <p_rate
	lda #16
	sta <p_length
	stz <p_index
.start:
	jsr play_start
	MARK 0
	stz AD_CONTROL
	WATCH_OFF W_PLAY
	ldy <p_index
	lda .waits,y
	jsr clock_pause
	lda <p_index
	cmp #3
	bcc .again
	stz AD_RATE
	cmp #5
	bcc .again
	lda #AD_CLEAR
	sta AD_CONTROL
	lda #5
	jsr clock_pause
	stz AD_CONTROL
.again:
	lda #AD_PLAY
	jsr play_control
	MARK 1
	stz AD_CONTROL
	ldx #0
	ldy #2
	jsr watch_value
.whole:
	lda <value
	sec
	sbc #100
	tax
	lda <value + 1
	sbc #0
	bcc .rest
	sta <value + 1
	stx <value
	bra .whole
.rest:
	lda <value
	cmp #51
	bcc .near
	eor #$FF
	sec
	adc #100
	sta <value
.near:
	CHECK_RANGE 0, 7
	inc <p_index
	lda <p_index
	cmp #7
	bne .start
	rts
.waits:
	db 10, 37, 55, 21, 48, 30, 62

; A turns more of the watch
clock_pause:
	clc
	adc <w_time
	sta <w_limit
	lda <w_time + 1
	adc #0
	sta <w_limit + 1
	stz <w_exit
	stz <w_level
	jmp watch_run

; 4 bytes, with a new rate in the first quarter or in the last one of the second period. The part of the period that was done counts, and
; the rest has the new speed
playback_change:
	lda #4
	sta <p_length
	stz <p_index
.change:
	ldx <p_index
	txa
	and #2
	asl a
	asl a
	sta <p_rate
	lda .places,x
	clx
	cly
	jsr watch_plan
	jsr play_half
	WATCH_UNTIL 0
	lda <p_rate
	eor #8
	sta AD_RATE
	WATCH_ON W_END
	MARK 1
	CHECK_ROW 0, 1, .expected, 12
	inc <p_index
	lda <p_index
	cmp #4
	bne .change
	rts
.places:
	db 25, 75, 13, 37
.expected:
	dw 412, 437, 787, 763

; 4 bytes, and a stop after the first half. The chip looks at the bit 5 only at the start of each period, so the stop costs nothing if none
; starts in it. If not, each one of them is lost, and one more
playback_stop:
	stz <p_rate
	lda #4
	sta <p_length
	stz <p_index
.stop:
	ldx <p_index
	lda .stops,x
	clx
	cly
	jsr watch_plan
	ldx <p_index
	lda .starts,x
	clx
	ldy #2
	jsr watch_plan
	jsr play_half
	WATCH_UNTIL 0
	stz AD_CONTROL
	WATCH_UNTIL 1
	lda #AD_STOP
	sta AD_CONTROL
	WATCH_ON W_END
	MARK 1
	CHECK_ROW 0, 1, .expected, 10
	inc <p_index
	lda <p_index
	cmp #4
	bne .stop
	rts
.stops:
	db 15, 65, 40, 85
.starts:
	db 85, 135, 160, 215
.expected:
	dw 800, 1000, 1000, 1100

; A stop after 3 and after 4 halves. The CPU continues in that half, and the length too
playback_middle:
	stz <p_rate
	lda #6
	sta <p_length
	stz <p_index
	PLAN 0, 250
	PLAN 1, 350
.stop:
	jsr play_half
	lda <p_index
	asl a
	tax
	jsr watch_until
	stz AD_CONTROL
	jsr ad_rest
	lda <p_index
	clc
	adc #2 + 3
	tax
	jsr place_check
	ldy #3
.read:
	lda AD_STATUS
	and #AD_END
	bne .ended
	jsr ad_get
	iny
	cpy #20
	bne .read
.ended:
	ldx <p_index
	lda CD_FLAGS
	and #FLAG_HALF
	sta <data,x
	tya
	CHECK 5
	inc <p_index
	lda <p_index
	cmp #2
	bne .stop
	lda <data
	CHECK FLAG_HALF
	lda <data + 1
	CHECK 0
	rts

; 4 bytes, and 1, 2 or 5 writes while they play, one in each period. Each one is two periods more
playback_writes:
	stz <p_rate
	lda #4
	sta <p_length
	PLAN 0, 30
	PLAN 1, 130
	PLAN 2, 230
	PLAN 3, 330
	PLAN 4, 430
	stz <p_index
.row:
	jsr play_half
	stz <p_temp
.write:
	ldx <p_temp
	jsr watch_until
	bbs0 <a_blocked, .end
	lda #$08
	sta AD_DATA
	jsr ad_ready
	bbs0 <a_blocked, .end
	inc <p_temp
	inc <p_temp
	lda <p_temp
	ldx <p_index
	cmp .counts,x
	bne .write
	WATCH_ON W_END
	MARK 1
	CHECK_ROW 0, 1, .expected, 25
	inc <p_index
	lda <p_index
	cmp #3
	bne .row
.end:
	rts
.counts:
	db 2, 4, 10
.expected:
	dw 1000, 1200, 1800

; 4 bytes, and a new length of 2, 8 or 0 bytes in the second period. It replaces what was left
playback_length:
	stz <p_rate
	lda #4
	sta <p_length
	PLAN 0, 40
	PLAN 1, 60
	stz <p_index
.length:
	jsr play_half
	ldx <p_index
	lda .lengths,x
	sta AD_ADDRESS
	stz AD_ADDRESS + 1
	WATCH_UNTIL 0
	lda #AD_STOP + AD_LENGTH
	sta AD_CONTROL
	WATCH_UNTIL 1
	lda #AD_STOP
	sta AD_CONTROL
	WATCH_ON W_END
	MARK 1
	CHECK_ROW 0, 1, .expected, 10
	inc <p_index
	lda <p_index
	cmp #3
	bne .length
	rts
.lengths:
	db 2, 8, 0
.expected:
	dw 500, 1700, 100

; The bit 4 of $180D on in 5 periods: the length does not go down until it is off. Then the bit 3 on in one period: the pointer goes to the
; other place, and two halves later it is in its second byte
playback_held:
	stz <p_rate
	lda #4
	sta <p_length
	PLAN 0, 40
	PLAN 1, 540
	PLAN 2, 140
	PLAN 3, 350
	jsr play_half
	lda #4
	sta AD_ADDRESS
	stz AD_ADDRESS + 1
	WATCH_UNTIL 0
	lda #AD_STOP + AD_LENGTH
	sta AD_CONTROL
	WATCH_UNTIL 1
	lda #AD_STOP
	sta AD_CONTROL
	WATCH_ON W_END
	MARK 1
	CHECK_PERIODS 0, 1, 1400, 10
	lda #16
	sta <p_length
	jsr play_half
	stz AD_ADDRESS
	lda #SOUND_OTHER
	sta AD_ADDRESS + 1
	WATCH_UNTIL 0
	lda #AD_STOP + $08
	sta AD_CONTROL
	WATCH_UNTIL 2
	lda #AD_STOP
	sta AD_CONTROL
	WATCH_UNTIL 3
	stz AD_CONTROL
	jsr ad_rest
	jsr ad_get
	CHECK $08
	jsr ad_get
	eor #$88
	CHECK $18
	jsr ad_get
	eor #$88
	CHECK $08
	rts
