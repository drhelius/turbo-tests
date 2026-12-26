; ARCADE CARD

CARD_VALUE	= $1AE0
CARD_ID		= $1AFC
CARD_BASE	= 2
CARD_OFFSET	= 5
CARD_STEP	= 7
CARD_CONTROL	= 9
CARD_ADD	= 10
PORT1		= AC_PORT + $10
PORT3		= AC_PORT + $30
CARD_WINDOW	= $6000
CARD_BANK	= $40
CARD_PLACE	= $012340

card_ready:
	ldx #3
.byte:
	lda CARD_ID,x
	cmp .id,x
	bne .none
	dex
	bpl .byte
	rts
.none:
	inc <absent
	rts
.id:
	db $00, $00, $10, $51

card_tests:
	TEST "REGISTERS", card_registers
	TEST "SHIFTER", card_shifter
	TEST "ADDRESS", card_address
	TEST "INCREMENT", card_increment
	TEST "ADD OFFSET", card_add
	TEST "BANKS", card_banks
	TEST "LOST WRITE", card_lost

	.zp
i_row:		ds 2
i_index:	ds 1
i_left:		ds 1
i_step:		ds 1

	.code

; ROWS table, count: the next loop uses the rows of a table with i_row
ROWS	.macro
	lda #LOW(\1)
	sta <i_row
	lda #HIGH(\1)
	sta <i_row + 1
	lda #\2
	sta <i_left
	.endm

; The next row, of A bytes. Z set after the last one
row_next:
	clc
	adc <i_row
	sta <i_row
	bcc .same
	inc <i_row + 1
.same:
	dec <i_left
	rts

; The base and the offset of the port 0 from the bytes 1 to 5 of the row, without any action, and then the control from the byte 0
row_port:
	stz AC_PORT + CARD_CONTROL
	ldy #1
.byte:
	lda [i_row],y
	sta AC_PORT + CARD_BASE - 1,y
	iny
	cpy #6
	bne .byte
	lda [i_row]
	sta AC_PORT + CARD_CONTROL
	rts

; Checks A registers of the card from X with the bytes of the row from Y
row_check:
	sta <i_step
.byte:
	phx
	phy
	lda [i_row],y
	tay
	lda AC_PORT,x
	pha
	tya
	tax
	pla
	jsr check_byte
	ply
	plx
	inx
	iny
	dec <i_step
	bne .byte
	rts

; The base of the port 3 from the bytes of the row from Y, without increment
row_other:
	stz PORT3 + CARD_CONTROL
	clx
.byte:
	lda [i_row],y
	sta PORT3 + CARD_BASE,x
	iny
	inx
	cpx #3
	bne .byte
	rts

; Different values in the registers of the four ports, that are read later. The bit 7 of the control is 0, and the registers 11 to 15 are $FF
card_registers:
	stz AC_PORT + $09
	stz AC_PORT + $19
	stz AC_PORT + $29
	stz AC_PORT + $39
	clx
.write:
	txa
	and #$0F
	cmp #2
	bcc .next
	cmp #9
	bcs .next
	jsr .number
	sta AC_PORT,x
.next:
	inx
	cpx #$40
	bne .write
	clx
.read:
	stx <i_index
	txa
	and #$0F
	cmp #2
	bcc .skip
	cmp #9
	beq .skip
	cmp #10
	beq .skip
	bcs .empty
	jsr .number
	bra .compare
.empty:
	lda #$FF
.compare:
	ldy <i_index
	tax
	lda AC_PORT,y
	jsr check_byte
.skip:
	ldx <i_index
	inx
	cpx #$40
	bne .read
	lda #$D5
	sta AC_PORT + CARD_CONTROL
	lda #$AA
	sta PORT3 + CARD_CONTROL
	lda AC_PORT + CARD_CONTROL
	CHECK $55
	lda PORT3 + CARD_CONTROL
	CHECK $2A
	stz AC_PORT + CARD_CONTROL
	stz PORT3 + CARD_CONTROL
	stz <i_index
.copy:
	ldx <i_index
	lda .copies,x
	tay
	lda $1A00,y
	CHECK $FF
	inc <i_index
	lda <i_index
	cmp #5
	bne .copy
	rts
.number:
	txa
	eor #$A7
	rts
.copies:
	db $42, $72, $82, $C2, $D2

; The number of 32 bits is written one byte at a time, and the action comes with the write of the count, that reads back its low 4 bits. At the
; end, a byte changes between two shifts
card_shifter:
	ROWS shifts, SHIFTS
.row:
	cly
.byte:
	lda [i_row],y
	sta CARD_VALUE,y
	iny
	cpy #4
	bne .byte
	lda [i_row],y
	tax
	iny
	lda [i_row],y
	sta AC_PORT,x
	and #$0F
	pha
	lda AC_PORT,x
	plx
	jsr check_byte
	lda #4
	ldx #$E0
	ldy #6
	jsr row_check
	lda #10
	jsr row_next
	bne .row
	lda #$FF
	sta CARD_VALUE + 1
	lda #$04
	sta CARD_VALUE + 4
	lda CARD_VALUE
	CHECK $00
	lda CARD_VALUE + 1
	CHECK $FC
	lda CARD_VALUE + 2
	CHECK $2F
	lda CARD_VALUE + 3
	CHECK $1A
	rts

; The base plus the offset, with and without a sign, in 21 bits. The port 3 writes a different byte in each address and the port 0 reads it.
; Then the port 0 writes and the port 3 reads
card_address:
	ROWS addresses, ADDRESSES
.write:
	ldy #6
	jsr row_other
	lda <i_left
	sta PORT3
	lda #9
	jsr row_next
	bne .write
	ROWS addresses, ADDRESSES
.read:
	jsr row_port
	lda AC_PORT
	ldx <i_left
	jsr check_byte
	lda #9
	jsr row_next
	bne .read
	ROWS addresses, ADDRESSES
.change:
	jsr row_port
	lda <i_left
	eor #$FF
	sta AC_PORT
	ldy #6
	jsr row_other
	lda <i_left
	eor #$FF
	tax
	lda PORT3
	jsr check_byte
	lda #9
	jsr row_next
	bne .change
	rts

; Three reads, and the base and the offset after them. Then three writes and their places, because the increment comes after the access
card_increment:
	ROWS increments, INCREMENTS
.row:
	jsr row_port
	ldy #6
	lda [i_row],y
	sta AC_PORT + CARD_STEP
	iny
	lda [i_row],y
	sta AC_PORT + CARD_STEP + 1
	lda AC_PORT
	lda AC_PORT + 1
	lda AC_PORT
	lda #5
	ldx #CARD_BASE
	ldy #8
	jsr row_check
	lda #13
	jsr row_next
	bne .row
	jsr card_place
	lda #$A1
	sta AC_PORT
	inc a
	sta AC_PORT + 1
	inc a
	sta AC_PORT
	stz <i_index
.byte:
	lda <i_index
	jsr other_read
	pha
	lda <i_index
	clc
	adc #$A1
	tax
	pla
	jsr check_byte
	inc <i_index
	lda <i_index
	cmp #3
	bne .byte
	rts

; The port 0 at CARD_PLACE, with an increment of 1 in the base
card_place:
	stz AC_PORT + CARD_CONTROL
	lda #LOW(CARD_PLACE)
	sta AC_PORT + CARD_BASE
	lda #HIGH(CARD_PLACE)
	sta AC_PORT + CARD_BASE + 1
	lda #CARD_PLACE >> 16
	sta AC_PORT + CARD_BASE + 2
	lda #1
	sta AC_PORT + CARD_STEP
	stz AC_PORT + CARD_STEP + 1
	lda #$11
	sta AC_PORT + CARD_CONTROL
	rts

; The port 3 reads or writes the byte CARD_PLACE + A. X has the byte to write
other_read:
	jsr other_place
	lda PORT3
	rts
other_write:
	jsr other_place
	stx PORT3
	rts
other_place:
	stz PORT3 + CARD_CONTROL
	clc
	adc #LOW(CARD_PLACE)
	sta PORT3 + CARD_BASE
	lda #HIGH(CARD_PLACE)
	sta PORT3 + CARD_BASE + 1
	lda #CARD_PLACE >> 16
	sta PORT3 + CARD_BASE + 2
	rts

; The bits 5 and 6 of the control choose the register that adds the offset to the base with its write
card_add:
	ROWS adds, ADDS
.row:
	jsr row_port
	ldy #6
	lda [i_row],y
	tax
	iny
	lda [i_row],y
	sta AC_PORT,x
	lda #5
	ldx #CARD_BASE
	ldy #8
	jsr row_check
	lda #13
	jsr row_next
	bne .row
	rts

; The banks $40 to $43 are the data of the ports 0 to 3, in all their addresses. A block transfer moves the port once for each byte
card_banks:
	lda #CARD_BANK
	tam #3
	jsr card_place
	tii .bytes, CARD_WINDOW + $100, 16
	lda AC_PORT + CARD_BASE
	CHECK LOW(CARD_PLACE + 16)
	clx
.port:
	stx <i_index
	txa
	asl a
	asl a
	asl a
	asl a
	tax
	stz AC_PORT + CARD_CONTROL,x
	lda <i_index
	clc
	adc #LOW(CARD_PLACE)
	sta AC_PORT + CARD_BASE,x
	lda #HIGH(CARD_PLACE)
	sta AC_PORT + CARD_BASE + 1,x
	lda #CARD_PLACE >> 16
	sta AC_PORT + CARD_BASE + 2,x
	lda #1
	sta AC_PORT + CARD_STEP,x
	stz AC_PORT + CARD_STEP + 1,x
	lda #$11
	sta AC_PORT + CARD_CONTROL,x
	ldx <i_index
	inx
	cpx #4
	bne .port
	clx
.read:
	stx <i_index
	txa
	ora #CARD_BANK
	tam #3
	lda CARD_WINDOW + $1234
	ldx <i_index
	pha
	lda .bytes,x
	tax
	pla
	jsr check_byte
	ldx <i_index
	inx
	cpx #4
	bne .read
	clx
.base:
	stx <i_index
	txa
	asl a
	asl a
	asl a
	asl a
	tay
	txa
	sec
	adc #LOW(CARD_PLACE)
	tax
	lda AC_PORT + CARD_BASE,y
	jsr check_byte
	ldx <i_index
	inx
	cpx #4
	bne .base
	lda #CARD_BANK + 1
	tam #3
	tii CARD_WINDOW, sector, 8
	lda PORT1 + CARD_BASE
	CHECK LOW(CARD_PLACE + 10)
	stz <i_index
.byte:
	ldy <i_index
	ldx .bytes + 2,y
	lda sector,y
	jsr check_byte
	inc <i_index
	lda <i_index
	cmp #8
	bne .byte
	rts
.bytes:
	db $3C, $A5, $01, $FE, $77, $10, $C8, $5B, $92, $0D, $E4, $6F, $B0, $28, $D3, $49

; LOST advance, first, second, third: checks how much the base moved, and three bytes from CARD_PLACE
LOST	.macro
	stz AC_PORT + CARD_CONTROL
	lda AC_PORT + CARD_BASE
	CHECK LOW(CARD_PLACE + \1)
	cla
	jsr other_read
	CHECK \2
	lda #1
	jsr other_read
	CHECK \3
	lda #2
	jsr other_read
	CHECK \4
	.endm

; $10, $20 and $30 at CARD_PLACE, and the port 0 there
lost_start:
	ldx #$10
	cla
	jsr other_write
	ldx #$20
	lda #1
	jsr other_write
	ldx #$30
	lda #2
	jsr other_write
	jmp card_place

; At high speed, the write that comes 2 cycles after a read of the data is lost, and the port moves once. At low speed it goes to the next
; address. LDA and STA have more time between them, and the registers take the write
card_lost:
	jsr lost_start
	inc AC_PORT
	LOST 1, $10, $20, $30
	jsr lost_start
	lda #$0F
	tsb AC_PORT
	LOST 1, $10, $20, $30
	jsr lost_start
	tii AC_PORT, AC_PORT, 1
	LOST 1, $10, $20, $30
	jsr lost_start
	csl
	inc AC_PORT
	csh
	LOST 2, $10, $11, $30
	jsr lost_start
	csl
	tii AC_PORT, AC_PORT, 1
	csh
	LOST 2, $10, $10, $30
	jsr lost_start
	lda AC_PORT
	sta AC_PORT
	LOST 2, $10, $10, $30
	jsr lost_start
	tii AC_PORT, AC_PORT + CARD_STEP, 1
	lda AC_PORT + CARD_STEP
	CHECK $10
	LOST 1, $10, $20, $30
	rts

; Value, register, count and result. The bits 4 to 7 of the count are not used
shifts:
	db $F3, $A5, $C2, $81, $E4, $01, $E6, $4B, $85, $03
	db $F3, $A5, $C2, $81, $E4, $07, $80, $F9, $52, $E1
	db $F3, $A5, $C2, $81, $E4, $08, $A5, $C2, $81, $00
	db $F3, $A5, $C2, $81, $E4, $0F, $F9, $52, $E1, $40
	db $F3, $A5, $C2, $81, $E4, $00, $F3, $A5, $C2, $81
	db $F3, $A5, $C2, $81, $E4, $31, $E6, $4B, $85, $03
	db $F3, $A5, $C2, $81, $E4, $F8, $A5, $C2, $81, $00
	db $F3, $A5, $C2, $81, $E5, $01, $E7, $4B, $85, $03
	db $F3, $A5, $C2, $81, $E5, $07, $C0, $F9, $52, $E1
	db $F3, $A5, $C2, $81, $E5, $08, $A5, $C2, $81, $F3
	db $F3, $A5, $C2, $81, $E5, $0F, $F9, $52, $E1, $C0
	db $F3, $A5, $C2, $81, $E5, $00, $F3, $A5, $C2, $81
	db $F3, $A5, $C2, $81, $E5, $31, $E7, $4B, $85, $03
	db $F3, $A5, $C2, $81, $E5, $F8, $A5, $C2, $81, $F3
	db $78, $56, $34, $12, $E4, $03, $C0, $B3, $A2, $91
SHIFTS		= (* - shifts) / 10

; Control, base, offset and address
addresses:
	db $02, $10, $00, $00, $FF, $7F, $0F, $80, $00
	db $02, $10, $00, $00, $00, $80, $10, $80, $00
	db $0A, $10, $00, $00, $00, $80, $10, $80, $1F
	db $0A, $20, $00, $00, $FF, $7F, $1F, $80, $00
	db $08, $34, $12, $00, $78, $56, $34, $12, $00
	db $02, $FE, $FF, $1F, $03, $00, $01, $00, $00
	db $00, $40, $00, $E0, $00, $00, $40, $00, $00
	db $0A, $05, $00, $FF, $F0, $FF, $F5, $FF, $1E
	db $02, $F0, $FF, $FF, $30, $00, $20, $00, $00
ADDRESSES	= (* - addresses) / 9

; Control, base, offset and increment, and then the base and the offset after three accesses
increments:
	db $01, $00, $01, $00, $FE, $FF, $01, $00, $00, $01, $00, $01, $00
	db $11, $FE, $FF, $1F, $34, $12, $01, $00, $01, $00, $20, $34, $12
	db $11, $FE, $FF, $FF, $00, $00, $01, $00, $01, $00, $00, $00, $00
	db $11, $01, $00, $03, $00, $00, $FF, $FF, $FE, $FF, $05, $00, $00
	db $15, $01, $00, $03, $00, $00, $FF, $FF, $FE, $FF, $02, $00, $00
	db $15, $00, $01, $00, $AA, $55, $FF, $7F, $FD, $80, $01, $AA, $55
	db $13, $00, $02, $00, $10, $00, $00, $01, $00, $05, $00, $10, $00
	db $03, $00, $02, $00, $00, $80, $01, $80, $00, $02, $00, $03, $00
	db $05, $00, $03, $00, $02, $00, $FF, $FF, $00, $03, $00, $FF, $FF
	db $0B, $00, $04, $00, $FE, $7F, $01, $00, $00, $04, $00, $01, $80
	db $16, $00, $05, $00, $10, $00, $05, $00, $00, $05, $00, $10, $00
INCREMENTS	= (* - increments) / 13

; Control, base, offset, register, value, and the base and the offset after the write
adds:
	db $20, $00, $10, $00, $34, $12, $05, $56, $56, $22, $00, $56, $12
	db $20, $00, $10, $00, $34, $12, $06, $56, $00, $10, $00, $34, $56
	db $20, $00, $10, $00, $34, $12, $0A, $56, $00, $10, $00, $34, $12
	db $40, $00, $10, $00, $34, $12, $05, $56, $00, $10, $00, $56, $12
	db $40, $00, $10, $00, $34, $12, $06, $56, $34, $66, $00, $34, $56
	db $40, $00, $10, $00, $34, $12, $0A, $56, $00, $10, $00, $34, $12
	db $60, $00, $10, $00, $34, $12, $05, $56, $00, $10, $00, $56, $12
	db $60, $00, $10, $00, $34, $12, $06, $56, $00, $10, $00, $34, $56
	db $60, $00, $10, $00, $34, $12, $0A, $56, $34, $22, $00, $34, $12
	db $00, $00, $10, $00, $34, $12, $0A, $56, $00, $10, $00, $34, $12
	db $20, $00, $10, $00, $34, $12, $05, $34, $34, $22, $00, $34, $12
	db $40, $00, $10, $00, $34, $12, $06, $12, $34, $22, $00, $34, $12
	db $48, $00, $20, $01, $10, $00, $06, $FF, $10, $1F, $01, $10, $FF
	db $40, $00, $20, $01, $10, $00, $06, $FF, $10, $1F, $02, $10, $FF
	db $68, $10, $00, $00, $00, $80, $0A, $00, $10, $80, $FF, $00, $80
	db $60, $F0, $FF, $FF, $20, $00, $0A, $00, $10, $00, $00, $20, $00
ADDS		= (* - adds) / 13
