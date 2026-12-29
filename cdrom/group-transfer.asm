; ADPCM TRANSFER

TRANSFER_PLACE	= $4000

transfer_ready:
	jmp unit_ready

transfer_tests:
	TEST "ONE SECTOR", transfer_one
	TEST "ALL SECTORS", transfer_all
	TEST "TWO SLOTS", transfer_slots
	TEST "AND PLAYBACK", transfer_playback

; The next write goes to TRANSFER_PLACE
transfer_place:
	stz <a_low
	lda #HIGH(TRANSFER_PLACE)
	sta <a_high
	jmp ad_write

; Waits until $180B turns off, 30 ms at most. A = its bits, and C set if it is still on. Nothing can write in $180A then
transfer_wait:
	jsr clock_mark
.wait:
	jsr transfer_bits
	bcc transfer_good
	jsr clock_elapsed
	cmp #0
	bne transfer_bits
	lda <k_delay
	cmp #210
	bcc .wait
transfer_bits:
	lda AD_DMA
	and #$03
	clc
	beq transfer_good
	sec
transfer_good:
	rts

; After any transfer, also after one that failed
transfer_stop:
	stz AD_CONTROL
	stz AD_DMA
	jmp ad_rest

; Copies 2048 bytes of the ADPCM memory to sector. The place of the reads is the next one
transfer_copy:
	lda #HIGH(sector)
	sta <r_pointer + 1
	stz <r_pointer
	ldx #8
	cly
.byte:
	jsr ad_get
	sta [r_pointer],y
	iny
	bne .byte
	inc <r_pointer + 1
	dex
	bne .byte
	rts

; Three sectors. With $01, the transfer takes the first one and turns off. Another $01 before the next sector turns off too, and the CPU has
; that sector. With the third one on the bus, $01 takes it. A write of the CPU goes between the two
transfer_one:
	jsr transfer_place
	SECTOR DISC_FIRST
	lda #3
	jsr read_send
	OR_END
	lda #$01
	sta AD_DMA
	jsr transfer_wait
	CHECK $00
	jsr transfer_bits
	OR_JUMP .end
	lda #$5A
	jsr ad_put
	jsr memory_need
	OR_JUMP .end
	jsr bus_look
	CHECK BUS_BSY + KIND_DATA
	lda #$01
	sta AD_DMA
	lda #3
	jsr clock_wait
	lda AD_DMA
	and #$03
	CHECK $00
	jsr transfer_bits
	OR_JUMP .end
	jsr data_wait
	OR_JUMP .end
	lda #7
	jsr clock_wait
	jsr bus_look
	CHECK BUS_BSY + BUS_REQ + KIND_DATA
	jsr .count
	jsr sector_take
	OR_JUMP .short
	inc <r_sector
	jsr sector_check
	CHECK 8
	jsr data_wait
	OR_JUMP .end
	lda #$01
	sta AD_DMA
	jsr transfer_wait
	CHECK $00
	jsr transfer_bits
	OR_JUMP .end
	jsr drive_rest
	lda <d_status
	CHECK $00
	CHECK_COUNT d_count, 0
	stz <a_low
	lda #HIGH(TRANSFER_PLACE)
	sta <a_high
	jsr ad_read
	jsr transfer_copy
	SECTOR DISC_FIRST
	jsr sector_check
	CHECK 8
	jsr ad_get
	CHECK $5A
	jsr transfer_copy
	SECTOR DISC_FIRST + 2
	jsr sector_check
	CHECK 8
.end:
	jmp transfer_stop
.short:
	jsr test_block
	jmp transfer_stop
.count:
	stz <r_mode
	stz <r_pause
	stz <r_count
	stz <r_count + 1
	rts

; Three sectors with $02. It is on between the first two, and when the drive gives the status
transfer_all:
	jsr transfer_place
	SECTOR DISC_FIRST + 8
	lda #3
	jsr read_send
	OR_END
	lda #$02
	sta AD_DMA
	lda #70
	jsr clock_wait
	jsr bus_look
	CHECK BUS_BSY + KIND_DATA
	lda AD_DMA
	and #$03
	CHECK $02
	jsr clock_mark
.wait:
	jsr bus_look
	cmp #BUS_BSY + BUS_REQ + KIND_STATUS
	beq .status
	jsr clock_elapsed
	cmp #20
	bcc .wait
.status:
	lda <d_bus
	sta <p_index
	CHECK BUS_BSY + BUS_REQ + KIND_STATUS
	lda AD_DMA
	and #$03
	CHECK $02
	jsr transfer_stop
	lda <p_index
	cmp #BUS_BSY + BUS_REQ + KIND_STATUS
	beq .complete
	rts
.complete:
	jsr drive_rest
	lda <d_status
	CHECK $00
	lda #$5A
	jsr ad_put
	stz <a_low
	lda #HIGH(TRANSFER_PLACE)
	sta <a_high
	jsr ad_read
	SECTOR DISC_FIRST + 8
	lda #3
	sta <p_index
.sector:
	jsr transfer_copy
	jsr sector_check
	CHECK 8
	inc <r_sector
	dec <p_index
	bne .sector
	jsr ad_get
	CHECK $5A
.end:
	rts

; Each byte needs two slots of the memory, and a period at the rate 0 has 288. The first byte turns the half flag on. It goes off with the
; byte that finds 32768: 512 and then 1536 bytes later, 3.56 and 10.67 periods
transfer_slots:
	jsr unit_need
	OR_END
	stz <p_index
.length:
	jsr memory_need
	OR_JUMP .end
	jsr transfer_place
	SECTOR DISC_FIRST + 16
	lda #1
	jsr read_send
	OR_END
	ldx <p_index
	stz <a_low
	lda .lengths,x
	sta <a_high
	jsr ad_length
	jsr watch_start
	lda #$01
	sta AD_DMA
	WATCH_ON W_HALF
	MARK 0
	WATCH_OFF W_HALF
	MARK 1
	jsr transfer_wait
	OR_JUMP .late
	jsr drive_rest
	CHECK_ROW 0, 1, .expected, 8
	jsr ad_reset
	inc <p_index
	lda <p_index
	cmp #2
	bne .length
.end:
	jmp transfer_stop
.late:
	jsr drive_error
	jmp transfer_stop
.lengths:
	db HIGH($8000 - 512), HIGH($8000 - 1536)
.expected:
	dw 356, 1067

; The same while the ADPCM plays at the rate 14, with one half of a byte every 36 slots. The length goes up by 2 and down by 1/18 for each
; byte, so 1000 bytes more need 1028.6
transfer_playback:
	jsr unit_need
	OR_END
	lda #14
	sta <p_rate
	SECTOR DISC_FIRST + 24
	lda #1
	jsr read_send
	OR_END
	jsr play_ready
	jsr memory_need
	OR_JUMP .end
	jsr transfer_place
	lda #LOW($8000 - 1000)
	sta <a_low
	lda #HIGH($8000 - 1000)
	sta <a_high
	jsr ad_length
	lda #AD_STOP
	jsr play_control
	WATCH_ON W_HALF
	MARK 0
	lda #$01
	sta AD_DMA
	WATCH_OFF W_HALF
	MARK 1
	jsr transfer_wait
	CHECK $00
	CHECK_PERIODS 0, 1, 714, 9
	lda AD_STATUS
	and #AD_PLAYING
	CHECK AD_PLAYING
	jsr transfer_bits
	OR_JUMP .end
	jsr transfer_stop
	lda #$5A
	jsr ad_put
	jsr drive_rest
	lda <d_status
	CHECK $00
	stz <a_low
	lda #HIGH(TRANSFER_PLACE)
	sta <a_high
	jsr ad_read
	jsr transfer_copy
	SECTOR DISC_FIRST + 24
	jsr sector_check
	CHECK 8
	jsr ad_get
	CHECK $5A
.end:
	jmp transfer_stop
