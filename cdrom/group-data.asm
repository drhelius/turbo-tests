; DATA

data_ready:
	rts

data_tests:
	TEST "CONTENTS", data_contents
	TEST "16 BITS", data_carry
	TEST "256 SECTORS", data_all
	TEST "SECTOR TIME", data_time
	TEST "SLOW READ", data_slow
	TEST "LATE BYTE", data_late

; Five sectors of the two data tracks, with all their bytes
data_contents:
	stz <p_index
.sector:
	ldy <p_index
	lda .places,y
	sta <r_sector
	lda .places + 1,y
	sta <r_sector + 1
	lda .places + 2,y
	sta <r_sector + 2
	lda #1
	jsr read_numbered
	OR_END
	ldy <p_index
	lda .places,y
	sta <r_sector
	lda .places + 1,y
	sta <r_sector + 1
	lda .places + 2,y
	sta <r_sector + 2
	cla
	ldx <r_count + 1
	bne .value
	ldx <r_count
	cpx #1
	bne .value
	jsr sector_check
.value:
	CHECK 8
	lda <p_index
	clc
	adc #3
	sta <p_index
	cmp #15
	bne .sector
.end:
	rts
.places:
	db LOW(4102), HIGH(4102), 0
	db LOW(5125), HIGH(5125), 0
	db LOW(13505), HIGH(13505), 0
	db LOW(64512), HIGH(64512), 0
	db LOW(68607), HIGH(68607), 1

; From the sector 65535 to the 65536
data_carry:
	READ_NUMBERED 65535, 2
	OR_END
	CHECK_COUNT r_count, 2
	CHECK_COUNT r_good, 2
.end:
	rts

; The length 0 is 256 sectors, here from the sector $FF80 to the $1007F
data_all:
	READ_NUMBERED $FF80, 0
	OR_END
	tii r_count, value, 2
	CHECK_CYCLES 256
	tii r_good, value, 2
	CHECK_CYCLES 256
.end:
	rts

; 16 times between the first bytes of two sectors, that have to be 13.33 ms. A drive can need another try, so three can be different
data_time:
	READ_NUMBERED DISC_FIRST, 17
	OR_END
	CHECK_COUNT r_good, 17
	clx
	lda #16
	jsr intervals
	lda <r_good
	sta <value
	stz <value + 1
	CHECK_RANGE 13, 16
.end:
	rts

; A loop that needs 10.6 ms for each sector, and one that needs 12.9 ms. With the second one all the sectors are late. Then a pause in only
; one sector: the next one is late, and the others are not
data_slow:
	stz <r_pause
	stz <r_mode
	SECTOR DISC_FIRST
	lda #9
	jsr read_timed
	OR_END
	CHECK_COUNT r_good, 9
	lda r_span + 1
	sta <value
	stz <value + 1
	CHECK_RANGE 71, 79
	clx
	lda #8
	jsr intervals
	lda <r_count
	sta <value
	stz <value + 1
	CHECK_RANGE 0, 1
	lda <r_good
	sta <value
	stz <value + 1
	CHECK_RANGE 6, 8
	inc <r_mode
	SECTOR DISC_FIRST
	lda #9
	jsr read_timed
	OR_END
	stz <r_mode
	CHECK_COUNT r_good, 9
	lda r_span + 1
	sta <value
	stz <value + 1
	CHECK_RANGE 87, 93
	clx
	lda #8
	jsr intervals
	lda <r_count
	sta <value
	stz <value + 1
	CHECK_RANGE 7, 8
	SECTOR DISC_FIRST
	lda #1
	sta <r_only
	stz <r_place + 1
	sta <r_place
	lda #PAUSE_UNITS
	sta <r_pause
	lda #9
	jsr read_timed
	OR_END
	stz <r_pause
	CHECK_COUNT r_good, 9
	clx
	lda #1
	jsr intervals
	lda <r_count
	CHECK 1
	ldx #1
	lda #7
	jsr intervals
	lda <r_count
	sta <value
	stz <value + 1
	CHECK_RANGE 0, 1
	lda <r_good
	sta <value
	stz <value + 1
	CHECK_RANGE 5, 7
.end:
	rts

PAUSE_UNITS	= 15

; The same pause of 2 ms before the byte 1, 1540, 2046 or 2047 of each sector. The next sector is late only with the first two
data_late:
	stz <p_index
.place:
	ldy <p_index
	lda .places,y
	sta <r_place
	lda .places + 1,y
	sta <r_place + 1
	stz <r_only
	stz <r_mode
	lda #PAUSE_UNITS
	sta <r_pause
	SECTOR DISC_FIRST
	lda #7
	jsr read_timed
	stz <r_pause
	OR_END
	CHECK_COUNT r_good, 7
	clx
	lda #6
	jsr intervals
	lda <r_count
	sta <value
	stz <value + 1
	lda <p_index
	cmp #4
	bcs .last
	CHECK_RANGE 5, 6
	jsr .normal
	CHECK_RANGE 0, 1
	bra .next
.last:
	CHECK_RANGE 0, 1
	jsr .normal
	CHECK_RANGE 4, 6
.next:
	inc <p_index
	inc <p_index
	lda <p_index
	cmp #8
	beq .end
	jmp .place
.end:
	rts
.normal:
	lda <r_good
	sta <value
	stz <value + 1
	rts
.places:
	dw 1, 1540, 2046, 2047
