; The ports of the HuC6270: access to the VRAM, the read buffer and the status

ROM_ID		= $28
	.include "suite.asm"

rom_title:
	db "VDC", 0

rom_tests:
	TEST "WRITE AND READ", test_vram
	TEST "INCREMENT", test_increment
	TEST "LOW BYTE LATCH", test_latch
	TEST "READ AHEAD", test_ahead
	TEST "READ LOW BYTE", test_low
	TEST "OTHER REGISTER", test_other
	TEST "TWO ADDRESSES", test_addresses
	TEST "ONE BYTE", test_byte
	TEST "REGISTER INDEX", test_index
	TEST "STATUS CLEAR", test_status
	TEST "BLANK ENABLE", test_blank
	TEST "BUSY FLAG", test_busy
	TEST "MARR LOW", test_marr
	TEST "TWO FLAGS", test_flags
	TEST "PENDING ADDRESS", test_pending
	TESTS_END

V		= VRAM_FREE

READ_AT	.macro
	VDC R_MARR, \1
	st0 #R_VWR
	.endm

; The next word of the read port
NEXT	.macro
	lda VDC_DL
	sta <value
	lda VDC_DH
	sta <value + 1
	CHECK_WORD \1
	.endm

; Fills 512 words from V with their number and $5000
fill:
	VDC R_CR, CR_BG
	VDC R_MAWR, V
	st0 #R_VWR
	clx
	ldy #$50
.word:
	stx VDC_DL
	sty VDC_DH
	inx
	bne .word
	iny
	cpy #$52
	bne .word
	rts

test_vram:
	VDC R_MAWR, V
	st0 #R_VWR
	st1 #$34
	st2 #$12
	st1 #$CD
	st2 #$AB
	READ_AT V
	NEXT $1234
	NEXT $ABCD
	READ_AT V + 1
	NEXT $ABCD
	VDC R_MAWR, $7EFF
	st0 #R_VWR
	st1 #$55
	st2 #$AA
	READ_AT $7EFF
	NEXT $AA55
	rts

; CR selects how much the two addresses go up: 1, 32, 64 or 128
INCREMENT	.macro
	jsr fill
	st0 #R_CR
	st2 #\1
	READ_AT V
	NEXT $5000
	NEXT $5000 + \2
	NEXT $5000 + \2 * 2
	VDC R_MAWR, V
	st0 #R_VWR
	st1 #$01
	st2 #$60
	st1 #$02
	st2 #$60
	READ_AT V + \2
	NEXT $6002
	.endm

test_increment:
	INCREMENT $00, 1
	INCREMENT $08, 32
	INCREMENT $10, 64
	INCREMENT $18, 128
	VDC R_CR, CR_BG
	rts

; The low byte only waits in the VDC. The high byte writes the word with the last low byte
test_latch:
	jsr fill
	VDC R_MAWR, V
	st0 #R_VWR
	st1 #$11
	st1 #$22
	st2 #$77
	st2 #$66
	st1 #$33
	READ_AT V
	NEXT $7722
	NEXT $6622
	NEXT $5002
	rts

; The write of the high byte of MARR reads the word. A write to the VRAM after it does not change what the CPU will read
test_ahead:
	jsr fill
	READ_AT V + 4
	VDC R_MAWR, V + 4
	st0 #R_VWR
	st1 #$EE
	st2 #$EE
	st1 #$DD
	st2 #$DD
	NEXT $5004
	NEXT $DDDD
	NEXT $5006
	READ_AT V + 4
	NEXT $EEEE
	rts

; Only the read of the high byte goes to the next word
test_low:
	jsr fill
	READ_AT V + 7
	lda VDC_DL
	lda VDC_DL
	lda VDC_DL
	CHECK $07
	lda VDC_DH
	CHECK $50
	lda VDC_DH
	lda VDC_DH
	NEXT $500A
	rts

; The ports give the read buffer with any register selected. It goes to the next word only with the register 2
test_other:
	jsr fill
	READ_AT V + 9
	st0 #R_BXR
	NEXT $5009
	NEXT $5009
	st0 #R_CR
	NEXT $5009
	st0 #R_VWR
	NEXT $5009
	NEXT $500A
	rts

; The address of the writes and the one of the reads are independent
test_addresses:
	jsr fill
	READ_AT V + 16
	VDC R_MAWR, V + 32
	st0 #R_VWR
	NEXT $5010
	st1 #$01
	st2 #$44
	NEXT $5011
	st1 #$02
	st2 #$44
	NEXT $5012
	READ_AT V + 32
	NEXT $4401
	NEXT $4402
	NEXT $5022
	rts

; Each byte of a register keeps its value if the program writes only the other one
test_byte:
	jsr fill
	VDC R_MAWR, V + $0110
	st0 #R_MAWR
	st1 #$20
	st0 #R_VWR
	st1 #$99
	st2 #$88
	READ_AT V + $0120
	NEXT $8899
	VDC R_MAWR, V + $0110
	st0 #R_MAWR
	st2 #HIGH(V)
	st0 #R_VWR
	st1 #$98
	st2 #$87
	READ_AT V + $0010
	NEXT $8798
	rts

; Only the bits 0 to 4 select the register
test_index:
	jsr fill
	VDC R_MARR, V + 3
	st0 #R_BXR
	lda #$E0 + R_VWR
	sta VDC_AR
	NEXT $5003
	NEXT $5004
	rts

; Reading the status clears its flags
blank_wait:
	DELAY 60000
	DELAY 60000
	rts

test_status:
	VDC R_CR, CR_BG + CR_BLANK
	lda VDC_SR
	jsr blank_wait
	lda VDC_SR
	CHECK SR_BLANK
	lda VDC_SR
	CHECK $00
; Reads of the other ports do not clear them
	jsr blank_wait
	lda VDC_SR + 1
	lda VDC_DL
	lda VDC_DH
	lda VDC_SR
	CHECK SR_BLANK
	rts

; An event with its interrupt disabled does not set the flag, and the program cannot recover it later
test_blank:
	VDC R_CR, CR_BG
	lda VDC_SR
	jsr blank_wait
	lda VDC_SR
	CHECK $00
	RUN .enable, 240, 200
	lda <data
	CHECK $00
	RUN .enable, 220, 200
	lda <data
	CHECK SR_BLANK
	rts
.enable:
	lda VDC_SR
	st0 #R_CR
	st1 #CR_BG + CR_BLANK
	DELAY 455 * 8
	lda VDC_SR
	and #SR_BLANK
	sta <data
	rts

; The bit 6 tells that an access of the CPU has not finished. With the VRAM mode 3, an access waits until the end of the row.
; Reading the status does not clear it
test_busy:
	VDC R_MWR, $0013
	VDC R_MAWR, V
	jsr frame_wait
	RUN .write, 100, 170
	lda <data
	CHECK $00
	lda <data + 1
	CHECK SR_BUSY
	lda <data + 2
	CHECK SR_BUSY
	lda <data + 3
	CHECK $00
	rts
.write:
	DELAY 100
	lda VDC_SR
	and #SR_BUSY
	sta <data
	st0 #R_VWR
	st1 #$00
	st2 #$00
	lda VDC_SR
	and #SR_BUSY
	sta <data + 1
	DELAY 100
	lda VDC_SR
	and #SR_BUSY
	sta <data + 2
	DELAY 455
	lda VDC_SR
	and #SR_BUSY
	sta <data + 3
	rts

; The write of the low byte of MARR changes the address, but it does not read a word. The next word of the read port still is
; the one that the VDC had, and then comes the new address
test_marr:
	jsr fill
	READ_AT V + $10
	st0 #R_MARR
	st1 #$30
	st0 #R_VWR
	NEXT $5010
	NEXT $5030
	NEXT $5031
	READ_AT V + $40
	NEXT $5040
	rts

; Two events before one read. The status has both flags, and the read clears them together
test_flags:
	RUN .both, 223, 200
	lda <data
	CHECK IRQ_1
	lda <data + 1
	CHECK SR_RASTER + SR_BLANK
	lda <data + 2
	CHECK $00
	lda <data + 3
	CHECK $00
	RUN .one, 223, 200
	lda <data + 1
	CHECK SR_RASTER
	rts
.both:
	lda #CR_BG + CR_RASTER + CR_BLANK
	bra .code
.one:
	lda #CR_BG + CR_RASTER
.code:
	st0 #R_RCR
	st1 #LOW(224 + 64)
	st2 #HIGH(224 + 64)
	st0 #R_CR
	sta VDC_DL
	DELAY 500
	lda IRQ_REQUEST
	and #IRQ_1
	sta <data
	lda VDC_SR
	sta <data + 1
	lda VDC_SR
	sta <data + 2
	lda IRQ_REQUEST
	and #IRQ_1
	sta <data + 3
	rts

; In the VRAM mode 3, a write in a row waits for the end of the row. A new MAWR does not change the address of that word
test_pending:
	jsr fill
	VDC R_MWR, $0013
	jsr frame_wait
	RUN .code, 100, 200
	lda <data
	CHECK SR_BUSY
	READ_AT V
	NEXT $1234
	NEXT $5001
	READ_AT V + 8
	NEXT $5678
	NEXT $5009
	rts
.code:
	VDC R_MAWR, V
	VDC R_VWR, $1234
	lda VDC_SR
	and #SR_BUSY
	sta <data
	VDC R_MAWR, V + 8
	VDC R_VWR, $5678
	rts
