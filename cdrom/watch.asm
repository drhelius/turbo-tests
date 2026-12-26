; The times of the ADPCM playback, in hundredths of a period. A period is the time of one sample at the rate 0, and it is measured first,
; because the clock of the ADPCM is different in each console
;
; The watch is a loop that looks at the flags and counts its turns, about 46 cycles each. w_time has the turns since watch_start, also
; between two calls. The limits are calculated before the start and the results after the end, because only a few instructions can be between
; two calls

W_HALF		= FLAG_HALF
W_END		= FLAG_END
W_PLAY		= $10
W_CALL		= 3
ADPCM_ERROR	= $AD
W_LIMIT		= $2000
UNIT_MIN	= $0100
UNIT_MAX	= $1000
PERIODS		= 1600

SOUND_PLACE	= $20
SOUND_OTHER	= $21
SOUND_WRITES	= $30
SOUND_SIZE	= 96

	.zp
w_state:	ds 1
w_temp:		ds 1
w_exit:		ds 1
w_level:	ds 1
w_time:		ds 2
w_limit:	ds 2
w_from:		ds 2
w_unit:		ds 2
p_rate:		ds 1
p_length:	ds 1
s_factor:	ds 2
s_other:	ds 2
s_divisor:	ds 2
s_result:	ds 3
s_count:	ds 1
s_table:	ds 2
p_index:	ds 1

	.bss
w_marks:	ds 16
w_plans:	ds 16

	.code

; Watches until one bit of the mask is 1, or until one is 0, and w_time is the time when it happened
WATCH_ON	.macro
	lda #\1
	jsr watch_on
	.endm

WATCH_OFF	.macro
	lda #\1
	jsr watch_off
	.endm

; Before the start: the limit number n, some hundredths of a period after w_from
PLAN	.macro
	lda #LOW(\2)
	ldx #HIGH(\2)
	ldy #\1 * 2
	jsr watch_plan
	.endm

; Watches until the limit number n
WATCH_UNTIL	.macro
	ldx #\1 * 2
	jsr watch_until
	.endm

; Keeps w_time in the mark number n
MARK	.macro
	ldx #\1 * 2
	jsr watch_mark
	.endm

; The hundredths of a period between two marks, with a margin
CHECK_PERIODS	.macro
	ldx #\1 * 2
	ldy #\2 * 2
	jsr watch_value
	CHECK_RANGE (\3) - (\4), (\3) + (\4)
	.endm

; The same, and the expected value is the word p_index of a table
CHECK_ROW	.macro
	ldx #\1 * 2
	ldy #\2 * 2
	jsr watch_value
	lda #LOW(\3)
	sta <s_table
	lda #HIGH(\3)
	sta <s_table + 1
	lda #\4
	jsr check_row
	.endm

watch_start:
	stz <w_time
	stz <w_time + 1
	stz <w_from
	stz <w_from + 1
	jsr watch_look
	sta <w_state
	rts

watch_look:
	lda CD_FLAGS
	and #FLAG_HALF + FLAG_END
	sta <w_temp
	lda AD_STATUS
	and #AD_PLAYING
	asl a
	ora <w_temp
	rts

watch_mark:
	lda <w_time
	sta w_marks,x
	lda <w_time + 1
	sta w_marks + 1,x
	rts

watch_from:
	lda <w_time
	sta <w_from
	lda <w_time + 1
	sta <w_from + 1
	rts

watch_on:
	sta <w_exit
	stz <w_level
	bra watch_change
watch_off:
	sta <w_exit
	lda #$FF
	sta <w_level
watch_change:
	lda <w_state
	eor <w_level
	and <w_exit
	bne .end
	lda <w_time
	sta <w_limit
	lda <w_time + 1
	clc
	adc #HIGH(W_LIMIT)
	sta <w_limit + 1
	jsr watch_run
	bcc .end
	jmp drive_error
.end:
	rts

watch_plan:
	sta <s_factor
	stx <s_factor + 1
	phy
	lda <w_unit
	sta <s_other
	lda <w_unit + 1
	sta <s_other + 1
	lda #LOW(PERIODS)
	sta <s_divisor
	lda #HIGH(PERIODS)
	sta <s_divisor + 1
	jsr scale
	ply
	sta w_plans,y
	txa
	sta w_plans + 1,y
	rts

watch_until:
	lda w_plans,x
	clc
	adc <w_from
	sta <w_limit
	lda w_plans + 1,x
	adc <w_from + 1
	sta <w_limit + 1
	stz <w_exit
	stz <w_level

; C set if the time is w_limit
watch_run:
	lda <w_time
	clc
	adc #W_CALL
	tax
	lda <w_time + 1
	adc #0
	tay
; It is late: the limit was in the time of the last instructions
	cpx <w_limit
	sbc <w_limit + 1
	bcs .limit
.turn:
	lda CD_FLAGS
	and #FLAG_HALF + FLAG_END
	sta <w_temp
	lda AD_STATUS
	and #AD_PLAYING
	asl a
	ora <w_temp
	cmp <w_state
	bne .change
.next:
	inx
	bne .same
	iny
.same:
	cpx <w_limit
	bne .turn
	cpy <w_limit + 1
	bne .turn
.limit:
	stx <w_time
	sty <w_time + 1
	sec
	rts
.change:
	sta <w_state
	eor <w_level
	and <w_exit
	beq .next
	stx <w_time
	sty <w_time + 1
	clc
	rts

; value = the hundredths of a period from the mark X to the mark Y
watch_value:
	lda w_marks,y
	sec
	sbc w_marks,x
	sta <s_factor
	lda w_marks + 1,y
	sbc w_marks + 1,x
	sta <s_factor + 1
	lda #LOW(PERIODS)
	sta <s_other
	lda #HIGH(PERIODS)
	sta <s_other + 1
	lda <w_unit
	sta <s_divisor
	lda <w_unit + 1
	sta <s_divisor + 1
	jsr scale
	sta <value
	stx <value + 1
	rts

; A = margin of the word p_index of s_table
check_row:
	sta <s_factor
	lda <p_index
	asl a
	tay
	lda [s_table],y
	clc
	adc <s_factor
	sta <last
	iny
	lda [s_table],y
	adc #0
	sta <last + 1
	dey
	lda [s_table],y
	sec
	sbc <s_factor
	pha
	iny
	lda [s_table],y
	sbc #0
	tax
	pla
	jmp check_range

; X:A = s_factor * s_other / s_divisor. The product has 24 bits
scale:
	lda <s_divisor + 1
	lsr a
	sta <s_result + 1
	lda <s_divisor
	ror a
	sta <s_result
	stz <s_result + 2
	stz <s_count
	ldx #16
.multiply:
	lsr <s_other + 1
	ror <s_other
	bcc .shift
	lda <s_result
	clc
	adc <s_factor
	sta <s_result
	lda <s_result + 1
	adc <s_factor + 1
	sta <s_result + 1
	lda <s_result + 2
	adc <s_count
	sta <s_result + 2
.shift:
	asl <s_factor
	rol <s_factor + 1
	rol <s_count
	dex
	bne .multiply
	stz <s_factor
	stz <s_factor + 1
	ldx #24
.divide:
	asl <s_result
	rol <s_result + 1
	rol <s_result + 2
	rol <s_factor
	rol <s_factor + 1
	bcs .take
	lda <s_factor
	cmp <s_divisor
	lda <s_factor + 1
	sbc <s_divisor + 1
	bcc .less
.take:
	lda <s_factor
	sec
	sbc <s_divisor
	sta <s_factor
	lda <s_factor + 1
	sbc <s_divisor + 1
	sta <s_factor + 1
	inc <s_result
.less:
	dex
	bne .divide
	lda <s_result
	ldx <s_result + 1
	rts

; The bytes of the sound have only small steps, up and down in turns, so they are almost silent. The one in the second place has the other
; sign in each half
sound_write:
	lda #SOUND_PLACE
	jsr .place
.first:
	lda sound_bytes,x
	jsr ad_put
	inx
	cpx #SOUND_SIZE
	bne .first
	lda #SOUND_OTHER
	jsr .place
.second:
	lda sound_bytes,x
	eor #$88
	jsr ad_put
	inx
	cpx #SOUND_SIZE
	bne .second
	rts
.place:
	sta <a_high
	stz <a_low
	jsr ad_write
	clx
	rts
sound_bytes:
	db $08, $18, $08, $28, $08, $38, $09, $18, $09, $28, $09, $38, $0A, $18, $0A, $28
	db $0A, $38, $0B, $18, $0B, $28, $0B, $38, $18, $18, $28, $18, $38, $19, $18, $19
	db $28, $19, $38, $1A, $18, $1A, $28, $1A, $38, $1B, $18, $1B, $28, $1B, $38, $28
	db $28, $38, $29, $18, $29, $28, $29, $38, $2A, $18, $2A, $28, $2A, $38, $2B, $18
	db $2B, $28, $2B, $38, $38, $39, $18, $39, $28, $39, $38, $3A, $18, $3A, $28, $3A
	db $38, $3B, $18, $3B, $28, $3B, $39, $19, $1A, $19, $1B, $19, $2A, $19, $2B, $19

; The sound and the unit, for the groups that play
unit_ready:
	jsr run_defaults
	bbs0 <a_blocked, .end
	jsr sound_write
	bbs0 <a_blocked, .end
	jmp watch_unit
.end:
	rts

; The unit: 16 periods at the rate 0, as the difference between the ends of 9 and of 1 bytes. It is 0 if the ADPCM does not play well
watch_unit:
	stz <run_error
	stz <p_rate
	lda #1
	jsr .length
	lda <s_factor
	pha
	lda <s_factor + 1
	pha
	lda #9
	jsr .length
	pla
	sta <s_other + 1
	pla
	sta <s_other
	lda <s_factor
	sec
	sbc <s_other
	sta <w_unit
	lda <s_factor + 1
	sbc <s_other + 1
	sta <w_unit + 1
	ldx <run_error
	bne .bad
	cmp #HIGH(UNIT_MIN)
	bcc .bad
	cmp #HIGH(UNIT_MAX)
	bcc .good
.bad:
	stz <w_unit
	stz <w_unit + 1
.good:
	rts
.length:
	sta <p_length
	jsr play_start
	jsr watch_from
	WATCH_ON W_END
	lda <w_time
	sec
	sbc <w_from
	sta <s_factor
	lda <w_time + 1
	sbc <w_from + 1
	sta <s_factor + 1
	rts

; C set, and the test is BLOCKED, without a unit
unit_need:
	lda <w_unit
	ora <w_unit + 1
	clc
	bne .good
	lda #1
	ldx #ADPCM_ERROR
	jmp test_block_value
.good:
	rts

; The same if a write did not end
memory_need:
	clc
	bbr0 <a_blocked, .good
	cla
	ldx #ADPCM_ERROR
	jmp test_block_value
.good:
	rts

; The playback is ready at SOUND_PLACE + 1, with p_length bytes at the rate p_rate, and the CPU has the byte before it. The next writes go
; to another place
play_ready:
	jsr ad_reset
	lda <p_rate
	sta AD_RATE
	stz <a_low
	lda #SOUND_WRITES
	sta <a_high
	jsr ad_write
	lda #SOUND_PLACE
	sta <a_high
	jsr ad_read
	lda <p_length
	sta <a_low
	stz <a_high
	jsr ad_length
	jmp watch_start

; Plays with the stop at the end, and waits for the bit 3 of $180C
play_start:
	jsr play_ready
	lda #AD_STOP
play_control:
	sta AD_CONTROL
	WATCH_ON W_PLAY
	rts

; The same, until the first half of a byte. The limits are from it, and it is the mark 0
play_half:
	jsr play_start
	WATCH_ON W_HALF
	MARK 0
	jmp watch_from
