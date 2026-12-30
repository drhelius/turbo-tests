; Common part of every ROM. The file of the ROM defines rom_title and the list of the tests, and includes this one
;
; MPR0 hardware, MPR1 RAM, MPR2 to MPR5 the tests (banks 2 to 5), MPR6 a stream of NOPs (bank 1), MPR7 this code (bank 0)
;
; The ROM checks the stream of NOPs and the last byte of banks 1 to 5 and 31, because a flash card can load only part of it

	.include "hw.inc"
	.include "macros.inc"

	.zp
	.org $2000
	.bss
	.org RAM_WORK

	.code
	.bank BANK_NOPS
	.org NOPS
	ds NOPS_END - NOPS, $EA
nops_end:
	jmp [timeout_hook]
	.org $DFFF
	db ROM_ID + BANK_NOPS

	.bank 2
	.org $5FFF
	db ROM_ID + 2
	.bank 3
	.org $7FFF
	db ROM_ID + 3
	.bank 4
	.org $9FFF
	db ROM_ID + 4
	.bank 5
	.org $BFFF
	db ROM_ID + 5
	.bank 31
	.org $C000
	ds $1FFF, $FF
	db ROM_ID

	.bank BANK_CODE
	.org $FFF6
	dw brk_entry
	dw irq1_entry
	dw timer_entry
	dw nmi_entry
	dw reset

	.org $E000
	.include "startup.asm"
	.include "video.asm"
	.include "results.asm"
	.include "run.asm"
	.include "length.asm"
	.include "waits.asm"
	.ifdef SHOW_ALIGNMENT
	.include "timing.asm"
	.endif
	.include "font.asm"

	.bank BANK_TESTS
	.org $4000
