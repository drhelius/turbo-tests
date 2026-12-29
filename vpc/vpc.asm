; The registers of the HuC6202 and the way to the two VDCs of the SuperGrafx

SUPERGRAFX_ONLY	= 1

ROM_ID		= $68
	.include "suite.asm"

rom_title:
	db "VPC", 0

rom_tests:
	TEST "REGISTERS", test_registers
	TEST "WIDTH BITS", test_width
	TEST "ONE BYTE", test_byte
	TEST "NOT USED", test_unused
	TEST "MIRRORS", test_mirrors
	TEST "EMPTY AREA", test_empty
	TEST "VDC ADDRESSES", test_addresses
	TEST "ST TO A AND B", test_st
	TEST "ONLY ST", test_only
	TEST "ACCESS CYCLES", test_cycles
	TEST "RAM BANKS", test_ram
	TEST "ST WITHOUT MPR0", test_unmapped
	TESTS_END

V		= VRAM_FREE
MEMORY		= RAM_FREE

; Writes a register and reads it
SAME	.macro
	lda #\2
	sta \1
	lda \1
	CHECK \3
	.endm

; Writes different words to the same address of both VDCs, with normal stores
fill:
	stz VPC_SELECT
	VDC_B R_CR, 0
	VDC_B R_HSR, $0202
	VDC_B R_HDR, $031F
	VDC_B R_VSR, $1702
	VDC_B R_VDR, 223
	VDC_B R_VCR, $000C
	VDC_B R_MWR, $0010
	jsr frame_wait
	lda #R_MAWR
	sta VDC_AR
	sta VDC2_AR
	lda #LOW(V)
	sta VDC_DL
	sta VDC2_DL
	lda #HIGH(V)
	sta VDC_DH
	sta VDC2_DH
	lda #R_VWR
	sta VDC_AR
	sta VDC2_AR
	clx
.word:
	stx VDC_DL
	stx VDC2_DL
	lda #$A0
	sta VDC_DH
	lda #$B0
	sta VDC2_DH
	inx
	bne .word
	rts

; The word of the VDC A or B in an address
WORD_A	.macro
	lda #R_MARR
	sta VDC_AR
	lda #LOW(\1)
	sta VDC_DL
	lda #HIGH(\1)
	sta VDC_DH
	lda #R_VWR
	sta VDC_AR
	lda VDC_DL
	sta <value
	lda VDC_DH
	sta <value + 1
	CHECK_WORD \2
	.endm

WORD_B	.macro
	lda #R_MARR
	sta VDC2_AR
	lda #LOW(\1)
	sta VDC2_DL
	lda #HIGH(\1)
	sta VDC2_DH
	lda #R_VWR
	sta VDC2_AR
	lda VDC2_DL
	sta <value
	lda VDC2_DH
	sta <value + 1
	CHECK_WORD \2
	.endm

vpc_restore:
	lda #$11
	sta VPC_PRIORITY
	sta VPC_PRIORITY + 1
	stz VPC_WINDOW1
	stz VPC_WINDOW1 + 1
	stz VPC_WINDOW2
	stz VPC_WINDOW2 + 1
	stz VPC_SELECT
	rts

; The CPU reads the last value of the priorities, the widths and the destination of ST
test_registers:
	SAME VPC_PRIORITY, $A5, $A5
	SAME VPC_PRIORITY + 1, $5A, $5A
	SAME VPC_WINDOW1, $C3, $C3
	SAME VPC_WINDOW2, $3C, $3C
	lda VPC_PRIORITY
	CHECK $A5
	lda #1
	sta VPC_SELECT
	lda VPC_SELECT
	stz VPC_SELECT
	CHECK 1
	lda VPC_SELECT
	CHECK 0
	jmp vpc_restore

; The widths have 10 bits, and the other ones are 0
test_width:
	SAME VPC_WINDOW1 + 1, $FF, $03
	SAME VPC_WINDOW2 + 1, $FE, $02
	lda #$FF
	sta VPC_SELECT
	lda VPC_SELECT
	stz VPC_SELECT
	CHECK 1
	lda VPC_WINDOW1 + 1
	CHECK $03
	jmp vpc_restore

; Each byte of a width is independent
test_byte:
	lda #$12
	sta VPC_WINDOW1
	lda #$02
	sta VPC_WINDOW1 + 1
	lda #$34
	sta VPC_WINDOW1
	lda VPC_WINDOW1 + 1
	CHECK $02
	lda #$01
	sta VPC_WINDOW1 + 1
	lda VPC_WINDOW1
	CHECK $34
	lda VPC_WINDOW2
	CHECK $00
	jmp vpc_restore

test_unused:
	SAME $000F, $FF, $00
	SAME $000F, $5A, $00
	rts

; The registers repeat every 32 addresses until $03FF
test_mirrors:
	lda #$96
	sta $0028
	lda VPC_PRIORITY
	CHECK $96
	lda #$69
	sta $03E9
	lda VPC_PRIORITY + 1
	CHECK $69
	lda $0029
	CHECK $69
	lda $03E8
	CHECK $96
	jmp vpc_restore

; There is nothing from $0018 to $001F
test_empty:
	lda $0018
	CHECK $FF
	lda $001A
	CHECK $FF
	lda $001F
	CHECK $FF
	lda $0038
	CHECK $FF
	rts

; $0000 is the VDC A and $0010 the VDC B, each one with its own VRAM. They repeat every 4 addresses inside their 8
test_addresses:
	jsr fill
	WORD_A V + 1, $A001
	WORD_B V + 1, $B001
	WORD_A V + 200, $A0C8
	WORD_B V + 200, $B0C8
	lda #R_MARR
	sta $0014
	lda #LOW(V + 3)
	sta $0016
	lda #HIGH(V + 3)
	sta $0017
	lda #R_VWR
	sta $0014
	lda $0016
	CHECK $03
	lda $0017
	CHECK $B0
	lda $0012
	CHECK $04
	rts

; The bit 0 of $000E sends ST0, ST1 and ST2 to one of the VDCs
test_st:
	jsr fill
	st0 #R_MAWR
	st1 #LOW(V + 5)
	st2 #HIGH(V + 5)
	st0 #R_VWR
	st1 #$11
	st2 #$C1
	lda #1
	sta VPC_SELECT
	st0 #R_MAWR
	st1 #LOW(V + 6)
	st2 #HIGH(V + 6)
	st0 #R_VWR
	st1 #$22
	st2 #$C2
	stz VPC_SELECT
	WORD_A V + 5, $C111
	WORD_B V + 5, $B005
	WORD_A V + 6, $A006
	WORD_B V + 6, $C222
	rts

; Stores and block transfers always use their address
test_only:
	jsr fill
	VDC_B R_MAWR, V + 10
	lda #1
	sta VPC_SELECT
	WORD_A V + 9, $A009
	WORD_B V + 9, $B009
	lda #R_MAWR
	sta VDC_AR
	lda #LOW(V + 10)
	sta VDC_DL
	lda #HIGH(V + 10)
	sta VDC_DH
	lda #R_VWR
	sta VDC_AR
	tia .data, VDC_DL, 4
	VDC R_MAWR, V + 12
	VDC R_VWR, $CAFE
	stz VPC_SELECT
	WORD_A V + 10, $1234
	WORD_A V + 11, $5678
	WORD_B V + 10, $B00A
	WORD_B V + 11, $B00B
	WORD_B V + 12, $CAFE
	rts
.data:
	dw $1234, $5678

; The accesses to the VPC and to the VDC B have the same extra cycle as the ones to the VDC A
test_cycles:
	MEASURE
	lda VPC_PRIORITY
	CYCLES 6
	MEASURE
	sta VPC_SELECT
	CYCLES 6
	stz VPC_SELECT
	MEASURE
	lda VDC2_SR
	CYCLES 6
	MEASURE
	lda VDC_SR
	CYCLES 6
	rts

; The banks $F8 to $FB are 32 KB of RAM. A write to one of them does not change the other ones
test_ram:
	ldx #3
.write:
	txa
	clc
	adc #$F8
	tam #3
	txa
	eor #$5A
	sta MEMORY + $4000
	dex
	bpl .write
	clx
.read:
	txa
	clc
	adc #$F8
	tam #3
	lda MEMORY + $4000
	sta <data,x
	inx
	cpx #4
	bne .read
	lda #3
	tam #3
	lda <data
	CHECK $5A
	lda <data + 1
	CHECK $5B
	lda <data + 2
	CHECK $58
	lda <data + 3
	CHECK $59
	rts

; ST0, ST1 and ST2 do not use the MPR registers, and $000E still selects their VDC
test_unmapped:
	jsr fill
	lda #1
	jsr .write
	lda #0
	jsr .write
	stz VPC_SELECT
	WORD_A V + 20, $1200
	WORD_B V + 20, $1201
	lda <data
	CHECK $F8
	lda <data + 1
	CHECK $F8
	rts
.write:
	sta VPC_SELECT
	tax
	lda #$F8
	tam #0
	tma #0
	sta <data,x
	st0 #R_MAWR
	st1 #LOW(V + 20)
	st2 #HIGH(V + 20)
	st0 #R_VWR
	cpx #0
	bne .second
	st1 #$00
	bra .high
.second:
	st1 #$01
.high:
	st2 #$12
	lda #$FF
	tam #0
	rts
