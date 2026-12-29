; ADPCM MEMORY

ZONES		= 7
ZONE_SIZE	= 14
ZONE_ALL	= ZONES * ZONE_SIZE

memory_ready:
	rts

memory_tests:
	TEST "READ POINTER", memory_reads
	TEST "CHANGED ADDRESS", memory_hold
	TEST "WRITE POINTER", memory_writes
	TEST "HALF FLAG", memory_half
	TEST "END FLAG", memory_end
	TEST "LONG LENGTH", memory_long
	TEST "LENGTH HELD", memory_held
	TEST "TIMES", memory_times
	TEST "CLOSE READS", memory_close

	.zp
m_index:	ds 1
m_place:	ds 1
m_left:		ds 1
m_control:	ds 1
m_kind:		ds 1
m_table:	ds 2
s_pointer:	ds 2
s_want:		ds 1
c_counts:	ds 5
c_nops:		ds 1
c_trial:	ds 1
c_value:	ds 3

	.bss
m_bytes:	ds ZONE_ALL
c_code:		ds 24

	.code

; Seven zones of 14 bytes, around some addresses, with 98 bytes that make each place different. The address of a zone is its fifth byte

zone_low:
	db $34, $79, $79, $34, $00, $00, $00
zone_high:
	db $12, $56, $12, $56, $00, $01, $80
zone_bytes:
	db $48, $B0, $A5, $DA, $CF, $BC, $78, $89, $D9, $59, $28, $F8, $9B, $D7
	db $24, $49, $54, $A9, $0A, $C9, $F9, $50, $5A, $37, $36, $A7, $38, $2D
	db $D1, $97, $F4, $47, $6A, $21, $16, $2F, $13, $8C, $E6, $E2, $82, $4E
	db $1A, $DC, $E0, $F3, $7B, $45, $15, $AE, $F5, $71, $53, $56, $0D, $6F
	db $C4, $30, $43, $40, $A1, $1C, $AD, $7C, $3D, $B2, $3F, $ED, $87, $8D
	db $9C, $92, $B9, $61, $02, $6C, $A0, $0B, $D6, $6E, $FB, $8E, $60, $EF
	db $04, $BF, $C6, $98, $51, $4A, $AC, $6D, $69, $90, $46, $72, $CB, $74

; Address of the zone X in a_high:a_low
zone_address:
	lda zone_low,x
	sta <a_low
	lda zone_high,x
	sta <a_high
	rts

zone_first:
	jsr zone_address
	lda <a_low
	sec
	sbc #4
	sta <a_low
	lda <a_high
	sbc #0
	sta <a_high
	rts

zones_write:
	stz <m_place
	clx
.zone:
	jsr zone_first
	jsr ad_write
	phx
	ldx <m_place
	ldy #ZONE_SIZE
.byte:
	lda zone_bytes,x
	jsr ad_put
	inx
	dey
	bne .byte
	stx <m_place
	plx
	inx
	cpx #ZONES
	bne .zone
	rts

; All the bytes of the zones in m_bytes
zones_read:
	stz <m_place
	clx
.zone:
	jsr zone_first
	jsr ad_read
	phx
	ldx <m_place
	ldy #ZONE_SIZE
.byte:
	jsr ad_get
	sta m_bytes,x
	inx
	dey
	bne .byte
	stx <m_place
	plx
	inx
	cpx #ZONES
	bne .zone
	rts

; The pointer of the reads in the zone 1 after one read, and the address of the zone 0 without any change of $180D
read_start:
	ldx #1
	jsr zone_address
	jsr ad_read
	jsr ad_get
	clx
	jsr zone_address
	jmp ad_address

control_put:
	sta AD_CONTROL
	jmp ad_wait

; Reads one byte and checks it with the next one of m_table
get_check:
	jsr ad_get
	pha
	lda [m_table]
	tax
	inc <m_table
	bne .same
	inc <m_table + 1
.same:
	pla
	jmp check_byte

; X = first sequence of reads, A = the one after the last one, m_table = the bytes. Each sequence is done two times: with two reads before
; $180D goes to 0 and two after it, and with the four reads after it
reads_run:
	sta <m_left
	stx <m_index
	jsr zones_write
.sequence:
	stz <m_kind
.kind:
	jsr read_start
	lda <m_index
	jsr sequence_run
	ldy #4
	lda <m_kind
	bne .off
	jsr .two
.off:
	cla
	jsr control_put
	jsr .two
	lda <m_kind
	beq .next
	jsr .two
.next:
	inc <m_kind
	lda <m_kind
	cmp #2
	bne .kind
	inc <m_index
	lda <m_index
	cmp <m_left
	bne .sequence
	rts
.two:
	jsr get_check
	jmp get_check

; The values of the sequence A in $180D
sequence_run:
	asl a
	asl a
	tay
.next:
	lda sequences,y
	beq .end
	jsr control_put
	iny
	bra .next
.end:
	rts
sequences:
	db $08, 0, 0, 0
	db $0C, 0, 0, 0
	db $0C, $08, 0, 0
	db $08, $0C, $08, 0
	db $04, 0, 0, 0
	db $04, $08, 0, 0
	db $02, 0, 0, 0
	db $03, 0, 0, 0
	db $03, $02, 0, 0
	db $02, $03, $02, 0
	db $01, 0, 0, 0
READ_SEQUENCES	= 6

; All the sequences, and the first one is the usual one. The first byte is the last one that was read before, and the second one has halves
; of two places
memory_reads:
	lda #LOW(.bytes)
	sta <m_table
	lda #HIGH(.bytes)
	sta <m_table + 1
	clx
	lda #READ_SEQUENCES
	jmp reads_run
.bytes:
	db $C9, $FC, $CC, $CF
	db $C9, $F9, $50, $5A
	db $C9, $FF, $FF, $FB
	db $C9, $FB, $C7, $88
	db $C9, $CC, $CC, $CF
	db $C9, $CF, $BC, $78
	db $C9, $CC, $CC, $CF
	db $C9, $CF, $BC, $78
	db $C9, $FF, $FF, $95
	db $C9, $95, $05, $A3
	db $C9, $FC, $CC, $CF
	db $C9, $F9, $50, $5A

; The address changes with the bit 3 on: the low byte, the high byte, or both. Then the same in the first bytes of the memory, after $00FF
; and after $7FFF
memory_hold:
	lda #LOW(.bytes)
	sta <m_table
	lda #HIGH(.bytes)
	sta <m_table + 1
	jsr zones_write
	lda #1
	sta <m_index
.change:
	jsr read_start
	lda #$08
	jsr control_put
	bbr0 <m_index, .high
	lda zone_low + 1
	sta AD_ADDRESS
	jsr ad_wait
.high:
	bbr1 <m_index, .changed
	lda zone_high + 1
	sta AD_ADDRESS + 1
	jsr ad_wait
.changed:
	jsr get_check
	cla
	jsr control_put
	jsr .four
	inc <m_index
	lda <m_index
	cmp #4
	bne .change
.limit:
	jsr read_start
	ldx <m_index
	jsr zone_address
	jsr ad_address
	lda #$08
	jsr control_put
	jsr get_check
	cla
	jsr control_put
	jsr get_check
	jsr .four
	inc <m_index
	lda <m_index
	cmp #ZONES
	bne .limit
	rts
.four:
	jsr get_check
	jsr get_check
	jsr get_check
	jmp get_check
.bytes:
	db $C9, $F6, $6A, $21, $16
	db $C9, $F7, $7B, $45, $15
	db $C9, $F0, $0A, $C9, $F9
	db $C9, $FA, $A1, $1C, $AD, $7C
	db $C9, $F0, $02, $6C, $A0, $0B
	db $C9, $F5, $51, $4A, $AC, $6D

; The sequences of the writes, with $E1 and $D2. The first one is written before $180D goes to 0, or both after it. Then the address changes
; with the bit 1 on. Each check is a sequence, and its values are the ones of the first byte of the memory that is not right
memory_writes:
	stz <m_index
.sequence:
	jsr zones_write
	lda <m_index
	cmp #10
	bcs .hold
	ldx #1
	jsr zone_address
	jsr ad_write
	clx
	jsr zone_address
	jsr ad_address
	lda <m_index
	lsr a
	clc
	adc #READ_SEQUENCES
	jsr sequence_run
	bbr0 <m_index, .first
	cla
	jsr control_put
	lda #$E1
	jsr ad_put
	bra .second
.hold:
	clx
	jsr zone_address
	jsr ad_address
	lda #$02
	jsr control_put
	lda <m_index
	sec
	sbc #9
	sta <m_kind
	bbr0 <m_kind, .high
	lda zone_low + 1
	sta AD_ADDRESS
	jsr ad_wait
.high:
	bbr1 <m_kind, .first
	lda zone_high + 1
	sta AD_ADDRESS + 1
	jsr ad_wait
.first:
	lda #$E1
	jsr ad_put
	cla
	jsr control_put
.second:
	lda #$D2
	jsr ad_put
	jsr zones_read
	jsr writes_check
	inc <m_index
	lda <m_index
	cmp #13
	bne .sequence
	rts

; Changes m_bytes with the bytes that the sequence has to write, so it has to be zone_bytes again
writes_check:
	lda <m_index
	sta <m_left
	asl a
	clc
	adc <m_left
	asl a
	tay
	lda #3
	sta <m_left
	stz <m_kind
.byte:
	ldx .changes,y
	bmi .known
	lda <m_kind
	bne .known
	lda m_bytes,x
	cmp .changes + 1,y
	bne .wrong
	lda zone_bytes,x
	sta m_bytes,x
.known:
	iny
	iny
	dec <m_left
	bne .byte
	clx
.other:
	lda m_bytes,x
	cmp zone_bytes,x
	bne .changed
	inx
	cpx #ZONE_ALL
	bne .other
	dex
.changed:
	ldy zone_bytes,x
	lda m_bytes,x
	bra .check
.wrong:
	pha
	lda .changes + 1,y
	tay
	pla
.check:
	sty <m_place
	ldx <m_place
	jmp check_byte
.changes:
	db 4, $D2, 18, $EA, $FF, 0
	db 18, $E1, 19, $D2, $FF, 0
	db 18, $1D, 19, $29, $FF, 0
	db 18, $0E, 19, $1D, 20, $29
	db 4, $D2, $FF, 0, $FF, 0
	db 4, $E1, 5, $D2, $FF, 0
	db 4, $D2, $FF, 0, $FF, 0
	db 4, $E1, 5, $D2, $FF, 0
	db 18, $1D, 19, $29, $FF, 0
	db 18, $0E, 19, $1D, 20, $29
	db 32, $D2, $FF, 0, $FF, 0
	db 46, $D2, $FF, 0, $FF, 0
	db 18, $D2, $FF, 0, $FF, 0

; The scripts of the length. Each step is one check, with the flags after it: 1 is the bit 0 of $180C, 4 and 8 are the bits 2 and 3 of $1803.
; S_COUNT checks the number of reads until the end flag

S_RESET	.macro
	db 1, \1
	.endm
S_LENGTH	.macro
	db 2, \2, LOW(\1), HIGH(\1)
	.endm
S_READ	.macro
	db 3, \1
	.endm
S_WRITE	.macro
	db 4, \1
	.endm
S_COUNT	.macro
	db 5, \1
	.endm
S_MANY	.macro
	db 6, \2, LOW(\1), HIGH(\1)
	.endm
S_HOLD	.macro
	db 7, \2, LOW(\1), HIGH(\1)
	.endm
S_ADDRESS	.macro
	db 8, \2, LOW(\1), HIGH(\1)
	.endm
S_CLEAR	.macro
	db 9, \1
	.endm
S_END	.macro
	db 0
	.endm

SCRIPT	.macro
	lda #LOW(\1)
	ldx #HIGH(\1)
	jmp script_run
	.endm

script_run:
	sta <s_pointer
	stx <s_pointer + 1
.step:
	jsr script_byte
	beq .end
	asl a
	tax
	phx
	jsr script_byte
	sta <s_want
	plx
	jsr .run
	ldx <s_want
	jsr check_byte
	bra .step
.end:
	rts
.run:
	jmp [.steps,x]
.steps:
	dw 0, .reset, .length, .read, .write, .count, .many, .hold, .address, .clear
; The length 0 is after the check, because the one that a reset leaves is another question. It does not change the flags
.reset:
	jsr ad_reset
	jsr ad_flags
	pha
	stz <a_low
	stz <a_high
	jsr ad_length
	pla
	rts
.length:
	jsr script_address
	jsr ad_length
	jmp ad_flags
.read:
	jsr ad_get
	jmp ad_flags
.write:
	lda #$08
	jsr ad_put
	jmp ad_flags
.count:
	clx
.reads:
	lda AD_STATUS
	and #AD_END
	bne .counted
	jsr ad_get
	inx
	bne .reads
	dex
.counted:
	txa
	rts
.many:
	jsr script_address
	jsr ad_many
	jmp ad_flags
.hold:
	jsr script_address
	jsr ad_address
	lda #AD_LENGTH
	jsr control_put
	jmp ad_flags
.address:
	jsr script_address
	jsr ad_address
	jsr ad_wait
	jmp ad_flags
.clear:
	cla
	jsr control_put
	jmp ad_flags

script_byte:
	lda [s_pointer]
	inc <s_pointer
	bne .same
	inc <s_pointer + 1
.same:
	cmp #0
	rts

script_address:
	jsr script_byte
	sta <a_low
	jsr script_byte
	sta <a_high
	rts

; Writes a_high:a_low bytes. Each one starts after the end of the last one
ad_many:
	bbs0 <a_blocked, .rts
	ldx <a_low
	ldy <a_high
	inx
	iny
	bra .next
.byte:
	lda #$08
	sta AD_DATA
	jsr .rts
	jsr .rts
	jsr ad_ready
	lda <a_blocked
	bne .rts
.next:
	dex
	bne .byte
	dey
	bne .byte
	jmp ad_wait
.rts:
	rts

; The half flag depends on the length before each access: on with less than $8000. A write adds one, and a read takes one off
memory_half:
	SCRIPT .script
.script:
	S_RESET 0
	S_LENGTH $7FFE, 0
	S_WRITE 4
	S_WRITE 4
	S_WRITE 0
	S_READ 0
	S_READ 4
	S_READ 4
	S_RESET 0
	S_LENGTH $7FFF, 0
	S_READ 4
	S_WRITE 4
	S_WRITE 4
	S_WRITE 0
	S_RESET 0
	S_LENGTH $8000, 0
	S_READ 4
	S_WRITE 4
	S_WRITE 0
	S_READ 0
	S_READ 4
	S_RESET 0
	S_LENGTH $8000, 0
	S_WRITE 0
	S_READ 0
	S_READ 4
	S_RESET 0
	S_LENGTH $8002, 0
	S_READ 0
	S_READ 0
	S_READ 4
	S_READ 4
	S_RESET 0
	S_LENGTH $FFFF, 0
	S_WRITE 0
	S_WRITE 0
	S_READ 0
	S_READ 0
	S_READ 0
	S_END

; The end comes with an access at zero and not with the one that leaves zero. A new length turns off the end flag and not the half flag, and a
; reset turns off both
memory_end:
	SCRIPT .script
.script:
	S_RESET 0
	S_LENGTH 0, 0
	S_READ 9
	S_READ 9
	S_WRITE 13
	S_READ 13
	S_READ 13
	S_RESET 0
	S_LENGTH 1, 0
	S_READ 4
	S_READ 9
	S_WRITE 13
	S_READ 13
	S_RESET 0
	S_LENGTH 0, 0
	S_WRITE 13
	S_READ 13
	S_READ 13
	S_RESET 0
	S_LENGTH 5, 0
	S_COUNT 6
	S_WRITE 13
	S_WRITE 13
	S_LENGTH 3, 4
	S_COUNT 4
	S_RESET 0
	S_WRITE 13
	S_LENGTH $FFFF, 4
	S_READ 0
	S_RESET 0
	S_WRITE 13
	S_RESET 0
	S_END

; The writes continue to count after the end, and the reads do not. The count has more than 16 bits
memory_long:
	SCRIPT .script
.script:
	S_RESET 0
	S_READ 9
	S_MANY 32767, 13
	S_WRITE 13
	S_READ 13
	S_WRITE 9
	S_WRITE 9
	S_RESET 0
	S_WRITE 13
	S_READ 13
	S_READ 13
	S_READ 13
	S_MANY 32767, 13
	S_WRITE 9
	S_READ 9
	S_WRITE 9
	S_RESET 0
	S_LENGTH $FFFF, 0
	S_WRITE 0
	S_MANY 65535, 0
	S_WRITE 0
	S_WRITE 13
	S_WRITE 13
	S_COUNT 0
	S_END

; With the bit 4 of $180D on, the length is always the address. It counts again when the bit goes off
memory_held:
	SCRIPT .script
.script:
	S_RESET 0
	S_HOLD 3, 0
	S_ADDRESS 1, 0
	S_CLEAR 0
	S_COUNT 2
	S_RESET 0
	S_HOLD 2, 0
	S_WRITE 4
	S_WRITE 4
	S_CLEAR 4
	S_COUNT 3
	S_RESET 0
	S_HOLD 4, 0
	S_READ 4
	S_READ 4
	S_CLEAR 4
	S_COUNT 5
	S_RESET 0
	S_HOLD 0, 0
	S_READ 4
	S_READ 4
	S_CLEAR 4
	S_READ 9
	S_RESET 0
	S_LENGTH 9, 0
	S_ADDRESS 2, 0
	S_COUNT 10
	S_END

; How many of 24 accesses are not finished some cycles later. The memory has a turn for the CPU every 12 cycles more or less, so in the
; middle distances only some of them are

BUSY	.macro
	lda #LOW(\1)
	sta <m_table
	lda #HIGH(\1)
	sta <m_table + 1
	lda #\2
	jsr busy_count
	.endm

memory_times:
	BUSY .write_7, AD_WRITING
	CHECK_CYCLES 24
	BUSY .write_15, AD_WRITING
	CHECK_RANGE 1, 23
	BUSY .write_31, AD_WRITING
	CHECK_CYCLES 0
	BUSY .read_15, AD_READING
	CHECK_CYCLES 24
	BUSY .read_23, AD_READING
	CHECK_RANGE 1, 23
	BUSY .read_37, AD_READING
	CHECK_CYCLES 0
	rts
; The number is the distance between the two accesses, in cycles
.write_7:
	sta AD_DATA
	nop
	lda AD_STATUS
	rts
.write_15:
	sta AD_DATA
	ds 5, $EA
	lda AD_STATUS
	rts
.write_31:
	sta AD_DATA
	ds 13, $EA
	lda AD_STATUS
	rts
.read_15:
	lda AD_DATA
	ds 5, $EA
	lda AD_STATUS
	rts
.read_23:
	lda AD_DATA
	ds 9, $EA
	lda AD_STATUS
	rts
.read_37:
	lda AD_DATA
	ds 16, $EA
	lda AD_STATUS
	rts

busy_count:
	sta <m_kind
	stz <value
	stz <value + 1
	ldy #24
.trial:
	jsr ad_ready
	bbs0 <a_blocked, .end
	lda #$08
	jsr .run
	and <m_kind
	beq .free
	inc <value
.free:
	jsr ad_wait
	tya
	and #$07
	inc a
	jsr delay
	dey
	bne .trial
.end:
	rts
.run:
	jmp [m_table]

; Two reads with 5 to 31 cycles between them, 24 times each distance. The bytes are $50, $61 and $72, and the length is 1, so the end flag tells
; if the second read was accepted. There are four possible results:
;	the second read gives $50 or $60 and is lost
;	it gives $61 and is lost
;	it gives $61 and is accepted
memory_close:
	stz <a_low
	lda #$30
	sta <a_high
	jsr ad_write
	lda #$50
.fill:
	jsr ad_put
	clc
	adc #$11
	cmp #$C7
	bne .fill
	stz <c_counts
	tii c_counts, c_counts + 1, 4
	stz <c_nops
.distance:
	jsr close_build
	lda #24
	sta <c_trial
.trial:
	jsr close_trial
	dec <c_trial
	bne .trial
	lda <c_nops
	bne .longer
; At 5 cycles all of them are lost, and none has the new byte
	lda <c_counts + 2
	clc
	adc <c_counts + 3
	jsr .set
	CHECK_CYCLES 0
.longer:
	inc <c_nops
	lda <c_nops
	cmp #13
	bne .not_last
	stz <c_counts + 3
.not_last:
	cmp #14
	bne .distance
; At 31 cycles all of them are accepted. The ones before are not in this number
	lda <c_counts + 3
	jsr .set
	CHECK_CYCLES 24
	lda <c_counts + 1
	jsr .set
	CHECK_RANGE 1, 255
	lda <c_counts + 4
	jsr .set
	CHECK_CYCLES 0
	rts
.set:
	sta <value
	stz <value + 1
	rts

; LDA AD_DATA, the number of NOP in c_nops, LDX AD_DATA and RTS
close_build:
	tii .first, c_code, 3
	ldx #3
	ldy <c_nops
	beq .second
.nop:
	lda #$EA
	sta c_code,x
	inx
	dey
	bne .nop
.second:
	cly
.byte:
	lda .last,y
	sta c_code,x
	inx
	iny
	cpy #4
	bne .byte
	rts
.first:
	db $AD, LOW(AD_DATA), HIGH(AD_DATA)
.last:
	db $AE, LOW(AD_DATA), HIGH(AD_DATA), $60

close_trial:
	stz <a_low
	lda #$30
	sta <a_high
	jsr ad_read
	lda #1
	sta <a_low
	stz <a_high
	jsr ad_length
	lda <c_trial
	jsr delay
	jsr c_code
	jsr ad_wait
	stx <c_value + 1
	ldy AD_STATUS
	cmp #$50
	bne .other
	jsr ad_get
	sta <c_value + 2
	tya
	and #AD_END
	bne .accepted
	lda <c_value + 2
	cmp #$61
	bne .other
	lda <c_value + 1
	clx
	cmp #$50
	beq .count
	inx
	cmp #$60
	beq .count
	inx
	cmp #$61
	beq .count
	bra .other
.accepted:
	lda <c_value + 2
	cmp #$72
	bne .other
	lda <c_value + 1
	cmp #$61
	bne .other
	ldx #3
	bra .count
.other:
	ldx #4
.count:
	inc <c_counts,x
	bne .end
	dec <c_counts,x
.end:
	rts
