; The clock of the tests, and the commands of the drive
;
; The clock is the timer with its interrupt disabled. A unit is 1024 CPU cycles, about 143 microseconds, and clock_read has to run at
; least once every 128 units

DRIVE_OK	= 0
DRIVE_BUSY	= 1
DRIVE_LATE	= 2
DRIVE_PHASE	= 3
DRIVE_LENGTH	= 4
LIMIT_BUS	= 35000
SELECT_TRIES	= 250
REPLY_SIZE	= 16
NO_REPLY	= $EE
LOOK_TRIES	= 32

	.zp
k_last:		ds 1
k_wraps:	ds 2
k_now:		ds 2
k_mark:		ds 2
k_delay:	ds 2
d_from:		ds 2
d_command:	ds 2
d_length:	ds 1
d_result:	ds 1
d_status:	ds 1
d_message:	ds 1
d_bus:		ds 1
d_count:	ds 2
d_phases:	ds 1
d_try:		ds 1
d_hook:		ds 2
d_force:	ds 1
d_turns:	ds 2
q_sector:	ds 2
q_relative:	ds 2

	.bss
d_reply:	ds REPLY_SIZE
d_order:	ds 8
d_block:	ds 10

	.code

; COMMAND list: sends the bytes of the list, 6 or 10, and does all the phases. A has the result
COMMAND	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	jsr drive_command
	.endm

; NEED list: the same with a command that the test needs. If it does not end well the test is BLOCKED, with the key and the code of the
; error, and C is set
NEED	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	jsr drive_need
	.endm

; Ends the test if C is set
OR_END	.macro
	bcc .go\@
	rts
.go\@:
	.endm

; COMMAND_SEND list: only sends it. C set if it was not possible
COMMAND_SEND	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	jsr drive_send
	.endm

; Takes the bus from a command that has not finished, with a command that does not exist. The next one is normal. If it is not possible, the test
; is BLOCKED and C is set
TAKE	.macro
	jsr drive_take
	.endm

; Jumps if C is set
OR_JUMP	.macro
	bcc .go\@
	jmp \1
.go\@:
	.endm

CHECK_COUNT	.macro
	tii \1, value, 2
	CHECK_CYCLES \2
	.endm

command_sense:
	db $03, $00, $00, $00, $0A, $00
command_position:
	db $DD, $0A, $00, $00, $00, $00, $00, $00, $00, $00
command_wrong:
	db $FF, $00, $00, $00, $00, $00, $00, $00, $00, $00
command_pause:
	db $DA, $00, $00, $00, $00, $00, $00, $00, $00, $00

clock_start:
	stz TIMER_CTRL
	lda #127
	sta TIMER_COUNT
	sta <k_last
	stz <k_wraps
	stz <k_wraps + 1
	lda #1
	sta TIMER_CTRL
	rts

; k_now has the units since clock_start. It keeps X and Y
clock_read:
	lda TIMER_COUNT
	and #$7F
	cmp <k_last
	beq .same
	bcc .same
	inc <k_wraps
	bne .same
	inc <k_wraps + 1
.same:
	sta <k_last
	eor #$7F
	asl a
	sta <k_now
	lda <k_wraps + 1
	lsr a
	lda <k_wraps
	ror a
	sta <k_now + 1
	ror <k_now
	rts

clock_mark:
	jsr clock_read
	lda <k_now
	sta <k_mark
	lda <k_now + 1
	sta <k_mark + 1
	rts

; k_delay has the units since clock_mark, and A its high byte
clock_elapsed:
	jsr clock_read
	lda <k_now
	sec
	sbc <k_mark
	sta <k_delay
	lda <k_now + 1
	sbc <k_mark + 1
	sta <k_delay + 1
	rts

; Waits A units, from 1 to 127
clock_wait:
	pha
	jsr clock_mark
	pla
	sta <d_try
.wait:
	jsr clock_elapsed
	bne .end
	lda <k_delay
	cmp <d_try
	bcc .wait
.end:
	rts

; The state of the unit before each test. The drive is reset only if a test left a command without its end
unit_reset:
	stz CD_MASK
	stz CD_FADER
	jsr ad_reset
	stz <d_hook
	stz <d_hook + 1
	stz <d_force
	bit CD_BUS
	bmi drive_reset
	rts

drive_reset:
	jsr clock_start
	stz CD_MASK
	lda #$02
	sta CD_RESET
	lda #8
	jsr clock_wait
	stz CD_RESET
	lda #100
	jsr clock_wait
	lda #100
	jmp clock_wait

; $DA, that does nothing if there is no audio
drive_stop:
	COMMAND command_pause
	jmp unit_reset

; A/X = list with the bytes of the command
drive_command:
	jsr drive_send
	bcs .end
	jsr drive_rest
.end:
	lda <d_result
	rts

; Asks for the bus and sends the command. It returns C set if it was not possible. After it, clock_elapsed counts from the last byte
drive_send:
	sta <d_command
	stx <d_command + 1
	jsr drive_clear
	stz CD_MASK
	lda [d_command]
	ldx #6
	cmp #$20
	bcc .size
	ldx #10
.size:
	stx <d_length
	bbr0 <d_force, .free
	stz <d_force
	jsr bus_take
	bcs .late
	bra .taken
.free:
	lda #DRIVE_BUSY
	bit CD_BUS
	bmi .failed
	lda #SELECT_TRIES
	sta <d_try
; The selection, and the same again every 20 milliseconds
.select:
	lda #$81
	sta CD_DATA
	sta CD_BUS
	clx
	ldy #10
.wait:
	jsr bus_look
	bmi .taken
	jsr clock_read
	dex
	bne .wait
	dey
	bne .wait
	dec <d_try
	bne .select
.late:
	jsr drive_error
	lda #DRIVE_LATE
.failed:
	sta <d_result
	sec
	rts
.taken:
	cly
.byte:
	jsr bus_wait
	bcs .late
	cmp #BUS_BSY + BUS_REQ + KIND_STATUS
	beq .sent
	cmp #BUS_BSY + BUS_REQ + KIND_COMMAND
	bne .phase
	lda [d_command],y
	sta CD_DATA
	jsr bus_acknowledge
	bcs .late
	iny
	cpy <d_length
	bne .byte
; The drive can refuse a command before its last byte
.sent:
	jsr clock_mark
	clc
	rts
.phase:
	lda #DRIVE_PHASE
	bra .failed

; The selection while the drive has the bus. The bus is free only some microseconds before the new command, so this waits for its first
; request. C set if it does not come in 0.15 seconds
bus_take:
	jsr clock_mark
	lda #$81
	sta CD_DATA
	sta CD_BUS
.wait:
	jsr bus_look
	cmp #BUS_BSY + BUS_REQ + KIND_COMMAND
	beq .new
	jsr clock_elapsed
	cmp #4
	bcc .wait
	rts
.new:
	clc
	rts

drive_need:
	jsr drive_command
	cmp #DRIVE_OK
	bne test_block
	lda <d_status
	bne drive_explain
	clc
	rts

; The key and the code of the last error are the value of the test. The routine of the data was only for the command that failed
drive_explain:
	stz <d_hook
	stz <d_hook + 1
	COMMAND command_sense
	cmp #DRIVE_OK
	bne test_block
	lda <d_status
	bne test_block
	lda #10
	jsr reply_good
	bcs reply_length
	lda d_reply + 9
	ldx d_reply + 2
	bra test_block_value

reply_length:
	lda #DRIVE_LENGTH
	sta <d_result

; The test cannot continue. The value is the key and the code of the drive, or $FF and the result of the command
test_block:
	ldx #$FF
	lda <d_result
	bne test_block_value
	lda #DRIVE_LATE
test_block_value:
	sta <value
	stx <value + 1
	stz <run_error
	inc <test_checks
	inc <test_failed
	lda <test_state
	cmp #TEST_PASS
	bne .end
	lda #TEST_BLOCKED
	sta <test_state
	lda <test_checks
	sta <test_first
	lda #FORMAT_WORD
	sta <test_format
	tii value, test_got, 2
.end:
	sec
	rts

; C set if the last command did not end well with A bytes of data
reply_good:
	eor <d_count
	ora <d_count + 1
	ora <d_result
	ora <d_status
	cmp #1
	rts

reply_need:
	jsr reply_good
	bcc .end
	lda <d_result
	bne .blocked
	lda <d_status
	beq reply_length
	jmp drive_explain
.blocked:
	jmp test_block
.end:
	rts

; The status of this command is a check of NEW SELECTION, and not here
drive_take:
	jsr bus_look
	bpl .free
	smb0 <d_force
	COMMAND command_wrong
	cmp #DRIVE_OK
	bne .failed
	clc
	rts
.free:
	lda #DRIVE_PHASE
	sta <d_result
.failed:
	jmp test_block

; Waits X times 18 ms. A = 0, or the signals if the drive takes the bus
bus_quiet:
	phx
	jsr clock_mark
.wait:
	jsr bus_look
	bmi .used
	jsr clock_elapsed
	lda <k_delay
	bpl .wait
	plx
	dex
	bne bus_quiet
	cla
	rts
.used:
	plx
	rts

; X times 18 ms
long_wait:
	lda #127
	jsr clock_wait
	dex
	bne long_wait
	rts

; The two times of the last $DD in sectors: q_sector from the start of the disc and q_relative from the index 1
position_sectors:
	ldx #4
	jsr .sectors
	sta <q_relative
	stx <q_relative + 1
	ldx #7
	jsr .sectors
	sec
	sbc #150
	sta <q_sector
	txa
	sbc #0
	sta <q_sector + 1
	rts
; ((minutes * 60) + seconds) * 75 + frames
.sectors:
	stz <d_count
	stz <d_count + 1
	lda #60
	jsr .digit
	lda #75
	jsr .digit
	lda #1
	jsr .digit
	lda <d_count
	ldx <d_count + 1
	rts
.digit:
	sta <d_try
	lda d_reply,x
	and #$F0
	lsr a
	sta <d_bus
	lsr a
	lsr a
	clc
	adc <d_bus
	sta <d_bus
	lda d_reply,x
	and #$0F
	clc
	adc <d_bus
	clc
	adc <d_count
	sta <d_count
	bcc .same
	inc <d_count + 1
.same:
	inx
	phx
	lda <d_count
	sta <k_delay
	lda <d_count + 1
	sta <k_delay + 1
	stz <d_count
	stz <d_count + 1
	ldx <d_try
.add:
	lda <d_count
	clc
	adc <k_delay
	sta <d_count
	lda <d_count + 1
	adc <k_delay + 1
	sta <d_count + 1
	dex
	bne .add
	plx
	rts

audio_started:
	ldx #22
	jmp long_wait

; Waits until the audio is not playing, 6 seconds at most
audio_ended:
	jsr clock_read
	lda <k_now
	sta <d_from
	lda <k_now + 1
	sta <d_from + 1
.wait:
	COMMAND command_position
	lda #127
	jsr clock_wait
	lda #10
	jsr reply_need
	OR_END
	lda d_reply
	bne .end
	lda <k_now
	sec
	sbc <d_from
	lda <k_now + 1
	sbc <d_from + 1
	cmp #HIGH(42000)
	bcc .wait
.late:
	sec
	jmp drive_error
.end:
	clc
	rts

; The old answer goes away too, so no check can see it again
drive_clear:
	lda #NO_REPLY
	sta d_reply
	tii d_reply, d_reply + 1, REPLY_SIZE - 1
	stz <d_result
	stz <d_count
	stz <d_count + 1
	stz <d_phases
	lda #$FF
	sta <d_status
	sta <d_message
	rts

; The phases after the command until the drive leaves the bus. The first 8 are in d_order, where all the bytes of data are only one, and the
; status and the message count each time. The bytes of data go to d_reply, and d_count has their number. With d_hook, its routine takes the data of a READ. It ends too after 4096 requests, if the drive never leaves the bus
drive_rest:
	stz <d_turns
	stz <d_turns + 1
.request:
	inc <d_turns
	bne .wait
	inc <d_turns + 1
	lda <d_turns + 1
	cmp #16
	beq .late
.wait:
	jsr bus_wait
	bcs .late
	bpl .end
	and #BUS_KIND
	ldx <d_phases
	beq .new
	cmp #KIND_DATA
	bne .new
	cmp d_order - 1,x
	beq .known
.new:
	cpx #8
	beq .known
	sta d_order,x
	inc <d_phases
.known:
	cmp #KIND_DATA
	beq .data
	cmp #KIND_STATUS
	beq .status
	cmp #KIND_MESSAGE
	bne .phase
	lda CD_DATA
	sta <d_message
	bra .next
.status:
	lda CD_DATA
	sta <d_status
	bra .next
.data:
	lda <d_hook + 1
	beq .byte
	jsr .hook
	bcs .late
	bra .request
.byte:
	lda <d_count + 1
	bne .full
	ldx <d_count
	cpx #REPLY_SIZE
	bcs .full
	lda CD_DATA
	sta d_reply,x
.full:
	inc <d_count
	bne .next
	inc <d_count + 1
.next:
	jsr bus_acknowledge
	bcc .request
.late:
	jsr drive_error
	lda #DRIVE_LATE
	bra .result
.phase:
	lda #DRIVE_PHASE
.result:
	sta <d_result
.end:
	rts
.hook:
	jmp [d_hook]

; The next check shows TIME
drive_error:
	lda #1
	sta <run_error
	rts

; A = the signals, the same in two reads together, and N is BSY. If they always change, it is the last read. It keeps X and Y
bus_look:
	phy
	ldy #LOOK_TRIES
.again:
	lda CD_BUS
	and #$F8
	sta <d_bus
	lda CD_BUS
	and #$F8
	cmp <d_bus
	beq .same
	dey
	bne .again
	sta <d_bus
.same:
	ply
	ora #0
	rts

; Waits for a request or for the end of the command. A = the signals, and C set if nothing comes in 5 seconds. It keeps X and Y
bus_wait:
	jsr bus_look
	bpl .free
	and #BUS_REQ
	bne .free
	jsr clock_mark
.wait:
	jsr bus_look
	bpl .free
	and #BUS_REQ
	bne .free
	jsr clock_elapsed
	cmp #HIGH(LIMIT_BUS)
	bcc .wait
	rts
.free:
	lda <d_bus
	clc
	rts

; ACK, until the request goes off. C set if it does not, and the ACK goes off too
bus_acknowledge:
	lda #$80
	sta CD_MASK
	jsr clock_read
	bit CD_BUS
	bvc .off
	jsr clock_mark
.wait:
	bit CD_BUS
	bvc .off
	jsr clock_elapsed
	cmp #HIGH(LIMIT_BUS)
	bcc .wait
	stz CD_MASK
	rts
.off:
	stz CD_MASK
	clc
	rts

; The pickup goes to an audio track and stays there in pause, so the bytes of the subcode come without any sound. C set if it cannot
drive_quiet:
	NEED .place
	rts
.place:
	db $D8, $00, $00, $06, $00, $00, $00, $00, $00, $40
