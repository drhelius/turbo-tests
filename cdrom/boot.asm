; The System Card calls boot with this bank at $C000. It loads the other banks with its own routine, and then nothing of the System Card is
; used again. A red screen means that they could not be read

BIOS_READ	= $E009
BIOS_LENGTH	= $20F8
BIOS_ADDRESS	= $20FA
BIOS_RECORD	= $20FC
BOOT_BANK	= 5
BOOT_SECTORS	= 12
BOOT_RECORD	= 2 + BOOT_BANK * 4

boot:
	lda #5
	sta boot_tries
.again:
	ldx #BANK_FIRST + BOOT_BANK
	txa
	tam #3
	inc a
	tam #4
	inc a
	tam #5
	lda #BOOT_SECTORS
	sta BIOS_LENGTH
	stz BIOS_LENGTH + 1
	stz BIOS_ADDRESS
	lda #$60
	sta BIOS_ADDRESS + 1
	stz BIOS_RECORD
	stz BIOS_RECORD + 1
	lda #BOOT_RECORD
	sta BIOS_RECORD + 2
	lda #1
	sta BIOS_RECORD + 3
	jsr BIOS_READ
	cmp #0
	beq .loaded
	dec boot_tries
	bne .again
	stz $0402
	stz $0403
	lda #$38
	sta $0404
	stz $0405
.stop:
	bra .stop
.loaded:
	sei
	lda #BANK_FIRST
	tam #7
	jmp main
boot_tries:
	db 0
