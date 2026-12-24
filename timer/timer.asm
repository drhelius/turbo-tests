; The timer of the HuC6280. Its divider starts with the timer, so the tests do not need the video
;
; The cycles are counted from the end of the write that starts the timer until the end of the access. The request can come
; one cycle before in some power-ons of the console, so the checks leave out that cycle or count over several ones

ROM_ID		= $10
	.include "suite.asm"

rom_title:
	db "TIMER", 0

rom_tests:
	TEST "COUNTER", test_counter
	TEST "PERIOD", test_period
	TEST "LONG PERIOD", test_long
	TEST "SECOND PERIOD", test_second
	TEST "LOW SPEED", test_speed
	TEST "UNDERFLOW READ", test_underflow
	TEST "NEW RELOAD", test_reload
	TEST "RELOAD DEADLINE", test_deadline
	TEST "CONTROL BITS", test_control
	TEST "START AGAIN", test_again
	TEST "RESTART", test_restart
	TEST "STOP 1ST HALF", test_stop_first
	TEST "STOP 2ND HALF", test_stop_second
	TEST "STOP REQUEST", test_stop_request
	TEST "MIRRORS", test_mirrors
	TEST "COUNTER BIT 7", test_bit7
	TEST "ACKNOWLEDGE", test_acknowledge
	TEST "ACK DEADLINE", test_ack_deadline
	TEST "INTERRUPT", test_interrupt
	TEST "STOP INTERRUPT", test_stop_interrupt
	TESTS_END

; Stops the timer, waits for the request that a stop can make, and starts it with a reload value. X and Y change
START	.macro
	jsr timer_stop
	lda #\1
	sta TIMER_COUNT
	lda #$01
	sta TIMER_CTRL
	.endm

; Reads the counter and compares it, with a read that ends in that cycle after the start
COUNT_AT	.macro
	START \1
	DELAY (\2) - 5
	lda TIMER_COUNT
	and #$7F
	CHECK \3
	.endm

; The same with the request of the timer
REQUEST_AT	.macro
	START \1
	DELAY (\2) - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK \3
	.endm

; Stops the timer with a write that ends in that cycle, and compares the counter
STOP_AT	.macro
	START \1
	DELAY (\2) - 5
	stz TIMER_CTRL
	DELAY 40
	lda TIMER_COUNT
	and #$7F
	CHECK \3
	.endm

timer_stop:
	stz TIMER_CTRL
	DELAY 40
	stz IRQ_REQUEST
	rts

; The counter goes down one unit every 1024 cycles
test_counter:
	COUNT_AT 5, 100, 5
	COUNT_AT 5, 1020, 5
	COUNT_AT 5, 1030, 4
	COUNT_AT 5, 2045, 4
	COUNT_AT 5, 2055, 3
	COUNT_AT 5, 5116, 1
	COUNT_AT 5, 5126, 0
	COUNT_AT 127, 1020, 127
	COUNT_AT 127, 1030, 126
	rts

; The request comes after reload + 1 units
test_period:
	REQUEST_AT 0, 1025, 0
	REQUEST_AT 0, 1028, IRQ_TIMER
	REQUEST_AT 1, 2049, 0
	REQUEST_AT 1, 2052, IRQ_TIMER
	REQUEST_AT 2, 3073, 0
	REQUEST_AT 2, 3076, IRQ_TIMER
	REQUEST_AT 7, 8193, 0
	REQUEST_AT 7, 8196, IRQ_TIMER
	rts

test_long:
	START 127
	DELAY 65500
	DELAY 65500
	DELAY 68
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	START 127
	DELAY 65500
	DELAY 65500
	DELAY 71
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	rts

; The periods follow without a pause, and the acknowledge does not move them
test_second:
	START 1
	DELAY 3000 - 5
	stz IRQ_REQUEST
	DELAY 4097 - 3000 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	START 1
	DELAY 3000 - 5
	stz IRQ_REQUEST
	DELAY 4100 - 3000 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	START 0
	DELAY 10000 - 5
	stz IRQ_REQUEST
	DELAY 10241 - 10000 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	START 0
	DELAY 10000 - 5
	stz IRQ_REQUEST
	DELAY 10244 - 10000 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	rts

; The unit is 1024 cycles of high speed also when the CPU runs at low speed, 256 of its cycles
test_speed:
	START 1
	csl
	DELAY 490
	lda IRQ_REQUEST
	csh
	and #IRQ_TIMER
	CHECK 0
	START 1
	csl
	DELAY 520
	lda IRQ_REQUEST
	csh
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	START 4
	csl
	DELAY 480
	lda TIMER_COUNT
	csh
	and #$7F
	CHECK 3
	START 4
	csl
	DELAY 530
	lda TIMER_COUNT
	csh
	and #$7F
	CHECK 2
	rts

; Count the values in 8 consecutive cycles around the end of the period
test_underflow:
	stz <data + 0
	stz <data + 1
	stz <data + 2
	stz <data + 3
	clx
.next:
	phx
	START 2
	plx
	phx
	txa
	asl a
	tax
	jmp [.table,x]
.table:
	dw .cycle0, .cycle1, .cycle2, .cycle3, .cycle4, .cycle5, .cycle6, .cycle7
UNDERFLOW_CYCLE	.macro
	DELAY 3046 + \1
	lda TIMER_COUNT
	jmp .read
	.endm
.cycle0:	UNDERFLOW_CYCLE 0
.cycle1:	UNDERFLOW_CYCLE 1
.cycle2:	UNDERFLOW_CYCLE 2
.cycle3:	UNDERFLOW_CYCLE 3
.cycle4:	UNDERFLOW_CYCLE 4
.cycle5:	UNDERFLOW_CYCLE 5
.cycle6:	UNDERFLOW_CYCLE 6
.cycle7:	UNDERFLOW_CYCLE 7
.read:
	and #$7F
	beq .zero
	cmp #$7F
	beq .wrap
	cmp #2
	beq .reload
	inc <data + 3
	bra .end
.zero:
	inc <data + 0
	bra .end
.wrap:
	inc <data + 1
	bra .end
.reload:
	inc <data + 2
.end:
	plx
	inx
	cpx #8
	beq .check
	jmp .next
.check:
	lda <data + 1
	CHECK 1
	lda <data + 3
	CHECK 0
	lda <data + 0
	sta <value
	stz <value + 1
	CHECK_RANGE 1, 6
	lda <data + 2
	sta <value
	CHECK_RANGE 1, 6
	rts

; A new reload value does not change the counter that is running, and it is the length of the next period
test_reload:
	START 3
	DELAY 500
	lda #9
	sta TIMER_COUNT
	DELAY 100
	lda TIMER_COUNT
	and #$7F
	CHECK 3
	DELAY 3700
	lda TIMER_COUNT
	and #$7F
	CHECK 9
	START 3
	DELAY 500
	stz TIMER_COUNT
	DELAY 4300 - 510
	stz IRQ_REQUEST
	DELAY 5118 - 4300 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	DELAY 10
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	rts

; The last write in time for the reload ends in the cycle in which the counter reads $7F
RELOAD_AT	.macro
	START \1
	lda #\2
	DELAY (\3) - 2 - 5
	sta TIMER_COUNT
	DELAY 40
	lda TIMER_COUNT
	and #$7F
	CHECK \4
	.endm

test_deadline:
	RELOAD_AT 0, 20, 1000, 20
	RELOAD_AT 0, 20, 1026, 20
	RELOAD_AT 0, 20, 1028, 0
	RELOAD_AT 1, 20, 2050, 20
	RELOAD_AT 1, 20, 2052, 1
	rts

; Only the bit 0 of the control starts the timer
CONTROL_CASE	.macro
	jsr timer_stop
	lda #5
	sta TIMER_COUNT
	lda #\1
	sta TIMER_CTRL
	DELAY 6500
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK \2
	.endm

test_control:
	CONTROL_CASE $01, IRQ_TIMER
	CONTROL_CASE $FF, IRQ_TIMER
	CONTROL_CASE $00, 0
	CONTROL_CASE $02, 0
	CONTROL_CASE $80, 0
	CONTROL_CASE $FE, 0
	rts

; A second start while the timer runs does nothing, also to the second period
SECOND_AT	.macro
	START 1
	DELAY 1500 - 7
	lda #1
	sta TIMER_CTRL
	DELAY 3000 - 1500 - 5
	stz IRQ_REQUEST
	DELAY (\1) - 3000 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK \2
	.endm

test_again:
	START 1
	DELAY 700
	lda #7
	sta TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	DELAY 100
	lda TIMER_COUNT
	and #$7F
	CHECK 1
	START 1
	DELAY 1500 - 7
	lda #1
	sta TIMER_CTRL
	DELAY 2049 - 1500 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	START 1
	DELAY 1500 - 7
	lda #1
	sta TIMER_CTRL
	DELAY 2052 - 1500 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	SECOND_AT 4097, 0
	SECOND_AT 4100, IRQ_TIMER
	rts

; After a stop, a start loads the reload value and takes the complete time
test_restart:
	START 5
	DELAY 2400
	stz TIMER_CTRL
	DELAY 40
	lda TIMER_COUNT
	and #$7F
	CHECK 3
	lda #9
	sta TIMER_COUNT
	DELAY 40
	lda TIMER_COUNT
	and #$7F
	CHECK 3
	lda #1
	sta TIMER_CTRL
	DELAY 40
	lda TIMER_COUNT
	and #$7F
	CHECK 9
	START 0
	DELAY 400
	stz TIMER_CTRL
	DELAY 100
	lda #1
	sta TIMER_CTRL
	DELAY 1025 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	START 0
	DELAY 400
	stz TIMER_CTRL
	DELAY 100
	lda #1
	sta TIMER_CTRL
	DELAY 1028 - 5
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	rts

; A stop in the first half of a unit keeps the counter, and in the second half it takes one unit
test_stop_first:
	STOP_AT 5, 300, 5
	STOP_AT 5, 511, 5
	STOP_AT 5, 1100, 4
	STOP_AT 5, 1535, 4
	STOP_AT 5, 2100, 3
	rts

test_stop_second:
	STOP_AT 5, 514, 4
	STOP_AT 5, 900, 4
	STOP_AT 5, 1538, 3
	STOP_AT 5, 2000, 3
	rts

; When the counter is 0, that unit is the end of the period, and the stop requests the interrupt
STOP_REQUEST	.macro
	START \1
	DELAY (\2) - 5
	stz TIMER_CTRL
	DELAY 40
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK \3
	.endm

test_stop_request:
	STOP_REQUEST 0, 300, 0
	STOP_REQUEST 0, 511, 0
	STOP_REQUEST 0, 514, IRQ_TIMER
	STOP_REQUEST 1, 900, 0
	STOP_REQUEST 1, 1535, 0
	STOP_REQUEST 1, 1538, IRQ_TIMER
	STOP_REQUEST 3, 3583, 0
	STOP_REQUEST 3, 3586, IRQ_TIMER
	rts

; The two registers repeat until $0FFF, and all of them read the counter
MIRROR_CASE	.macro
	START 1
	jsr timer_stop
	lda #6
	sta \1
	lda #1
	sta \2
	DELAY 100
	lda \1
	and #$7F
	CHECK 6
	lda \2
	and #$7F
	CHECK 6
	lda TIMER_COUNT
	and #$7F
	CHECK 6
	.endm

test_mirrors:
	MIRROR_CASE $0C00, $0C01
	MIRROR_CASE $0C02, $0C03
	MIRROR_CASE $0FFE, $0FFF
	rts

; The bit 7 of a read is not of the counter. It is the one of the last byte of the I/O area. The timer has no bit 7 in the
; reload value
test_bit7:
	START 6
	lda #$80
	sta IO_BUFFER
	lda TIMER_COUNT
	CHECK $86
	stz IO_BUFFER
	lda TIMER_COUNT
	CHECK $06
	lda #$FF
	sta IO_BUFFER
	lda TIMER_CTRL
	CHECK $86
	REQUEST_AT $81, 2049, 0
	REQUEST_AT $81, 2052, IRQ_TIMER
	rts

; Only a write to $1403 clears the request. Several periods without it are one request
test_acknowledge:
	START 0
	DELAY 3300
	lda IRQ_REQUEST
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	stz IRQ_REQUEST
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	START 0
	DELAY 1300
	lda #$FF
	sta IRQ_REQUEST
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK 0
	lda #$07
	sta IRQ_MASK
	DELAY 1024
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	rts

ACK_AT	.macro
	START \1
	DELAY (\2) - 5
	stz IRQ_REQUEST
	DELAY 40
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK \3
	.endm

test_ack_deadline:
	ACK_AT 0, 1000, IRQ_TIMER
	ACK_AT 0, 1025, IRQ_TIMER
	ACK_AT 0, 1030, 0
	ACK_AT 1, 2049, IRQ_TIMER
	ACK_AT 1, 2054, 0
	rts

; The interrupt has its own vector, and $1402 disables it but does not clear the request
test_interrupt:
	lda #LOW(.handler)
	sta <timer_hook
	lda #HIGH(.handler)
	sta <timer_hook + 1
	stz <data
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	START 0
	cli
	DELAY 3500
	sei
	lda <data
	CHECK 3
	stz <data
	lda #$07
	sta IRQ_MASK
	START 0
	cli
	DELAY 1500
	lda <data
	CHECK 0
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	nop
	nop
	sei
	lda <data
	CHECK 1
	rts
.handler:
	stz IRQ_REQUEST
	IRQ_LIMIT
	inc <data
	rti

; The request of a stop comes a few cycles later. Two more instructions run at high speed, or one at low speed, and then the
; interrupt. A stop in the first half of the unit gives no interrupt
STOP_RUN	.macro
	START 0
	stz <data
	lda #$FF
	sta <data + 1
	clx
	cli
	.if \2
	DELAY (\1) - 42
	.else
	DELAY (\1) - 21
	.endif
	clx
	.if \2
	csl
	.endif
	stz TIMER_CTRL
	inx
	inx
	inx
	inx
	inx
	inx
	csh
	sei
	.endm

test_stop_interrupt:
	lda #LOW(.handler)
	sta <timer_hook
	lda #HIGH(.handler)
	sta <timer_hook + 1
	lda #IRQ_1 + IRQ_2
	sta IRQ_MASK
	STOP_RUN 700, 0
	lda <data
	CHECK 1
	lda <data + 1
	CHECK 2
	STOP_RUN 700, 1
	lda <data
	CHECK 1
	lda <data + 1
	CHECK 1
	STOP_RUN 250, 0
	lda <data
	CHECK 0
	rts
.handler:
	stz IRQ_REQUEST
	IRQ_LIMIT
	inc <data
	stx <data + 1
	rti
