; Display of 256x224 and text. The table of the background is at $0000, with 64x32 characters

	.zp
text_pointer:	ds 2
text_palette:	ds 1
text_address:	ds 2
text_digits:	ds 1

	.code

; The state of the video before each test
video_reset:
	VDC R_CR, $0000
	lda VDC_SR
	stz VCE_CR
	stz VCE_CR + 1
	VDC R_MWR, $0010
	VDC R_HSR, $0202
	VDC R_HDR, $031F
	VDC R_VSR, $1702
	VDC R_VDR, $00DF
	VDC R_VCR, $000C
	VDC R_BXR, $0000
	VDC R_BYR, $0000
	VDC R_RCR, $0000
	VDC R_DCR, $0000
	jsr video_palette
	jsr sprites_clear
	VDC R_CR, CR_BG
	jmp frame_wait

video_init:
	VDC R_CR, $0000
	VDC R_MWR, $0010
	VDC R_MAWR, VRAM_FONT
	st0 #R_VWR
	lda #LOW(font_data)
	sta <text_pointer
	lda #HIGH(font_data)
	sta <text_pointer + 1
	ldx #63
.glyph:
	cly
.row:
	lda [text_pointer],y
	sta VDC_DL
	st2 #$00
	iny
	cpy #8
	bne .row
.empty:
	st1 #$00
	st2 #$00
	dey
	bne .empty
	lda <text_pointer
	clc
	adc #8
	sta <text_pointer
	bcc .next
	inc <text_pointer + 1
.next:
	dex
	bne .glyph
	VDC R_MAWR, $0000
	st0 #R_VWR
	ldy #8
.word:
	st1 #LOW(TILE_FONT)
	st2 #HIGH(TILE_FONT)
	dex
	bne .word
	dey
	bne .word
	jmp video_reset

; All the colors are the one of the background, and then the ones of the text
video_palette:
	stz VCE_AL
	stz VCE_AH
	clx
	ldy #2
.clear:
	lda #LOW(COLOR_BACK)
	sta VCE_DL
	lda #HIGH(COLOR_BACK)
	sta VCE_DH
	dex
	bne .clear
	dey
	bne .clear
.text:
	txa
	asl a
	asl a
	asl a
	asl a
	inc a
	sta VCE_AL
	stz VCE_AH
	txa
	asl a
	tay
	lda .colors,y
	sta VCE_DL
	lda .colors + 1,y
	sta VCE_DH
	inx
	cpx #4
	bne .text
	rts
.colors:
	dw $01FF, $01C1, $0079, $01AF

; Colors are $GRB in octal. The palettes of the text
COLOR_BACK	= $0002
WHITE		= 0
GREEN		= 1
RED		= 2
CYAN		= 3

; An empty table of sprites, ready after the next vertical blank
sprites_clear:
	VDC R_MAWR, VRAM_SATB
	st0 #R_VWR
	clx
.word:
	st1 #$00
	st2 #$00
	dex
	bne .word
	VDC R_DVSSR, VRAM_SATB
	rts

; Waits for two vertical blanks, or for some time if there are none
frame_wait:
	sei
	st0 #R_CR
	st1 #CR_BG + CR_BLANK
	st2 #$00
	jsr .blank
	jsr .blank
	st0 #R_CR
	st1 #CR_BG
	st2 #$00
	lda VDC_SR
	rts
.blank:
	lda VDC_SR
	clx
	ldy #40
.wait:
	lda VDC_SR
	and #SR_BLANK
	bne .end
	dex
	bne .wait
	dey
	bne .wait
.end:
	rts

; X = column, Y = row
text_at:
	tya
	stz <text_address
	lsr a
	ror <text_address
	lsr a
	ror <text_address
	sta <text_address + 1
	txa
	ora <text_address
	st0 #R_MAWR
	sta VDC_DL
	lda <text_address + 1
	sta VDC_DH
	st0 #R_VWR
	rts

; A = character. It keeps X and Y
text_char:
	sec
	sbc #$20
	sta VDC_DL
	lda <text_palette
	asl a
	asl a
	asl a
	asl a
	ora #HIGH(TILE_FONT)
	sta VDC_DH
	rts

; The text at text_pointer until a zero. It returns its length in Y
text_string:
	cly
.next:
	lda [text_pointer],y
	beq .end
	jsr text_char
	iny
	bne .next
.end:
	rts

text_hex:
	pha
	lsr a
	lsr a
	lsr a
	lsr a
	jsr .digit
	pla
	and #$0F
.digit:
	cmp #10
	bcc .number
	adc #6
.number:
	adc #$30
	jmp text_char

text_space:
	lda #' '
	jmp text_char

; The number of value, with five digits and spaces instead of the zeros at the left
text_cycles:
	stz <text_digits
	clx
.power:
	ldy #'0' - 1
	sec
.next:
	iny
	lda <value
	sbc .powers,x
	pha
	lda <value + 1
	sbc .powers + 1,x
	bcc .digit
	sta <value + 1
	pla
	sta <value
	bra .next
.digit:
	pla
	tya
	ora <text_digits
	cmp #'0'
	bne .show
	cpx #8
	beq .show
	jsr text_space
	bra .end
.show:
	smb7 <text_digits
	tya
	jsr text_char
.end:
	inx
	inx
	cpx #10
	bne .power
	rts
.powers:
	dw 10000, 1000, 100, 10, 1

; A = number from 0 to 99
text_decimal:
	ldy #$30 - 1
	sec
.tens:
	iny
	sbc #10
	bcs .tens
	adc #10 + $30
	pha
	tya
	jsr text_char
	pla
	jmp text_char

