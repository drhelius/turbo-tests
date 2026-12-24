; The hardware page of the CPU: the buffer of the I/O area, the mirrors of the registers, and what each access touches

ROM_ID		= $18
	.include "suite.asm"

rom_title:
	db "BUS", 0

rom_tests:
	TEST "BUFFER WRITE", test_write
	TEST "BUFFER READ", test_read
	TEST "BUFFER KEPT", test_kept
	TEST "SOUND READ", test_sound
	TEST "IRQ UPPER BITS", test_upper
	TEST "IRQ MIRRORS", test_irq_mirrors
	TEST "BLOCK READ I/O", test_block_io
	TEST "BLOCK READ VCE", test_block_vce
	TEST "VCE UNUSED", test_vce_unused
	TEST "VCE MIRRORS", test_vce_mirrors
	TEST "VDC MIRRORS", test_vdc_mirrors
	TEST "STORE NO READ", test_store
	TEST "INDEX CARRY", test_carry
	TEST "ST WITH MPR0", test_st
	TEST "RAM BANKS", test_ram
	TESTS_END

MEMORY		= RAM_FREE
VRAM_TEST	= VRAM_FREE

; Writes a byte to an address, and reads the buffer in $1400
WRITE_CASE	.macro
	stz IO_BUFFER
	lda #\2
	sta \1
	lda IO_BUFFER
	CHECK \2
	.endm

; Puts a byte in the buffer, reads an address, and then reads the buffer
READ_CASE	.macro
	lda #\1
	sta IO_BUFFER
	lda \2
	lda IO_BUFFER
	CHECK \3
	.endm

; A write to any chip from $0800 to $17FF leaves its byte in the buffer
test_write:
	WRITE_CASE IO_BUFFER, $A5
	WRITE_CASE $1401, $5A
	WRITE_CASE IRQ_MASK, $AF
	WRITE_CASE IRQ_REQUEST, $C3
	WRITE_CASE PSG_SELECT, $95
	WRITE_CASE TIMER_COUNT, $69
	WRITE_CASE IO_PORT, $96
	stz IO_PORT
	lda #$07
	sta IRQ_MASK
	rts

; A read of the timer or of the interrupt controller leaves there the byte that the CPU got
test_read:
	lda #6
	sta TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	stz TIMER_CTRL
	lda #IRQ_1 + IRQ_TIMER
	sta IRQ_MASK
	READ_CASE $A0, IRQ_MASK, $A6
	READ_CASE $58, IRQ_MASK, $5E
	READ_CASE $80, TIMER_COUNT, $86
	READ_CASE $70, TIMER_COUNT, $06
	stz IO_BUFFER
	lda IO_PORT
	sta <data
	lda IO_BUFFER
	eor <data
	CHECK $00
	lda <data
	and #$30
	CHECK $30
	lda #$07
	sta IRQ_MASK
	rts

; The video chips and the memory do not use the buffer
test_kept:
	READ_CASE $3C, VDC_SR, $3C
	READ_CASE $3C, VCE_CR, $3C
	READ_CASE $3C, MEMORY, $3C
	READ_CASE $3C, reset, $3C
	stz VCE_AH
	lda IO_BUFFER
	CHECK $3C
	stz MEMORY
	lda IO_BUFFER
	CHECK $3C
	st0 #R_BXR
	st1 #$00
	lda IO_BUFFER
	CHECK $3C
	rts

; The sound generator and $1400 cannot be read. The CPU gets the buffer
SOUND_CASE	.macro
	lda #\1
	sta IO_BUFFER
	lda \2
	CHECK \1
	.endm

test_sound:
	SOUND_CASE $A5, $0800
	SOUND_CASE $5A, $0809
	SOUND_CASE $C3, $0BFF
	SOUND_CASE $3C, $1401
	SOUND_CASE $96, $17FC
	rts

; $1402 and $1403 have three bits. The other five come from the buffer
test_upper:
	lda #IRQ_1
	sta IRQ_MASK
	lda #$F8
	sta IO_BUFFER
	lda IRQ_MASK
	CHECK $FA
	stz IO_BUFFER
	lda IRQ_MASK
	CHECK $02
	lda #$A8
	sta IO_BUFFER
	lda IRQ_REQUEST
	and #$F8
	CHECK $A8
	stz IO_BUFFER
	lda IRQ_REQUEST
	and #$F8
	CHECK $00
	lda #$07
	sta IRQ_MASK
	rts

; The four addresses repeat until $17FF
test_irq_mirrors:
	lda #IRQ_2
	sta $1406
	stz IO_BUFFER
	lda IRQ_MASK
	CHECK IRQ_2
	lda #IRQ_1
	sta $17FE
	stz IO_BUFFER
	lda IRQ_MASK
	CHECK IRQ_1
	stz $17FC
	lda $17FE
	CHECK IRQ_1
	lda #$07
	sta IRQ_MASK
	stz TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	DELAY 1200
	stz TIMER_CTRL
	stz IO_BUFFER
	lda $17FF
	and #IRQ_TIMER
	CHECK IRQ_TIMER
	stz $17FF
	stz IO_BUFFER
	lda IRQ_REQUEST
	and #IRQ_TIMER
	CHECK $00
	rts

; A block transfer that reads $0800-$17FF copies zeros, but the buffer takes the real byte, like in a normal read
BLOCK_CASE	.macro
	lda #$FF
	sta MEMORY
	lda #\1
	sta IO_BUFFER
	tii \2, MEMORY, 1
	lda IO_BUFFER
	sta MEMORY + 1
	lda MEMORY
	CHECK $00
	lda MEMORY + 1
	CHECK \3
	.endm

test_block_io:
	lda #6
	sta TIMER_COUNT
	lda #1
	sta TIMER_CTRL
	stz TIMER_CTRL
	lda #IRQ_1 + IRQ_TIMER
	sta IRQ_MASK
	BLOCK_CASE $A5, IO_BUFFER, $A5
	BLOCK_CASE $A5, PSG_SELECT, $A5
	BLOCK_CASE $A0, IRQ_MASK, $A6
	BLOCK_CASE $80, TIMER_COUNT, $86
	lda #$FF
	sta MEMORY
	lda #$A5
	sta IO_BUFFER
	tai IO_BUFFER, MEMORY, 1
	lda MEMORY
	CHECK $00
	lda #$07
	sta IRQ_MASK
	rts

; From the video chips it copies the same as LDA
test_block_vce:
	VCE_ADDRESS $01F0
	lda #$5A
	sta VCE_DL
	stz VCE_DH
	VCE_ADDRESS $01F0
	tii VCE_DL, MEMORY, 2
	lda MEMORY
	CHECK $5A
	lda MEMORY + 1
	and #$01
	CHECK $00
	st0 #R_MAWR
	st1 #LOW(VRAM_TEST)
	st2 #HIGH(VRAM_TEST)
	st0 #R_VWR
	st1 #$34
	st2 #$12
	st0 #R_MARR
	st1 #LOW(VRAM_TEST)
	st2 #HIGH(VRAM_TEST)
	st0 #R_VWR
	tii VDC_DL, MEMORY, 2
	lda MEMORY
	CHECK $34
	lda MEMORY + 1
	CHECK $12
	rts

; In the SuperGrafx the CPU reads something that was left in the bus in the unused bits of a color. They count as 1 there
color_high:
	ldx <supergrafx
	beq .end
	and #$01
	ora #$FE
.end:
	rts

test_vce_unused:
	lda VCE_CR
	CHECK $FF
	lda VCE_CR + 1
	CHECK $FF
	lda VCE_AL
	CHECK $FF
	lda VCE_AH
	CHECK $FF
	lda $0406
	CHECK $FF
	lda $0407
	CHECK $FF
; The high byte of a color has one bit
	VCE_ADDRESS $01F0
	stz VCE_DL
	stz VCE_DH
	VCE_ADDRESS $01F0
	lda VCE_DH
	jsr color_high
	CHECK $FE
	rts

; The eight addresses repeat until $07FF
test_vce_mirrors:
	VCE_ADDRESS $01F0
	stz VCE_DL
	lda #1
	sta VCE_DH
	VCE_ADDRESS $0000
	lda #$F0
	sta $040A
	lda #$01
	sta $040B
	lda #$A5
	sta $040C
	stz $040D
	VCE_ADDRESS $01F0
	lda VCE_DL
	CHECK $A5
	lda $040D
	jsr color_high
	CHECK $FE
	VCE_ADDRESS $0000
	lda #$F0
	sta $07FA
	lda #$01
	sta $07FB
	lda $07FC
	CHECK $A5
; The read of the high byte in a mirror moves the address too
	lda #$5A
	sta VCE_DL
	stz VCE_DH
	lda #$33
	sta VCE_DL
	stz VCE_DH
	VCE_ADDRESS $01F0
	lda $07FD
	lda VCE_DL
	CHECK $33
	rts

; The four addresses of the VDC repeat until $0007 in both consoles, and in each block of 32 addresses until $03FF
MIRROR_CASE	.macro
	lda #R_MAWR
	sta \1
	lda #LOW(VRAM_TEST)
	sta \1 + 2
	lda #HIGH(VRAM_TEST)
	sta \1 + 3
	lda #R_VWR
	sta \1
	lda #\2
	sta \1 + 2
	lda #\2 + 1
	sta \1 + 3
	st0 #R_MARR
	st1 #LOW(VRAM_TEST)
	st2 #HIGH(VRAM_TEST)
	st0 #R_VWR
	lda \1 + 2
	CHECK \2
	lda \1 + 3
	CHECK \2 + 1
	.endm

test_vdc_mirrors:
	MIRROR_CASE $0000, $10
	MIRROR_CASE $0004, $20
	MIRROR_CASE $0020, $30
	MIRROR_CASE $03E4, $40
	rts

; A store with an index does not read the address before. Here it would clear the flag of the vertical blank
wait_blank:
	VDC R_CR, CR_BG + CR_BLANK
	lda VDC_SR
	DELAY 60000
	DELAY 60000
	rts

test_store:
	jsr wait_blank
	lda VDC_SR
	and #SR_BLANK
	CHECK SR_BLANK
	jsr wait_blank
	clx
	lda #R_BXR
	sta VDC_AR,x
	lda VDC_SR
	and #SR_BLANK
	CHECK SR_BLANK
	jsr wait_blank
	stz <data
	stz <data + 1
	cly
	lda #R_BXR
	sta [data],y
	lda VDC_SR
	and #SR_BLANK
	CHECK SR_BLANK
	lda VDC_SR
	and #SR_BLANK
	CHECK $00
	rts

; An index that passes to the next page does not touch the address without the carry. $0705 would be the high byte of a
; color, and a read or a write there moves the address of the palette
test_carry:
	jsr .colors
	ldx #$FF
	lda $0706,x
	sta <data + 2
	lda VCE_DL
	CHECK $11
	jsr .colors
	ldx #$FF
	cla
	sta $0706,x
	lda IO_BUFFER
	sta <data + 3
	lda VCE_DL
	CHECK $11
	jsr .colors
	lda #$06
	sta <data
	lda #$07
	sta <data + 1
	ldy #$FF
	lda [data],y
	sta <data + 4
	lda VCE_DL
	CHECK $11
	lda <data + 2
	CHECK $5A
	lda <data + 3
	CHECK 0
	lda <data + 4
	CHECK $5A
	rts
.colors:
	lda #$5A
	sta IO_BUFFER
	VCE_ADDRESS $01F0
	lda #$11
	sta VCE_DL
	stz VCE_DH
	lda #$22
	sta VCE_DL
	stz VCE_DH
	VCE_ADDRESS $01F0
	rts

; ST0, ST1 and ST2 write to the VDC also when the hardware page is not mapped
test_st:
	lda #$F8
	tam #0
	st0 #R_MAWR
	st1 #LOW(VRAM_TEST)
	st2 #HIGH(VRAM_TEST)
	st0 #R_VWR
	st1 #$77
	st2 #$66
	lda #$FF
	tam #0
	VDC R_MARR, VRAM_TEST
	st0 #R_VWR
	lda VDC_DL
	CHECK $77
	lda VDC_DH
	CHECK $66
	rts

; The PC Engine has 8 KB of RAM in the banks $F8 to $FB, and the SuperGrafx has 32 KB
test_ram:
	ldx #3
.write:
	txa
	clc
	adc #$F8
	tam #3
	stx MEMORY + $4000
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
	CHECK 0
	ldx #3
.expected:
	lda <supergrafx
	beq .same
	txa
.same:
	eor <data,x
	sta <data,x
	dex
	bne .expected
	lda <data + 1
	CHECK 0
	lda <data + 2
	CHECK 0
	lda <data + 3
	CHECK 0
	rts
