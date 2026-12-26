# The disc: cdrom.cue and cdrom.bin
#
# The System Card loads the file first.prg, the banks 0 to 4, at $4000. It calls the start of the bank 4 at $C000, and boot.asm loads the
# rest

SHARED = ../shared

.PHONY: all

all: cdrom.cue cdrom.bin

# One run makes the two files
%.cue %.bin: %.iso disc.py
	python3 disc.py $< $*

cdrom.iso: first.prg second.prg
	isolink $@ --ipl="TURBO TESTS",0x4000,0xC000,0,1,2,3,4 first.prg second.prg

first.prg: cdrom.prg
	head -c 40960 cdrom.prg > $@

second.prg: cdrom.prg
	tail -c +40961 cdrom.prg > $@

cdrom.prg: $(wildcard *.asm) cd.inc $(wildcard $(SHARED)/*.asm) $(wildcard $(SHARED)/*.inc)
	PCE_INCLUDE=$(SHARED) pceas --raw -l 0 -S -o $@ cdrom.asm
