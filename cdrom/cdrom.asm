; Tests of the CD-ROM unit. The System Card loads the first five banks of the program, and boot.asm the other three. All of it is in the
; 64 KB of the first CD-ROM units, in the banks $80 to $87
;
; MPR0 hardware, MPR1 RAM, MPR2 the tests of a group, MPR6 the library, MPR7 the code that runs the groups. MPR3 to MPR5 are free

DISC		= 1
RAM_WORK	= $2600
BANK_FIRST	= $80
BANK_LIBRARY	= 4
BANK_ID		= $C0

	.include "hw.inc"
	.include "macros.inc"
	.include "cd.inc"

	.zp
	.org $2000
	.bss
	.org RAM_WORK

	.code
	.bank 1
	.org $5FFF
	db BANK_ID + 1
	.bank 2
	.org $5FFF
	db BANK_ID + 2
	.bank 3
	.org $5FFF
	db BANK_ID + 3
	.bank BANK_LIBRARY
	.org $DFFF
	db BANK_ID + BANK_LIBRARY
	.bank 5
	.org $5FFF
	db BANK_ID + 5
	.bank 6
	.org $5FFF
	db BANK_ID + 6
	.bank 7
	.org $5FFF
	db BANK_ID + 7

	.bank 0
	.org $FFF6
	dw irq_none, irq_none, irq_none, irq_none, main
	.org $E000
	.include "main.asm"
	.include "video.asm"
	.include "results.asm"
	.include "font.asm"
irq_none:
	rti

	.bank BANK_LIBRARY
	.org $C000
	.include "boot.asm"
	.include "drive.asm"
	.include "adpcm.asm"
	.include "watch.asm"
	.include "sectors.asm"
	.include "sound.asm"

; The list of each group and its routine, and the code
	.bank 1
	.org $4000
	dw registers_tests, registers_ready
	dw commands_tests, commands_ready
	.include "group-registers.asm"
	.include "group-commands.asm"
	.bank 2
	.org $4000
	dw memory_tests, memory_ready
	.include "group-memory.asm"
	.bank 3
	.org $4000
	dw playback_tests, playback_ready
	.include "group-playback.asm"
	.bank 5
	.org $4000
	dw transfer_tests, transfer_ready
	dw data_tests, data_ready
	.include "group-transfer.asm"
	.include "group-data.asm"
	.bank 6
	.org $4000
	dw audio_tests, audio_ready
	dw sound_tests, sound_ready
	.include "group-audio.asm"
	.include "group-sound.asm"
	.bank 7
	.org $4000
	dw card_tests, card_ready
	.include "group-card.asm"
