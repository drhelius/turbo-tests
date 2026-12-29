; CD AUDIO. All of it is in a silent part of the track 5

audio_ready:
	rts

audio_tests:
	TEST "POSITION", audio_position
	TEST "END MODES", audio_modes
	TEST "PAUSE", audio_pause
	TEST "LATE STATUS", audio_late
	TEST "CUT ANSWER", audio_cut
	TEST "NO STATUS", audio_cancel
	TEST "REPEAT", audio_repeat

PAUSE_POSITIONS	= 40
CUT_LBA		= AUDIO_START + 50
CUT_BEFORE	= 8

	.zp
e_last:		ds 2
e_forward:	ds 1
e_back:		ds 1
e_mode:		ds 1
e_near:		ds 1
e_far:		ds 1
e_jump:		ds 1

	.code

AUDIO_STATE	.macro
	jsr position_take
	OR_END
	lda d_reply
	CHECK \1
	.endm

; The nine bytes of the Q channel after the state, and the time in the track counts from its start. Then the position advances with the time,
; after some milliseconds, 0.1 seconds and one second, and not with the commands
audio_position:
	PLAY AUDIO_LBA, AUDIO_LBA + 899, 3
	jsr audio_started
	AUDIO_STATE $00
	lda d_reply + 1
	CHECK $01
	lda d_reply + 2
	CHECK $05
	lda d_reply + 3
	CHECK $01
	jsr start_value
	CHECK_CYCLES AUDIO_START
	lda #20
	ldx #0
	jsr .advance
	OR_END
	lda #LOW(700)
	ldx #HIGH(700)
	jsr .advance
	OR_END
	lda #LOW(7000)
	ldx #HIGH(7000)
.advance:
	pha
	lda <q_sector
	sta <e_last
	lda <q_sector + 1
	sta <e_last + 1
	lda <n_stamp
	sta <n_left
	lda <n_stamp + 1
	sta <n_left + 1
	pla
	jsr stamp_wait
	jsr position_take
	OR_END
	lda <n_left
	sta <n_stamp
	lda <n_left + 1
	sta <n_stamp + 1
	jsr stamp_last
	jsr units_sectors
	pha
	jsr sector_advance
	pla
	ldy #2
	jsr check_near
	jsr stamp_take
	clc
	rts

; value = sector of the start of the track in the last $DD
start_value:
	lda <q_sector
	sec
	sbc <q_relative
	sta <value
	lda <q_sector + 1
	sbc <q_relative + 1
	sta <value + 1
	rts

; value = sectors from e_last to the last $DD. It keeps X
sector_advance:
	lda <q_sector
	sec
	sbc <e_last
	sta <value
	lda <q_sector + 1
	sbc <e_last + 1
	sta <value + 1
	rts

END_MODE	.macro
	PLACE AUDIO_LBA
	lda #LOW(AUDIO_LBA + \1 - 1)
	ldx #HIGH(AUDIO_LBA + \1 - 1)
	ldy #\2
	jsr audio_send
	OR_END
	jsr audio_wait_bus
	OR_END
	jsr stamp_elapsed
	CHECK_RANGE \3, \4
	lda <d_bus
	cmp #BUS_BSY + BUS_REQ + KIND_STATUS
	beq .status\@
	CHECK BUS_BSY + BUS_REQ + KIND_STATUS
	rts
.status\@:
	lda CD_DATA
	CHECK $00
	jsr drive_rest
	lda <d_result
	beq .done\@
	CHECK DRIVE_OK
	rts
.done\@:
	jsr stamp_elapsed
	tii value, data + \5, 2
	lda <d_phases
	sta <data + \6
	lda <d_status
	sta <data + \6 + 1
	lda <d_message
	sta <data + \6 + 2
	.endm

END_ANSWER	.macro
	lda <data + \1
	CHECK 2
	lda <data + \1 + 1
	CHECK $00
	lda <data + \1 + 2
	CHECK $00
	.endm

audio_modes:
	END_MODE 75, 2, 6950, 10500, 0, 6
	AUDIO_STATE $03
	END_MODE 150, 2, 13940, 17500, 2, 9
	AUDIO_STATE $03
	END_MODE 150, 3, 1, 700, 4, 12
	tii n_stamp, e_last, 2
	jsr audio_started
	AUDIO_STATE $00
	jsr audio_ended
	OR_END
	tii e_last, n_stamp, 2
	jsr stamp_last
	CHECK_RANGE 13940, 18000
	lda d_reply
	CHECK $03
	tii data, value, 2
	CHECK_RANGE 6950, 10500
	tii data + 2, value, 2
	CHECK_RANGE 13940, 17500
	tii data + 4, value, 2
	CHECK_RANGE 1, 700
	END_ANSWER 6
	END_ANSWER 9
	END_ANSWER 12
	rts

; In the pause of $D8 the disc turns, so the pickup reads the last sectors before the place, goes back and reads them again. The first pass
; can be different, so it waits for 0.4 seconds. The movement has to be the one of a spiral: some sectors forward one by one, and one jump back
audio_pause:
	PLACE AUDIO_LBA
	jsr audio_started
	stz <e_forward
	stz <e_back
	stz <e_far
	stz <e_jump
	lda #$FF
	sta <e_near
	lda #PAUSE_POSITIONS
	sta <p_index
	AUDIO_STATE $02
.next:
	lda <q_sector
	sta <e_last
	lda <q_sector + 1
	sta <e_last + 1
	jsr position_take
	OR_END
	lda #LOW(AUDIO_LBA)
	sec
	sbc <q_sector
	sta <value
	lda #HIGH(AUDIO_LBA)
	sbc <q_sector + 1
	sta <value + 1
	CHECK_RANGE 3, 17
	lda <value
	cmp <e_near
	bcs .not_near
	sta <e_near
.not_near:
	cmp <e_far
	bcc .not_far
	sta <e_far
.not_far:
	jsr sector_advance
	bmi .back
	ora <value
	beq .count
	inc <e_forward
	bra .count
.back:
	inc <e_back
	cla
	sec
	sbc <value
	cmp <e_jump
	bcc .count
	sta <e_jump
.count:
	dec <p_index
	bne .next
	lda <e_forward
	sta <value
	stz <value + 1
	CHECK_RANGE 10, PAUSE_POSITIONS
	lda <e_back
	sta <value
	stz <value + 1
	CHECK_RANGE 1, PAUSE_POSITIONS / 2
	lda <e_far
	sec
	sbc <e_near
	sta <value
	stz <value + 1
	CHECK_RANGE 5, 14
	lda <e_jump
	sta <value
	stz <value + 1
	CHECK_RANGE 4, 14
	AUDIO_STATE $02
	rts

; value = sectors that are left in 150 sectors from X:A
left_value:
	clc
	adc #150
	bcc .same
	inx
.same:
	sec
	sbc <q_sector
	sta <value
	txa
	sbc <q_sector + 1
	sta <value + 1
	rts

; A $DD takes the bus from the $D9 with the mode 2. At the end of the audio the drive takes the free bus and gives the status of the $D9
audio_late:
	PLAY AUDIO_LBA, AUDIO_LBA + 149, 2
	jsr audio_started
	TAKE
	OR_END
	COMMAND command_position
	jsr stamp_take
	lda <d_status
	CHECK $00
	lda #10
	jsr reply_need
	OR_END
	jsr position_sectors
	lda d_reply
	CHECK $00
	lda #LOW(AUDIO_LBA)
	ldx #HIGH(AUDIO_LBA)
	jsr left_value
	lda <value
	sta <e_last
	lda <value + 1
	sta <e_last + 1
.wait:
	jsr bus_look
	and #BUS_BSY + BUS_REQ
	cmp #BUS_BSY + BUS_REQ
	beq .taken
	jsr stamp_elapsed
	cpx #HIGH(20000)
	bcc .wait
	jmp drive_error
.taken:
	jsr stamp_elapsed
	jsr units_sectors
	sta <value
	stx <value + 1
	lda <e_last
	ldx <e_last + 1
	ldy #3
	jsr check_near
	lda <d_bus
	and #BUS_KIND
	CHECK KIND_STATUS
	lda <d_bus
	and #BUS_KIND
	cmp #KIND_STATUS
	bne .end
	jsr drive_clear
	jsr drive_rest
	lda <d_phases
	CHECK 2
	lda <d_status
	CHECK $00
	lda <d_message
	CHECK $00
	ldx #10
	jsr bus_quiet
	CHECK $00
	AUDIO_STATE $03
.end:
	rts

; A $DD has its byte 5 on the bus at the end of the audio. With the mode 2, the bus goes to the status with that byte still there, and then
; comes the status. With the mode 3, the $DD ends well
audio_cut:
	lda #2
	jsr .run
	OR_END
	CHECK BUS_BSY + BUS_REQ + KIND_STATUS
	lda CD_DATA
	CHECK $02
	jsr .take
	OR_END
	CHECK BUS_BSY + BUS_REQ + KIND_STATUS
	lda CD_DATA
	CHECK $00
	jsr .take
	OR_END
	CHECK BUS_BSY + BUS_REQ + KIND_MESSAGE
	lda CD_DATA
	CHECK $00
	jsr .take
	OR_END
	and #BUS_BSY
	CHECK $00
	lda #3
	jsr .run
	OR_END
	CHECK BUS_BSY + BUS_REQ + KIND_DATA
	lda CD_DATA
	CHECK $02
	jsr drive_clear
	jsr drive_rest
	CHECK_COUNT d_count, 5
	lda <d_status
	CHECK $00
	rts
.take:
	jsr bus_acknowledge
	OR_JUMP drive_error
	jmp audio_wait_bus

; A = the signals when they change, or 0.3 seconds after the byte
.run:
	sta <e_mode
	PLACE CUT_LBA
	lda #LOW(CUT_LBA + 149)
	ldx #HIGH(CUT_LBA + 149)
	ldy <e_mode
	jsr audio_play
	OR_END
	jsr audio_started
	lda <e_mode
	cmp #2
	bne .free
	TAKE
	OR_END
.free:
	jsr position_take
	OR_END
	lda #LOW(CUT_LBA - CUT_BEFORE)
	ldx #HIGH(CUT_LBA - CUT_BEFORE)
	jsr left_value
	lda <value
	ldx <value + 1
	jsr sectors_units
	jsr stamp_wait
	COMMAND_SEND command_position
	bcs .blocked
	lda #5
	sta <p_index
.byte:
	jsr audio_wait_bus
	OR_END
	jsr bus_acknowledge
	OR_JUMP drive_error
	dec <p_index
	bne .byte
	jsr audio_wait_bus
	OR_END
	CHECK BUS_BSY + BUS_REQ + KIND_DATA
	lda CD_DATA
	CHECK $02
	jsr stamp_take
.look:
	jsr bus_look
	cmp #BUS_BSY + BUS_REQ + KIND_DATA
	bne .change
	jsr stamp_elapsed
	cpx #HIGH(2100)
	bcc .look
.change:
	jmp audio_wait_bus
.blocked:
	jmp test_block

; A READ and a $DA remove the status that the $D9 with the mode 2 has for the end of its audio
audio_cancel:
	PLAY AUDIO_LBA, AUDIO_LBA + 149, 2
	jsr audio_started
	TAKE
	OR_END
	COMMAND command_position
	lda <d_status
	CHECK $00
	lda #10
	jsr reply_need
	OR_END
	READ_NUMBERED DISC_FIRST, 3
	OR_END
	CHECK_COUNT r_count, 3
	CHECK_COUNT r_good, 3
	ldx #110
	jsr bus_quiet
	CHECK $00
	PLAY AUDIO_LBA, AUDIO_LBA + 149, 2
	jsr audio_started
	TAKE
	OR_END
	COMMAND command_pause
	lda <d_status
	CHECK $00
	ldx #110
	jsr bus_quiet
	CHECK $00
	AUDIO_STATE $01
	rts

; The mode 1 with 30 sectors. At the end of each pass there is a request of data with the byte 0. The next pass starts after some turns of the
; disc, 163 ms or more, and it does not wait for the ACK. The last ACK comes 0.45 seconds late, before the shortest pass ends, 0.56 seconds. If
; the audio waited for it, the next request would need at least a second
audio_repeat:
	PLAY AUDIO_LBA, AUDIO_LBA + 29, 1
	jsr .request
	OR_END
	CHECK_RANGE 2750, 6500
	jsr bus_acknowledge
	OR_JUMP drive_error
	jsr .request
	OR_END
	CHECK_RANGE 3500, 7000
	lda #LOW(3150)
	ldx #HIGH(3150)
	jsr stamp_wait
	jsr bus_acknowledge
	OR_JUMP drive_error
	jsr audio_wait_bus
	OR_END
	cmp #BUS_BSY + BUS_REQ + KIND_DATA
	bne .none
	lda CD_DATA
	bne .none
	jsr stamp_elapsed
	bra .third
.none:
	stz <value
	stz <value + 1
.third:
	CHECK_RANGE 3500, 7000
	TAKE
	OR_END
	COMMAND command_pause
	rts
.request:
	jsr audio_wait_bus
	OR_END
	CHECK BUS_BSY + BUS_REQ + KIND_DATA
	lda CD_DATA
	CHECK $00
	lda CD_FLAGS
	and #FLAG_STATUS + FLAG_DATA
	CHECK FLAG_DATA
	jsr stamp_elapsed
	jsr stamp_take
	clc
	rts

audio_wait_bus:
	jsr bus_wait
	bcc .end
	jmp drive_error
.end:
	rts
