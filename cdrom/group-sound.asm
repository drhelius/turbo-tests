; SOUND AND SUBCODE. The track 6 has levels of 22.5 sectors from the sector LEVELS: 2048 and -2048 in the right channel in the first two, and in
; the left one in the last two

sound_ready:
	rts

sound_tests:
	TEST "CHANNELS", sound_channels
	TEST "RIGHT PLACE", sound_place
	TEST "LAST SECTOR", sound_last
	TEST "BYTE RATE", subcode_rate
	TEST "Q FRAMES", subcode_frames
	TEST "PREGAP", subcode_pregap
	TEST "INDEXES", subcode_indexes
	TEST "EMPHASIS", subcode_emphasis

LEVEL_LEFT	= LEVELS + 180
CHANNEL_SAMPLES	= 64
RATE_UNITS	= 7000

	.zp
v_low:		ds 2
v_high:		ds 2
v_right:	ds 1
v_changes:	ds 1
v_first:	ds 2
v_last:		ds 2
v_seen:		ds 1
v_good:		ds 1
v_next:		ds 1
v_wrong:	ds 1
v_places:	ds 1
v_count:	ds 2

	.bss
v_clock:	ds 6

	.code

; The left channel has 2048 here and the right one has 1. The samples have a gain of about 0.9. The value and its channel stay until the next
; write to $1805, also while the audio changes to the next level, -2048
sound_channels:
	PLAY LEVEL_LEFT, LEVEL_LEFT + 44, 3
	jsr stamp_take
.start:
	jsr samples_take
	lda <n_left + 1
	bmi .quiet
	cmp #HIGH(1024)
	bcs .loud
.quiet:
	jsr stamp_elapsed
	cpx #HIGH(7000)
	bcc .start
.loud:
	lda #140
	jsr clock_long
	lda #$FF
	sta <v_low
	lda #$7F
	sta <v_low + 1
	stz <v_high
	stz <v_high + 1
	stz <v_right
	stz <v_changes
	stz <v_seen
	stz <p_index
.sample:
	jsr sample_take
	cmp #0
	beq .right
	inc <v_seen
	lda <n_value
	cmp <v_low
	lda <n_value + 1
	sbc <v_low + 1
	bcs .not_low
	lda <n_value
	sta <v_low
	lda <n_value + 1
	sta <v_low + 1
.not_low:
	lda <v_high
	cmp <n_value
	lda <v_high + 1
	sbc <n_value + 1
	bcs .kept
	lda <n_value
	sta <v_high
	lda <n_value + 1
	sta <v_high + 1
	bra .kept
.right:
	lda <n_value + 1
	bne .not_small
	lda <n_value
	cmp #17
	bcc .kept
	bra .loud_right
.not_small:
	cmp #$FF
	bne .loud_right
	lda <n_value
	cmp #$F0
	bcs .kept
.loud_right:
	inc <v_right
.kept:
	ldx #4
.again:
	lda #10
	jsr delay
	lda CD_SAMPLE
	cmp <n_value
	bne .change
	lda CD_SAMPLE + 1
	cmp <n_value + 1
	bne .change
	lda CD_FLAGS
	and #FLAG_CHANNEL
	cmp <n_channel
	beq .same
.change:
	lda #1
	sta <v_changes
.same:
	dex
	bne .again
	lda <p_index
	and #7
	inc a
	jsr delay
	inc <p_index
	lda <p_index
	cmp #CHANNEL_SAMPLES
	bne .sample
	lda <v_seen
	sta <value
	stz <value + 1
	CHECK_RANGE 8, CHANNEL_SAMPLES - 8
	tii v_low, value, 2
	CHECK_RANGE 1600, 2100
	tii v_high, value, 2
	CHECK_RANGE 1600, 2100
	lda <v_right
	CHECK 0
	lda <v_changes
	CHECK 0
	stz <p_index
.left:
	jsr sample_take
	cmp #0
	bne .held
	lda <p_index
	and #7
	inc a
	jsr delay
	dec <p_index
	bne .left
	jsr drive_error
.held:
	jsr stamp_take
	lda #LOW(2500)
	ldx #HIGH(2500)
	jsr stamp_wait
	lda CD_FLAGS
	and #FLAG_CHANNEL
	eor <n_channel
	sta <v_changes
	lda CD_SAMPLE
	eor <n_value
	ora <v_changes
	sta <v_changes
	lda CD_SAMPLE + 1
	eor <n_value + 1
	ora <v_changes
	beq .equal
	lda #1
.equal:
	CHECK 0
	jsr samples_take
	tii n_left, value, 2
	CHECK_RANGE 65536 - 2100, 65536 - 1600
	rts

; A units, up to 255
clock_long:
	lsr a
	pha
	jsr clock_wait
	pla
	jmp clock_wait

; The samples are of the sector that $DD gives, some sectors before and after the changes between 2048 and -2048
sound_place:
	PLAY LEVELS, LEVELS + 224, 3
	stz <p_index
.place:
	ldy <p_index
	lda .places,y
	sta <v_first
	lda .places + 1,y
	sta <v_first + 1
	lda #250
	sta <v_count
.wait:
	jsr position_take
	OR_END
	jsr samples_take
	lda <q_sector
	cmp <v_first
	lda <q_sector + 1
	sbc <v_first + 1
	bcs .there
	dec <v_count
	bne .wait
.there:
	lda <q_sector
	sta <value
	lda <q_sector + 1
	sta <value + 1
	lda <v_first
	clc
	adc #2
	ldx <v_first + 1
	bcc .same
	inx
.same:
	ldy #2
	jsr check_near
	lda <p_index
	cmp #4
	bcs .left
	lda <n_right
	ldx <n_right + 1
	bra .level
.left:
	lda <n_left
	ldx <n_left + 1
.level:
	sta <value
	stx <value + 1
	lda <p_index
	and #2
	bne .negative
	CHECK_RANGE 1600, 2100
	bra .next
.negative:
	CHECK_RANGE 65536 - 2100, 65536 - 1600
.next:
	inc <p_index
	inc <p_index
	lda <p_index
	cmp #8
	beq .end
	jmp .place
.end:
	rts
.places:
	dw LEVELS + 15, LEVELS + 26, LEVELS + 195, LEVELS + 206

; $D9 with its last sector in the first one of the level of 2048, and in the sector before. The level sounds one sector, or it does not. The
; level before it, -256, has 2 seconds to come, and then there are 0.4 seconds for the end
sound_last:
	lda #LOW(LEVEL_LEFT)
	ldx #HIGH(LEVEL_LEFT)
	jsr .play
	OR_END
	CHECK_RANGE 56, 110
	lda <v_count
	sta <value
	stz <value + 1
	CHECK_RANGE 32, 255
	lda #LOW(LEVEL_LEFT - 1)
	ldx #HIGH(LEVEL_LEFT - 1)
	jsr .play
	OR_END
	CHECK_RANGE 0, 25
	rts
; value = units with the level, and the level before it has to sound
.play:
	pha
	phx
	lda #LOW(LEVEL_LEFT - 12)
	ldx #HIGH(LEVEL_LEFT - 12)
	jsr audio_place
	plx
	pla
	bcs .failed
	ldy #3
	jsr audio_play
	bcs .failed
	stz <v_seen
	stz <v_count
	stz <v_first
	stz <v_first + 1
	stz <v_last
	stz <v_last + 1
	jsr stamp_take
.before:
	jsr samples_take
	lda <n_left + 1
	cmp #$FE
	beq .level
	cmp #$FF
	bne .not_level
	lda <n_left
	cmp #$C0
	bcc .level
.not_level:
	jsr stamp_elapsed
	cpx #HIGH(14000)
	bcc .before
	bra .end
.level:
	smb0 <v_seen
	jsr stamp_take
.sample:
	jsr samples_take
	jsr stamp_elapsed
	lda <n_left + 1
	bmi .next
	cmp #HIGH(1024)
	bcc .next
	lda <value
	ldx <value + 1
	sta <v_last
	stx <v_last + 1
	inc <v_count
	bne .counted
	dec <v_count
.counted:
	bbs1 <v_seen, .next
	smb1 <v_seen
	sta <v_first
	stx <v_first + 1
.next:
	lda <value + 1
	cmp #HIGH(3000)
	bcc .sample
.end:
	lda <v_seen
	and #1
	CHECK 1
	lda <v_last
	sec
	sbc <v_first
	sta <value
	lda <v_last + 1
	sbc <v_first + 1
	sta <value + 1
	clc
.failed:
	rts

; 7350 bytes in one second, with 1% of margin
subcode_rate:
	jsr drive_quiet
	OR_END
	stz <v_count
	stz <v_count + 1
	jsr subcode_next
	bcs .end
	jsr subcode_next
	bcs .end
	jsr subcode_next
	bcs .end
	jsr stamp_take
.byte:
	jsr subcode_next
	bcs .end
	inc <v_count
	bne .time
	inc <v_count + 1
.time:
	jsr stamp_elapsed
	cpx #HIGH(RATE_UNITS)
	bcc .byte
	bne .end
	cmp #LOW(RATE_UNITS)
	bcc .byte
.end:
	tii v_count, value, 2
	CHECK_RANGE 7285, 7432
	rts

; One second of the Q channel in a normal track: the frames with a good CRC and a position, the ones that have the next sector, and the ones
; with other contents. 75 complete frames fit at most, and a bad one can break two steps, so 2 * good - 76 steps have to be right. The limit
; allows four more
subcode_frames:
	PLAY AUDIO_LBA, AUDIO_LBA + 299, 3
	jsr audio_started
	stz <u_left
	stz <v_good
	stz <v_next
	stz <v_wrong
	stz v_clock
	tii v_clock, v_clock + 1, 5
	stz <v_count
	lda #HIGH(7424)
	sta <v_count + 1
.byte:
	jsr subcode_next
	bcs .end
	jsr subcode_byte
	bcc .count
	lda u_frame
	and #$0F
	cmp #1
	bne .count
	inc <v_good
	tii u_frame, u_last, 12
	lda u_frame
	eor #$01
	sta <n_temp
	lda u_frame + 1
	eor #$05
	ora <n_temp
	sta <n_temp
	lda u_frame + 2
	eor #$01
	ora <n_temp
	ora u_frame + 6
	beq .right
	inc <v_wrong
.right:
	clx
	jsr clock_next
	ldx #3
	jsr clock_next
	stz <v_places
	ldx #2
.compare:
	lda v_clock,x
	eor u_frame + 3,x
	ora <v_places
	sta <v_places
	lda v_clock + 3,x
	eor u_frame + 7,x
	ora <v_places
	sta <v_places
	dex
	bpl .compare
	lda <v_places
	bne .keep
	inc <v_next
.keep:
	tii u_frame + 3, v_clock, 3
	tii u_frame + 7, v_clock + 3, 3
.count:
	lda <v_count
	bne .low
	dec <v_count + 1
	bmi .end
.low:
	dec <v_count
	bra .byte
.end:
	lda <v_good
	sta <value
	stz <value + 1
	CHECK_RANGE 60, 76
	lda <v_next
	sta <value
	stz <value + 1
	lda #76
	sta <last
	stz <last + 1
	lda <v_good
	asl a
	sec
	sbc #80
	bcs .limit
	cla
.limit:
	clx
	jsr check_range
	lda <v_wrong
	CHECK 0
	jsr frame_sectors
	jsr start_value
	CHECK_CYCLES AUDIO_START
	rts

; One sector more in a time of v_clock, 0 the one in the track and 3 the one in the disc
clock_next:
	sed
	lda v_clock + 2,x
	clc
	adc #1
	cmp #$75
	bne .frame
	lda v_clock + 1,x
	clc
	adc #1
	cmp #$60
	bne .second
	lda v_clock,x
	clc
	adc #1
	sta v_clock,x
	cla
.second:
	sta v_clock + 1,x
	cla
.frame:
	sta v_clock + 2,x
	cld
	rts

; The last frame in the place of the answer of $DD
frame_sectors:
	tii u_last, d_reply + 1, 6
	tii u_last + 7, d_reply + 7, 3
	jmp position_sectors

; Waits for a good frame with a position. C set if it does not come in one second
frame_take:
	stz <u_left
	stz <v_count
	lda #HIGH(7424)
	sta <v_count + 1
.byte:
	jsr subcode_next
	bcs .end
	jsr subcode_byte
	bcc .count
	lda u_frame
	and #$0F
	cmp #1
	beq .good
.count:
	lda <v_count
	bne .low
	dec <v_count + 1
	bmi .late
.low:
	dec <v_count
	bra .byte
.late:
	jsr drive_error
	sec
.end:
	rts
.good:
	clc
	rts

; The control, the track and the index of the last $DD: PLACE_CHECK control, track, index
PLACE_CHECK	.macro
	jsr position_take
	OR_END
	lda d_reply + 1
	CHECK \1
	lda d_reply + 2
	CHECK \2
	lda d_reply + 3
	CHECK \3
	.endm

; The pregap of the track 8 is already of this track, and its time goes down to the start
subcode_pregap:
	PLACE 61050
	PLACE_CHECK $01, $08, $00
	lda <q_sector
	clc
	adc <q_relative
	sta <value
	lda <q_sector + 1
	adc <q_relative + 1
	sta <value + 1
	CHECK_CYCLES 61117
	PLACE 61140
	PLACE_CHECK $01, $08, $01
	jsr start_value
	CHECK_CYCLES 61117
	rts

; The indexes 01, 02 and 03 of the track 4, and the time in the track always counts from the index 01
subcode_indexes:
	PLACE 17310
	PLACE_CHECK $01, $04, $01
	jsr start_value
	CHECK_CYCLES 15817
	PLACE 17340
	PLACE_CHECK $01, $04, $02
	jsr start_value
	CHECK_CYCLES 15817
	PLACE 18100
	PLACE_CHECK $01, $04, $03
	jsr start_value
	CHECK_CYCLES 15817
	rts

; The track 7 has pre-emphasis: the control is $11 in $DD and in the Q channel, but $DE gives the type 0
subcode_emphasis:
	PLACE 58100
	PLACE_CHECK $11, $07, $01
	COMMAND .contents
	lda #4
	jsr reply_need
	OR_END
	lda d_reply + 3
	CHECK $00
	jsr frame_take
	OR_END
	lda u_frame
	CHECK $11
	lda u_frame + 1
	CHECK $07
	rts
.contents:
	db $DE, $02, $07, $00, $00, $00, $00, $00, $00, $00
