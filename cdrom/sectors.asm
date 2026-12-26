; The READ command and the contents of the sectors. A numbered sector has eight pages of 256 bytes: "PT", the page, 0, the sector (3), its
; inverse (3), 244 bytes that depend on them, and a CRC-16

SECTOR_LIMIT	= 17
UNITS_MIN	= 91
UNITS_MAX	= 95
UNITS_LATE	= 512

	.zp
r_sector:	ds 3
r_count:	ds 2
r_good:		ds 2
r_pointer:	ds 2
r_left:		ds 2
r_mode:		ds 1
r_only:		ds 1
r_place:	ds 2
r_pause:	ds 1
r_crc:		ds 2
r_index:	ds 1

	.bss
r_low:		ds SECTOR_LIMIT
r_high:		ds SECTOR_LIMIT
r_span:		ds SECTOR_LIMIT
r_check:	ds 10

sector		= $3000

	.code

; READ_NUMBERED sector, count: takes the sectors with the CPU, and checks the number of each one
READ_NUMBERED	.macro
	SECTOR \1
	lda #\2
	jsr read_numbered
	.endm

SECTOR	.macro
	lda #LOW(\1)
	sta <r_sector
	lda #HIGH(\1)
	sta <r_sector + 1
	lda #(\1) >> 16
	sta <r_sector + 2
	.endm

; A = sectors
read_build:
	sta d_block + 4
	lda #$08
	sta d_block
	lda <r_sector + 2
	sta d_block + 1
	lda <r_sector + 1
	sta d_block + 2
	lda <r_sector
	sta d_block + 3
	stz d_block + 5
	rts

; Sends a READ and waits for its first byte, with the data for the test. C set if it did not come
read_send:
	jsr read_build
	COMMAND_SEND d_block
	bcc data_wait
	jmp test_block
data_wait:
	jsr bus_wait
	bcs .blocked
	cmp #BUS_BSY + BUS_REQ + KIND_DATA
	bne .phase
	clc
	rts
.phase:
	lda #DRIVE_PHASE
	sta <d_result
.blocked:
	jmp test_block

; Does a complete READ. C set if it did not end well
read_numbered:
	stz <r_mode
	stz <r_pause
read_timed:
	jsr read_build
	stz <r_count
	stz <r_count + 1
	stz <r_good
	stz <r_good + 1
	lda #LOW(.sector)
	sta <d_hook
	lda #HIGH(.sector)
	sta <d_hook + 1
	NEED d_block
	php
	stz <d_hook
	stz <d_hook + 1
	plp
	rts
; The time of the first request, the bytes, and the time of the last one
.sector:
	jsr clock_read
	ldx <r_count + 1
	bne .take
	ldx <r_count
	cpx #SECTOR_LIMIT
	bcs .take
	lda <k_now
	sta r_low,x
	lda <k_now + 1
	sta r_high,x
.take:
	jsr sector_take
	bcs .end
	jsr clock_read
	ldx <r_count + 1
	bne .number
	ldx <r_count
	cpx #SECTOR_LIMIT
	bcs .number
	lda <k_now
	sec
	sbc r_low,x
	sta r_span,x
.number:
	jsr sector_number
	bcs .wrong
	inc <r_good
	bne .wrong
	inc <r_good + 1
.wrong:
	inc <r_count
	bne .next
	inc <r_count + 1
.next:
	inc <r_sector
	bne .same
	inc <r_sector + 1
	bne .same
	inc <r_sector + 2
.same:
	clc
.end:
	rts

; 2048 bytes to sector. r_mode: 0 the normal loop, 1 the slow one. If r_pause is not 0, a pause of r_pause units before the byte r_place,
; only in the first sector with r_only
sector_take:
	stz <r_pointer
	lda #HIGH(sector)
	sta <r_pointer + 1
	lda <r_mode
	bne .slow
	lda <r_pause
	beq .all
	lda <r_only
	beq .pause
	lda <r_count
	bne .all
.pause:
	lda <r_place
	ldx <r_place + 1
	jsr bytes_take
	bcs .end
	lda <r_pause
	jsr clock_wait
	lda #LOW(2048)
	sec
	sbc <r_place
	pha
	lda #HIGH(2048)
	sbc <r_place + 1
	tax
	pla
	bra bytes_take
.all:
	cla
	ldx #HIGH(2048)
	bra bytes_take
.slow:
	cla
	ldx #HIGH(2048)
	jmp bytes_slow
.end:
	rts

; X:A bytes to r_pointer, with the time of each byte in cycles
BYTES	.macro
	tay
	beq .full\@
	inx
.full\@:
	stx <r_left
	tax
	ldy <r_pointer
	stz <r_pointer
	cmp #0
	bne .byte\@
	lda <r_left
	beq .good\@
.byte\@:
	bit CD_BUS
	bvc .wait\@
.read\@:
	lda CD_AUTO
	sta [r_pointer],y
	ds \1, $EA
	iny
	beq .page\@
.same\@:
	dex
	bne .byte\@
	dec <r_left
	bne .byte\@
.good\@:
	sty <r_pointer
	clc
	rts
.page\@:
	inc <r_pointer + 1
	bra .same\@
.wait\@:
	phx
	phy
	jsr bus_wait
	ply
	plx
	bcs .end\@
	cmp #BUS_BSY + BUS_REQ + KIND_DATA
	beq .read\@
	sec
.end\@:
	rts
	.endm

bytes_take:
	BYTES 4
bytes_slow:
	BYTES 8

; C set if the first page or the last one are not of the sector r_sector
sector_number:
	ldx #7
.first:
	lda sector + 2,x
	jsr .compare
	bne .wrong
	lda sector + $702,x
	jsr .compare
	bne .wrong
	dex
	cpx #1
	bne .first
	lda sector + $702
	cmp #7
	bne .wrong
	clc
	rts
.wrong:
	sec
	rts
; The bytes 4 to 9 of a page are in X from 2 to 7
.compare:
	cpx #5
	bcc .plain
	eor #$FF
	cmp <r_sector - 5,x
	rts
.plain:
	cmp <r_sector - 2,x
	rts

; A = pages of the sector r_sector that are right, 8 if all are
sector_check:
	stz <r_index
	stz <r_left
	lda #HIGH(sector)
	sta <r_pointer + 1
	stz <r_pointer
.page:
	lda #$FF
	sta <r_crc
	sta <r_crc + 1
	cly
.byte:
	lda [r_pointer],y
	jsr crc_byte
	iny
	cpy #254
	bne .byte
	lda [r_pointer],y
	cmp <r_crc
	bne .next
	iny
	lda [r_pointer],y
	cmp <r_crc + 1
	bne .next
	ldy #2
	lda [r_pointer],y
	cmp <r_index
	bne .next
	ldx #0
	ldy #4
.number:
	lda [r_pointer],y
	cmp <r_sector,x
	bne .next
	iny
	inx
	cpx #3
	bne .number
	inc <r_left
.next:
	inc <r_pointer + 1
	inc <r_index
	lda <r_index
	cmp #8
	bne .page
	lda <r_left
	rts

; CRC-16 with the polynomial $1021. It keeps Y
crc_byte:
	eor <r_crc + 1
	sta <r_crc + 1
	ldx #8
.bit:
	asl <r_crc
	rol <r_crc + 1
	bcc .same
	lda <r_crc
	eor #$21
	sta <r_crc
	lda <r_crc + 1
	eor #$10
	sta <r_crc + 1
.same:
	dex
	bne .bit
	rts

; X:A = units between the first requests of the sector X and of the next one
interval:
	lda r_low + 1,x
	sec
	sbc r_low,x
	pha
	lda r_high + 1,x
	sbc r_high,x
	tax
	pla
	rts

; The next A sectors after the sector X: r_good = intervals of one sector, and r_count = late ones, that need some turn of the disc more
intervals:
	stx <r_index
	sta <r_left
	stz <r_good
	stz <r_count
.sector:
	ldx <r_index
	jsr interval
	cpx #HIGH(UNITS_LATE)
	bcs .late
	cpx #0
	bne .next
	cmp #UNITS_MIN
	bcc .next
	cmp #UNITS_MAX + 1
	bcs .next
	inc <r_good
	bra .next
.late:
	inc <r_count
.next:
	inc <r_index
	dec <r_left
	bne .sector
	rts
