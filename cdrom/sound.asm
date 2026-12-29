; The commands of the CD audio, its samples and the Q channel of the subcode

AUDIO_LBA	= 24900
AUDIO_START	= 24817
LEVELS		= 54967
SUBCODE_MARK	= $FD

	.zp
n_stamp:	ds 2
n_from:		ds 2
n_value:	ds 2
n_left:		ds 2
n_right:	ds 2
n_channel:	ds 1
n_temp:		ds 1
n_index:	ds 1
u_left:		ds 1
u_byte:		ds 1
u_bit:		ds 1
u_crc:		ds 2

	.bss
u_frame:	ds 12
u_last:		ds 12

	.code

; $D8 with pause at a sector, and the test ends if it cannot
PLACE	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	jsr audio_place
	OR_END
	.endm

; PLAY first, last, mode: $D8 with pause and then $D9. With the mode 3 it waits for the status, and with the others it only sends the
; command. n_stamp is the time of its last byte
PLAY	.macro
	PLACE \1
	lda #LOW(\2)
	ldx #HIGH(\2)
	ldy #\3
	jsr audio_play
	OR_END
	.endm

audio_block:
	sta d_block + 5
	stx d_block + 4
	stz d_block + 1
	stz d_block + 2
	stz d_block + 3
	stz d_block + 6
	stz d_block + 7
	stz d_block + 8
	stz d_block + 9
	rts

audio_place:
	jsr audio_block
	lda #$D8
	sta d_block
	NEED d_block
	rts

audio_send:
	jsr audio_block
	sty d_block + 1
	lda #$D9
	sta d_block
	COMMAND_SEND d_block
	OR_JUMP test_block
	jsr stamp_take
	clc
	rts

audio_play:
	jsr audio_send
	OR_END
	lda d_block + 1
	cmp #$03
	bne .good
	jsr drive_rest
	lda <d_result
	bne .blocked
	lda <d_status
	bne .explain
.good:
	clc
	rts
.explain:
	jmp drive_explain
.blocked:
	jmp test_block

stamp_take:
	jsr clock_read
	lda <k_now
	sta <n_stamp
	lda <k_now + 1
	sta <n_stamp + 1
	rts

; value = units since n_stamp, and X:A too
stamp_elapsed:
	jsr clock_read
stamp_last:
	lda <k_now
	sec
	sbc <n_stamp
	sta <value
	lda <k_now + 1
	sbc <n_stamp + 1
	sta <value + 1
	tax
	lda <value
	rts

; Waits until X:A units after n_stamp
stamp_wait:
	sta <n_from
	stx <n_from + 1
.wait:
	jsr stamp_elapsed
	cmp <n_from
	txa
	sbc <n_from + 1
	bcc .wait
	rts

; The sectors of the time in value
units_sectors:
	lda <value
	ldx <value + 1
	ldy #0
	bra units_scale
; The time of X:A sectors, 93.22 units each one
sectors_units:
	ldy #2
units_scale:
	sta <s_factor
	stx <s_factor + 1
	lda .numbers,y
	sta <s_other
	lda .numbers + 1,y
	sta <s_other + 1
	lda .numbers + 2,y
	sta <s_divisor
	lda .numbers + 3,y
	sta <s_divisor + 1
	jmp scale
.numbers:
	dw 100, 9322, 100

; $DD, with its sectors in q_sector and q_relative. n_stamp is the time of its end. C set if the answer is not complete
position_take:
	COMMAND command_position
	jsr stamp_take
	lda #10
	jsr reply_need
	OR_END
	jsr position_sectors
	clc
	rts

; value has to be X:A, with a margin of Y
check_near:
	sty <n_temp
	pha
	clc
	adc <n_temp
	sta <last
	txa
	adc #0
	sta <last + 1
	pla
	sec
	sbc <n_temp
	bcs .same
	dex
	cpx #$FF
	bne .same
	cla
	clx
.same:
	jmp check_range

; Asks for a sample: n_value, and A = 2 if it is of the left channel. The wait before the read is longer than the 44 cycles that it needs
sample_take:
	sta CD_SAMPLE
	lda #8
	jsr delay
	lda CD_SAMPLE
	sta <n_value
	lda CD_SAMPLE + 1
	sta <n_value + 1
	lda CD_FLAGS
	and #FLAG_CHANNEL
	sta <n_channel
	rts

; One sample of each channel, n_left and n_right. If one does not come in 64 tries, the next check shows TIME
samples_take:
	stz <n_temp
	ldx #64
.next:
	jsr sample_take
	tay
	beq .right
	lda <n_value
	sta <n_left
	lda <n_value + 1
	sta <n_left + 1
	smb0 <n_temp
	bra .count
.right:
	lda <n_value
	sta <n_right
	lda <n_value + 1
	sta <n_right + 1
	smb1 <n_temp
.count:
	lda <n_temp
	cmp #3
	beq .end
	txa
	and #7
	inc a
	jsr delay
	dex
	bne .next
	jmp drive_error
.end:
	rts

; A byte of the subcode. C set if it completes a frame with a good CRC. The frame starts after the second mark, and the bit 6 of the next 96
; bytes is the Q channel
subcode_byte:
	cmp #SUBCODE_MARK
	beq .mark
	ldx <u_left
	beq .end
	asl a
	asl a
	cla
	ror a
	sta <u_bit
	asl a
	rol <u_byte
	lda <u_bit
	eor <u_crc + 1
	sta <u_bit
	asl <u_crc
	rol <u_crc + 1
	bbr7 <u_bit, .same
	lda <u_crc
	eor #$21
	sta <u_crc
	lda <u_crc + 1
	eor #$10
	sta <u_crc + 1
.same:
	dec <u_left
	lda <u_left
	and #7
	bne .end
	lda <u_left
	lsr a
	lsr a
	lsr a
	eor #$FF
	clc
	adc #12
	tax
	lda <u_byte
	sta u_frame,x
	lda <u_left
	bne .end
; The CRC is inverted in the disc, so all the 96 bits give this number
	lda <u_crc
	cmp #$0F
	bne .end
	lda <u_crc + 1
	cmp #$1D
	bne .end
	sec
	rts
.mark:
	lda #96
	sta <u_left
	stz <u_crc
	stz <u_crc + 1
.end:
	clc
	rts

; Waits for a new byte, A. C set if it does not come in 2 seconds, and the next check shows TIME
subcode_next:
	lda CD_FLAGS
	and #FLAG_SUBCODE
	beq .late
.read:
	lda CD_SUBCODE
	clc
	rts
.late:
	jsr clock_mark
.wait:
	lda CD_FLAGS
	and #FLAG_SUBCODE
	bne .read
	jsr clock_elapsed
	cmp #HIGH(14000)
	bcc .wait
	jsr drive_error
	sec
	rts
