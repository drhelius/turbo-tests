; The HuC6280: its own instructions, the length of the instructions and the cycle of their accesses

ROM_ID		= $08
	.include "suite.asm"

rom_title:
	db "CPU", 0

rom_tests:
	TEST "SWAP AND CLEAR", test_swap
	TEST "T FLAG", test_t
	TEST "DECIMAL", test_decimal
	TEST "BITS", test_bits
	TEST "ZERO PAGE WRAP", test_wrap
	TEST "MAPPING", test_mapping
	TEST "BRK AND STACK", test_brk
	TEST "BLOCK TRANSFER", test_block
	TEST "BASIC CYCLES", test_basic
	TEST "BRANCH CYCLES", test_branch
	TEST "MEMORY CYCLES", test_memory
	TEST "MODIFY CYCLES", test_modify
	TEST "BIT CYCLES", test_bit_cycles
	TEST "T AND D CYCLES", test_prefix
	TEST "BLOCK CYCLES", test_block_cycles
	TEST "VIDEO CYCLES", test_video
	TEST "VIDEO BLOCKS", test_video_blocks
	TEST "SPEED CHANGE", test_speed
	TEST "READ CYCLE", test_read
	TEST "WRITE CYCLE", test_write
	TEST "BLOCK READS", test_block_reads
	TEST "LENGTH 0", test_length_zero
	TESTS_END

BYTES		= data
MEMORY		= RAM_FREE
VCE_UNUSED	= $0406
CPU_N		= $80
CPU_V		= $40
CPU_T		= $20
CPU_B		= $10
CPU_D		= $08
CPU_I		= $04
CPU_Z		= $02
CPU_C		= $01

test_swap:
	lda #$12
	ldx #$34
	ldy #$56
	sax
	stx <BYTES
	CHECK $34
	lda <BYTES
	CHECK $12
	lda #$12
	ldx #$34
	ldy #$56
	say
	sty <BYTES
	CHECK $56
	lda <BYTES
	CHECK $12
	ldx #$34
	ldy #$56
	sxy
	sty <BYTES
	txa
	CHECK $56
	lda <BYTES
	CHECK $34
	lda #$12
	ldx #$34
	ldy #$56
	cla
	clx
	cly
	sta <BYTES
	stx <BYTES + 1
	sty <BYTES + 2
	ora <BYTES + 1
	ora <BYTES + 2
	CHECK $00
	lda #$FF
	cla
	php
	pla
	and #CPU_N + CPU_Z
	CHECK CPU_N
	rts

; With SET, the instruction works with the byte of the zero page that X selects, and A does not change
T_CASE	.macro
	lda #\2
	sta <BYTES + 3
	lda #\3
	ldx #LOW(BYTES + 3)
	clc
	set
	\1 #\4
	sta <BYTES
	lda <BYTES + 3
	CHECK \5
	lda <BYTES
	CHECK \3
	.endm

test_t:
	T_CASE ora, $41, $80, $06, $47
	T_CASE and, $F3, $80, $3C, $30
	T_CASE eor, $F0, $80, $FF, $0F
	T_CASE adc, $21, $80, $13, $34
; Only the next instruction uses it
	lda #$41
	sta <BYTES + 3
	lda #$80
	ldx #LOW(BYTES + 3)
	set
	ora #$06
	ora #$01
	sta <BYTES
	lda <BYTES + 3
	CHECK $47
	lda <BYTES
	CHECK $81
; Any other instruction clears it
	lda #$80
	set
	nop
	ora #$01
	CHECK $81
	rts

DECIMAL_CASE	.macro
	lda #\2
	\5
	sed
	\1 #\3
	php
	cld
	CHECK \4
	pla
	and #CPU_C
	CHECK \6
	.endm

test_decimal:
	DECIMAL_CASE adc, $15, $27, $42, clc, $00
	DECIMAL_CASE adc, $99, $01, $00, clc, $01
	DECIMAL_CASE adc, $58, $46, $05, sec, $01
	DECIMAL_CASE sbc, $42, $15, $27, sec, $01
	DECIMAL_CASE sbc, $10, $20, $90, sec, $00
	rts

test_bits:
	lda #$F0
	sta <BYTES
	lda #$33
	tsb <BYTES
	lda <BYTES
	CHECK $F3
	lda #$33
	trb <BYTES
	lda <BYTES
	CHECK $C0
	smb3 <BYTES
	rmb7 <BYTES
	lda <BYTES
	CHECK $48
	clx
	bbs3 <BYTES, .set
	inx
.set:
	bbr3 <BYTES, .clear
	inx
	inx
.clear:
	txa
	CHECK $02
; TST and BIT take N and V from the bits 7 and 6 of the memory
	lda #$C0
	sta MEMORY
	tst #$3F, MEMORY
	php
	pla
	and #CPU_N + CPU_V + CPU_Z
	CHECK CPU_N + CPU_V + CPU_Z
	lda #$40
	sta MEMORY
	lda #$41
	bit MEMORY
	php
	pla
	and #CPU_N + CPU_V + CPU_Z
	CHECK CPU_V
	rts

; The pointers and the indexed addresses stay inside the zero page, which is in $2000
test_wrap:
	lda $2000
	sta <BYTES + 4
	lda $20FF
	sta <BYTES + 5
	lda #$77
	sta MEMORY + $12
	lda #$12
	sta $20FF
	lda #HIGH(MEMORY)
	sta $2000
	lda [$20FF]
	sta <BYTES
	cly
	lda [$20FF],y
	sta <BYTES + 1
	ldx #$FF
	lda [$2000,x]
	sta <BYTES + 2
	ldx #1
	lda <$FF,x
	sta <BYTES + 3
	lda <BYTES + 4
	sta $2000
	lda <BYTES + 5
	sta $20FF
	lda <BYTES
	CHECK $77
	lda <BYTES + 1
	CHECK $77
	lda <BYTES + 2
	CHECK $77
	lda <BYTES + 3
	CHECK HIGH(MEMORY)
	rts

; TAM can write several registers, and TMA reads them
test_mapping:
	lda #7
	tam #3
	cla
	tma #3
	CHECK 7
	lda #BANK_NOPS
	tam #3
	lda $6000
	CHECK $EA
	lda #BANK_TESTS
	db $53, $18
	cla
	tma #3
	CHECK BANK_TESTS
	tma #4
	CHECK BANK_TESTS
	lda #$F8
	tam #3
	lda #$5C
	sta MEMORY + $20
	lda MEMORY + $4020
	CHECK $5C
	lda #3
	tam #3
	inc a
	tam #4
	rts

; BRK stacks the address of the second byte after it and the status with B, and then sets I and clears D
test_brk:
	lda #LOW(.handler)
	sta <brk_hook
	lda #HIGH(.handler)
	sta <brk_hook + 1
	stz <BYTES + 5
	sed
	sec
	cli
	brk
.after:
	db $EA
	php
	sei
	cld
	pla
	and #CPU_D + CPU_I + CPU_C
	sta <BYTES + 4
	lda <BYTES + 5
	CHECK 1
	lda <BYTES
	CHECK LOW(.after + 1)
	lda <BYTES + 1
	CHECK HIGH(.after + 1)
	lda <BYTES + 2
	and #CPU_B + CPU_D + CPU_I + CPU_C
	CHECK CPU_B + CPU_D + CPU_C
	lda <BYTES + 3
	CHECK CPU_I + CPU_C
	lda <BYTES + 4
	CHECK CPU_D + CPU_C
	rts
.handler:
	php
	pla
	and #CPU_B ^ $FF
	and #CPU_D + CPU_I + CPU_C
	sta <BYTES + 3
	pla
	sta <BYTES + 2
	pla
	sta <BYTES
	pla
	sta <BYTES + 1
	pha
	lda <BYTES
	pha
	lda <BYTES + 2
	pha
	inc <BYTES + 5
	rti

test_block:
	stz MEMORY
	tii MEMORY, MEMORY + 1, 31
	tii .source, MEMORY + 4, 4
	lda MEMORY + 3
	CHECK $00
	lda MEMORY + 4
	CHECK $11
	lda MEMORY + 7
	CHECK $44
	lda MEMORY + 8
	CHECK $00
	tdd .source + 3, MEMORY + 19, 4
	lda MEMORY + 16
	CHECK $11
	lda MEMORY + 19
	CHECK $44
	tin .source, MEMORY + 10, 3
	lda MEMORY + 10
	CHECK $33
	lda MEMORY + 11
	CHECK $00
	tia .source, MEMORY + 12, 4
	lda MEMORY + 12
	CHECK $33
	lda MEMORY + 13
	CHECK $44
	tai .source, MEMORY + 24, 4
	lda MEMORY + 26
	CHECK $11
	lda MEMORY + 27
	CHECK $22
; The registers do not change
	lda #$12
	ldx #$34
	ldy #$56
	tii .source, MEMORY, 4
	sta <BYTES
	stx <BYTES + 1
	sty <BYTES + 2
	lda <BYTES
	CHECK $12
	lda <BYTES + 1
	CHECK $34
	lda <BYTES + 2
	CHECK $56
	lda MEMORY + 3
	CHECK $44
	rts
.source:
	db $11, $22, $33, $44

test_basic:
	MEASURE
	nop
	CYCLES 2
	MEASURE
	lda #$00
	CYCLES 2
	MEASURE
	inx
	CYCLES 2
	MEASURE
	asl a
	CYCLES 2
	MEASURE
	cla
	CYCLES 2
	MEASURE
	sax
	CYCLES 3
	MEASURE
	pha
	CYCLES 3
	MEASURE
	pla
	CYCLES 4
	MEASURE
	tma #7
	CYCLES 4
	MEASURE
	pha
	lda #BANK_TESTS
	tam #2
	pla
	CYCLES 3 + 2 + 5 + 4
	MEASURE
	csh
	CYCLES 3
	rts

test_branch:
	MEASURE
	clc
	bcs .not
.not:
	CYCLES 2 + 2
	MEASURE
	clc
	bcc .taken
.taken:
	CYCLES 2 + 4
	MEASURE
	bra .always
.always:
	CYCLES 4
	MEASURE
	jmp .jump
.jump:
	CYCLES 4
	MEASURE
	jsr .rts
	CYCLES 7 + 7
	MEASURE
	bsr .rts
	CYCLES 8 + 7
	MEASURE
	jmp [.pointer]
.indirect:
	CYCLES 7
	stz <BYTES
	MEASURE
	bbs0 <BYTES, .bbs
.bbs:
	CYCLES 6
	MEASURE
	bbr0 <BYTES, .bbr
.bbr:
	CYCLES 8
	MEASURE
	lda #HIGH(.rti)
	pha
	lda #LOW(.rti)
	pha
	php
	rti
.rti:
	CYCLES 2 + 3 + 2 + 3 + 3 + 7
; A branch to another page does not take more
	MEASURE
	jmp .page
.rts:
	rts
.pointer:
	dw .indirect
	ds (224 - (* & 255)) & 255, $EA
.crossed:
	CYCLES 4 + 4
	rts
	ds 256 - (* & 255), $EA
.page:
	bra .crossed

test_memory:
	stz <BYTES
	lda #HIGH(MEMORY)
	sta <BYTES + 1
	MEASURE
	lda <BYTES
	CYCLES 4
	MEASURE
	sta <BYTES
	CYCLES 4
	MEASURE
	clx
	lda <BYTES,x
	CYCLES 2 + 4
	MEASURE
	lda MEMORY
	CYCLES 5
	MEASURE
	sta MEMORY
	CYCLES 5
	MEASURE
	stz MEMORY
	CYCLES 5
	MEASURE
	ldx #$FF
	lda MEMORY + 1,x
	CYCLES 2 + 5
	MEASURE
	ldx #$FF
	sta MEMORY + 1,x
	CYCLES 2 + 5
	stz <BYTES
	lda #HIGH(MEMORY)
	sta <BYTES + 1
	MEASURE
	lda [BYTES]
	CYCLES 7
	lda #1
	sta <BYTES
	MEASURE
	ldy #$FF
	lda [BYTES],y
	CYCLES 2 + 7
	MEASURE
	clx
	lda [BYTES,x]
	CYCLES 2 + 7
	MEASURE
	sta [BYTES]
	CYCLES 7
	rts

test_modify:
	MEASURE
	inc <BYTES
	CYCLES 6
	MEASURE
	inc MEMORY
	CYCLES 7
	MEASURE
	clx
	inc MEMORY,x
	CYCLES 2 + 7
	MEASURE
	asl <BYTES
	CYCLES 6
	MEASURE
	lsr MEMORY
	CYCLES 7
	rts

test_bit_cycles:
	MEASURE
	smb0 <BYTES
	CYCLES 7
	MEASURE
	tsb <BYTES
	CYCLES 6
	MEASURE
	tsb MEMORY
	CYCLES 7
	MEASURE
	trb MEMORY
	CYCLES 7
	MEASURE
	tst #1, <BYTES
	CYCLES 7
	MEASURE
	tst #1, MEMORY
	CYCLES 8
	MEASURE
	clx
	tst #1, MEMORY,x
	CYCLES 2 + 8
	MEASURE
	bit MEMORY
	CYCLES 5
	rts

test_prefix:
	MEASURE
	set
	nop
	CYCLES 2 + 2
	MEASURE
	ldx #LOW(BYTES)
	set
	adc #1
	CYCLES 2 + 2 + 2 + 3
	MEASURE
	ldx #LOW(BYTES)
	set
	ora MEMORY
	CYCLES 2 + 2 + 5 + 3
	MEASURE
	sed
	adc #1
	cld
	CYCLES 2 + 2 + 1 + 2
	MEASURE
	sed
	sbc MEMORY
	cld
	CYCLES 2 + 5 + 1 + 2
	rts

test_block_cycles:
	MEASURE
	tii MEMORY, MEMORY + 32, 1
	CYCLES 17 + 6
	MEASURE
	tii MEMORY, MEMORY + 32, 32
	CYCLES 17 + 6 * 32
	MEASURE
	tdd MEMORY + 31, MEMORY + 63, 32
	CYCLES 17 + 6 * 32
	MEASURE
	tin MEMORY, MEMORY + 32, 32
	CYCLES 17 + 6 * 32
	MEASURE
	tia MEMORY, MEMORY + 32, 32
	CYCLES 17 + 6 * 32
	MEASURE
	tai MEMORY, MEMORY + 32, 32
	CYCLES 17 + 6 * 32
	rts

; Each access to $0000-$07FF takes one cycle more
test_video:
	MEASURE
	lda VDC_SR
	CYCLES 6
	MEASURE
	sta VCE_UNUSED
	CYCLES 6
	MEASURE
	lda VCE_UNUSED
	CYCLES 6
	MEASURE
	st0 #R_BXR
	CYCLES 5
	st0 #R_BXR
	MEASURE
	st1 #$00
	CYCLES 5
	MEASURE
	inc VCE_UNUSED
	CYCLES 7 + 2
	MEASURE
	tst #1, VDC_SR
	CYCLES 8 + 1
	MEASURE
	lda PSG_SELECT
	CYCLES 5
	MEASURE
	lda TIMER_COUNT
	CYCLES 5
	MEASURE
	lda IO_PORT
	CYCLES 5
	MEASURE
	lda IRQ_REQUEST
	CYCLES 5
	rts

test_video_blocks:
	st0 #R_BXR
	MEASURE
	tin MEMORY, VCE_UNUSED, 32
	CYCLES 17 + 7 * 32
	MEASURE
	tii VCE_UNUSED, MEMORY, 1
	CYCLES 17 + 7
	stz MEMORY
	MEASURE
	tin MEMORY, VDC_DL, 32
	CYCLES 17 + 7 * 32
	MEASURE
	tin VCE_UNUSED, VCE_UNUSED, 32
	CYCLES 17 + 8 * 32
	rts

; The last cycle of CSL and CSH has the new speed. The low speed has cycles 4 times longer
test_speed:
	MEASURE
	csl
	csh
	CYCLES (2 + 4) + (8 + 1)
	MEASURE
	csl
	csl
	csh
	CYCLES (2 + 4) + 12 + (8 + 1)
	MEASURE
	csl
	nop
	nop
	nop
	nop
	csh
	CYCLES 15 + 4 * 8
	MEASURE
	csl
	lda MEMORY
	csh
	CYCLES 15 + 4 * 5
	MEASURE
	csl
	lda VDC_SR
	csh
	CYCLES 15 + 4 * 6
	MEASURE
	csl
	tii MEMORY, MEMORY + 32, 8
	csh
	CYCLES 15 + 4 * (17 + 6 * 8)
	rts

; The cycle in which an instruction makes its access. The code under test starts 32 times, one cycle later each time, around
; the moment of a timer request. The number of starts that are too early tells the cycle of the access, compared with the
; one of LDA, which reads in its cycle 5, or of STZ, which writes in its cycle 5
;
; ACCESS, the code, READ_CYCLE cycle	The code leaves in A the bit 2 of what it read in $1403
; ACCESS, the code, WRITE_CYCLE cycle	The code writes to $1403, and it acknowledges the request if it is not too early

	.zp
access_index:	ds 1
access_early:	ds 1
access_known:	ds 1
access_shift:	ds 1

	.code
ACCESS	.macro
	jsr access_begin
	.endm

READ_CYCLE	.macro
	jsr access_read
	CHECK_CYCLES \1
	.endm

WRITE_CYCLE	.macro
	jsr access_write
	CHECK_CYCLES \1
	.endm

access_begin:
	pla
	sta <run_code
	pla
	sta <run_code + 1
	inc <run_code
	bne .start
	inc <run_code + 1
.start:
	stz <access_index
	stz <access_early
access_next:
	jsr timer_stop
	stz TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	DELAY 970
	lda <access_index
	asl a
	tax
	jmp [run_fines,x]

access_write:
	DELAY 60
	lda IRQ_REQUEST
	and #IRQ_TIMER
	eor #IRQ_TIMER
access_read:
	and #IRQ_TIMER
	bne .late
	inc <access_early
.late:
	plx
	ply
	inc <access_index
	lda <access_index
	cmp #32
	bne access_next
	phy
	phx
	jsr timer_stop
; A later access is too early in less starts
	lda <access_early
	beq .missing
	cmp #32
	beq .missing
	lda <access_known
	sec
	sbc <access_early
	sta <value
	stz <value + 1
	rts
.missing:
	lda #$FF
	sta <value
	sta <value + 1
	rts

timer_stop:
	stz TIMER_CTRL
	DELAY 40
	stz IRQ_REQUEST
	rts

test_read:
	stz <access_known
	ACCESS
	lda IRQ_REQUEST
	jsr access_read
	lda <access_early
	sta <value
	stz <value + 1
	CHECK_RANGE 28, 29
	lda <access_early
	clc
	adc #5
	sta <access_known
	lda #LOW(IRQ_REQUEST)
	sta <BYTES
	lda #HIGH(IRQ_REQUEST)
	sta <BYTES + 1
	ACCESS
	nop
	lda IRQ_REQUEST
	READ_CYCLE 2 + 5
	ACCESS
	ldx IRQ_REQUEST
	txa
	READ_CYCLE 5
	ACCESS
	lda #IRQ_TIMER
	bit IRQ_REQUEST
	bne .bit
	cla
.bit:
	READ_CYCLE 2 + 5
	ACCESS
	ldx #$FF
	lda IRQ_REQUEST - $FF,x
	READ_CYCLE 2 + 5
	ACCESS
	lda [BYTES]
	READ_CYCLE 7
	ACCESS
	cly
	lda [BYTES],y
	READ_CYCLE 2 + 7
	ACCESS
	clx
	lda [BYTES,x]
	READ_CYCLE 2 + 7
	ACCESS
	tst #IRQ_TIMER, IRQ_REQUEST
	cla
	beq .tst
	lda #IRQ_TIMER
.tst:
	READ_CYCLE 7
; The three extra cycles of SET come after the read
	lda #$FF
	sta <BYTES + 2
	ACCESS
	ldx #LOW(BYTES + 2)
	set
	and IRQ_REQUEST
	lda <BYTES + 2
	ldx #$FF
	stx <BYTES + 2
	READ_CYCLE 2 + 2 + 5
	rts

test_write:
	stz <access_known
	ACCESS
	stz IRQ_REQUEST
	jsr access_write
	lda <access_early
	clc
	adc #5
	sta <access_known
	lda #LOW(IRQ_REQUEST)
	sta <BYTES
	lda #HIGH(IRQ_REQUEST)
	sta <BYTES + 1
	ACCESS
	sta IRQ_REQUEST
	WRITE_CYCLE 5
	ACCESS
	ldx #$FF
	sta IRQ_REQUEST - $FF,x
	WRITE_CYCLE 2 + 5
	ACCESS
	sta [BYTES]
	WRITE_CYCLE 7
	ACCESS
	inc IRQ_REQUEST
	WRITE_CYCLE 7
	ACCESS
	tsb IRQ_REQUEST
	WRITE_CYCLE 7
	ACCESS
	tii MEMORY, IRQ_REQUEST, 1
	WRITE_CYCLE 17
	ACCESS
	tin MEMORY, IRQ_REQUEST, 2
	WRITE_CYCLE 17 + 6
	rts

; A block transfer reads its first byte in the cycle 15 and the next one 6 cycles later. The target gets $00 for a read of
; $1403, but the byte that was read stays in the I/O buffer. The buffer has another byte before the transfer
BLOCK_READ	.macro
	stz IO_BUFFER
	ACCESS
	\1 \2, \3, \4
	lda IO_BUFFER
	.endm

; The timer has three positions at power on. In some of them the buffer has the request one cycle before LDA can see it
BLOCK_CYCLE	.macro
	jsr access_read
	lda <access_shift
	clc
	adc #\1
	clx
	jsr check_cycles
	.endm

test_block_reads:
	stz <access_known
	ACCESS
	lda IRQ_REQUEST
	jsr access_read
	lda <access_early
	clc
	adc #5
	sta <access_known
	BLOCK_READ tii, IRQ_REQUEST, MEMORY, 1
	jsr access_read
	lda <value
	sec
	sbc #15
	and #1
	sta <access_shift
	CHECK_RANGE 15, 16
	BLOCK_READ tdd, IRQ_REQUEST, MEMORY, 1
	BLOCK_CYCLE 15
	BLOCK_READ tin, IRQ_REQUEST, MEMORY, 1
	BLOCK_CYCLE 15
	BLOCK_READ tia, IRQ_REQUEST, MEMORY, 1
	BLOCK_CYCLE 15
	BLOCK_READ tai, IRQ_REQUEST, MEMORY, 1
	BLOCK_CYCLE 15
	BLOCK_READ tii, IRQ_REQUEST - 1, MEMORY, 2
	BLOCK_CYCLE 15 + 6
	rts

; A length of 0 copies 65536 bytes, and the last one is the byte before the first. The complete memory is the source, so there
; is RAM instead of the hardware page during the copy. It takes 384 units of 1024 cycles and 17 cycles more
test_length_zero:
	jsr timer_stop
	lda #$F8
	tam #0
	tin .data + 1, MEMORY, 1
	lda #$FF
	tam #0
	lda MEMORY
	CHECK $A7
	lda #99
	sta TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	DELAY 400
	lda #$F8
	tam #0
	tin .data + 1, MEMORY, 0
	lda #$FF
	tam #0
	lda TIMER_COUNT
	and #$7F
	sta <data
	lda MEMORY
	CHECK $3C
	lda <data
	CHECK 99 - 84
	jsr timer_stop
	rts
.data:
	db $3C, $A7
