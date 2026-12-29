; COMMANDS

commands_ready:
	rts

commands_tests:
	TEST "PHASES", commands_phases
	TEST "CONTENTS", commands_contents
	TEST "NO TRACK", commands_none
	TEST "WRONG ORDER", commands_order
	TEST "STATES", commands_states
	TEST "NEW SELECTION", commands_new

; The commands. The audio is in the track 5, in a silent part
FAR_LBA		= 29900

	.zp
c_index:	ds 1
c_high:		ds 1

	.code

command_ready:
	db $00, $00, $00, $00, $00, $00
command_first:
	db $DE, $00, $00, $00, $00, $00, $00, $00, $00, $00
command_last:
	db $DE, $01, $00, $00, $00, $00, $00, $00, $00, $00
command_wait:
	db $D8, $00, $00, $00, HIGH(AUDIO_LBA), LOW(AUDIO_LBA), $00, $00, $00, $00
command_far:
	db $D8, $00, $00, $00, HIGH(FAR_LBA), LOW(FAR_LBA), $00, $00, $00, $00
command_play:
	db $D8, $01, $00, $00, HIGH(AUDIO_LBA), LOW(AUDIO_LBA), $00, $00, $00, $00
command_long:
	db $D9, $03, $00, $00, HIGH(AUDIO_LBA + 900), LOW(AUDIO_LBA + 900), $00, $00, $00, $00
command_short:
	db $D9, $03, $00, $00, HIGH(AUDIO_LBA + 14), LOW(AUDIO_LBA + 14), $00, $00, $00, $00

; The phases with a request, their bytes, and the bus free at the end
commands_phases:
	stz <c_high
	COMMAND command_ready
	lda #2
	ldx #0
	jsr .check
	COMMAND command_first
	lda #3
	ldx #4
	jsr .check
	COMMAND command_position
	lda #3
	ldx #10
	jsr .check
	SECTOR DISC_FIRST
	lda #1
	jsr read_build
	COMMAND d_block
	lda <d_count + 1
	CHECK HIGH(2048)
	lda #HIGH(2048)
	sta <c_high
	lda #3
	ldx #0
.check:
	stx <c_index
	pha
	lda <d_result
	CHECK DRIVE_OK
	lda <d_phases
	plx
	phx
	jsr check_byte
	pla
	cmp #2
	beq .status
	lda d_order
	CHECK KIND_DATA
	lda d_order + 1
	CHECK KIND_STATUS
	lda d_order + 2
	CHECK KIND_MESSAGE
	bra .bytes
.status:
	lda d_order
	CHECK KIND_STATUS
	lda d_order + 1
	CHECK KIND_MESSAGE
.bytes:
	tii d_count, value, 2
	lda <c_index
	ldx <c_high
	jsr check_cycles
	lda <d_status
	CHECK $00
	lda <d_message
	CHECK $00
	jsr bus_look
	and #BUS_BSY + BUS_REQ
	CHECK $00
	rts

; Checks the last answer: its number of bytes has to be A, or it is $FF if the command did not end well, and the bytes are the ones of s_pointer
reply_check:
	sta <c_index
	tax
	lda <d_result
	ora <d_status
	ora <d_count + 1
	beq .good
	lda #$FF
	bra .count
.good:
	lda <d_count
.count:
	jsr check_byte
	cly
.byte:
	lda [s_pointer],y
	tax
	lda d_reply,y
	phy
	jsr check_byte
	ply
	iny
	cpy <c_index
	bne .byte
	rts

REPLY	.macro
	lda #LOW(\1)
	sta <s_pointer
	lda #HIGH(\1)
	sta <s_pointer + 1
	lda #\2
	jsr reply_check
	.endm

; First and last track, the end of the disc, and the start and the type of the 11 tracks
commands_contents:
	COMMAND command_first
	REPLY .first, 4
	COMMAND command_last
	REPLY .last, 4
	stz <p_index
.track:
	ldx <p_index
	lda .numbers,x
	jsr track_command
	lda <p_index
	asl a
	asl a
	clc
	adc #LOW(.tracks)
	sta <s_pointer
	lda #HIGH(.tracks)
	adc #0
	sta <s_pointer + 1
	lda #4
	jsr reply_check
	inc <p_index
	lda <p_index
	cmp #11
	bne .track
	rts
.first:
	db $01, $11, $00, $00
.last:
	db $15, $18, $58, $00
.numbers:
	db $01, $02, $03, $04, $05, $06, $07, $08, $09, $10, $11
.tracks:
	db $00, $02, $00, $00
	db $00, $49, $65, $04
	db $03, $20, $65, $00
	db $03, $32, $67, $00
	db $05, $32, $67, $00
	db $12, $12, $67, $00
	db $12, $54, $67, $00
	db $13, $36, $67, $00
	db $13, $52, $67, $00
	db $14, $04, $67, $00
	db $14, $22, $12, $04

; $DE with the track A
track_command:
	pha
	tii command_first, d_block, 10
	lda #$02
	sta d_block + 1
	pla
	sta d_block + 2
	COMMAND d_block
	rts

; Tracks that do not exist: status $02, no data, and the explanation of the error
commands_none:
	stz <p_index
.track:
	ldx <p_index
	lda .numbers,x
	jsr track_command
	lda <d_result
	CHECK DRIVE_OK
	lda <d_status
	CHECK $02
	CHECK_COUNT d_count, 0
	COMMAND command_sense
	REPLY .sense, 10
	inc <p_index
	lda <p_index
	cmp #5
	bne .track
	rts
.numbers:
	db $00, $12, $1A, $99, $AA
.sense:
	db $70, $00, $05, $00, $00, $00, $00, $02, $00, $21

ORDER	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	ldy #\2
	jsr order_check
	OR_END
	.endm

; $DA and $D9 where they are possible and where they are not, and the key and the code of the error
commands_order:
	NEED command_wait
	OR_END
	ORDER command_pause, $02
	ORDER command_long, $00
	jsr audio_started
	ORDER command_long, $00
	ORDER command_pause, $00
	ORDER command_pause, $02
	ORDER command_long, $02
	NEED command_wait
	OR_END
	NEED command_short
	OR_END
	jsr audio_ended
	OR_END
	ORDER command_pause, $02
	ORDER command_long, $02
	READ_NUMBERED DISC_FIRST, 1
	OR_END
	ORDER command_pause, $02
.end:
	rts

; Y = the status that it has to give
order_check:
	sty <c_index
	jsr drive_command
	lda <d_result
	CHECK DRIVE_OK
	lda <d_status
	ldx <c_index
	jsr check_byte
	lda <c_index
	beq .end
	COMMAND command_sense
	lda #10
	jsr reply_need
	OR_END
	lda d_reply + 2
	CHECK $05
	lda d_reply + 9
	CHECK $2C
.end:
	clc
	rts

STATE	.macro
	COMMAND command_position
	lda #10
	jsr reply_need
	OR_END
	lda d_reply
	CHECK \1
	.endm

; The first byte of $DD: 0 playing, 1 after $DA, 2 in the pause of $D8, 3 stopped
commands_states:
	READ_NUMBERED DISC_FIRST, 1
	OR_END
	STATE $03
	NEED command_wait
	OR_END
	STATE $02
	NEED command_long
	OR_END
	jsr audio_started
	STATE $00
	NEED command_pause
	OR_END
	STATE $03
	lda #127
	jsr clock_wait
	lda #127
	jsr clock_wait
	lda #127
	jsr clock_wait
	lda #127
	jsr clock_wait
	STATE $01
	NEED command_wait
	OR_END
	NEED command_short
	OR_END
	jsr audio_ended
	OR_END
	STATE $03
.end:
	rts

; A new command during the movement of $D8. The movement continues, and the drive is in pause later, without the status of the old command. The
; movement can need more than two seconds, so it looks at the state until 5 seconds
commands_new:
	NEED command_wait
	OR_END
	COMMAND_SEND command_far
	OR_JUMP test_block
	lda #127
	jsr clock_wait
	jsr bus_look
	and #BUS_BSY + BUS_REQ
	CHECK BUS_BSY
	smb0 <d_force
	COMMAND command_wrong
	lda <d_result
	CHECK DRIVE_OK
	lda <d_status
	CHECK $02
	COMMAND command_position
	lda <d_status
	CHECK $00
	lda #10
	jsr reply_need
	OR_END
	lda d_reply
	CHECK $03
	ldx #112
	jsr bus_quiet
	CHECK $00
	lda #6
	sta <p_index
.wait:
	COMMAND command_position
	lda #10
	jsr reply_need
	OR_END
	lda d_reply
	cmp #$02
	beq .pause
	dec <p_index
	beq .pause
	ldx #28
	jsr bus_quiet
	cmp #0
	beq .wait
.pause:
	lda d_reply
	CHECK $02
	jsr position_sectors
	jsr position_far
	CHECK_RANGE 1, 20
.end:
	rts

; value = sectors from the position of the last $DD to FAR_LBA
position_far:
	lda #LOW(FAR_LBA)
	sec
	sbc <q_sector
	sta <value
	lda #HIGH(FAR_LBA)
	sbc <q_sector + 1
	sta <value + 1
	rts
