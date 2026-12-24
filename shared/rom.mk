# Common rules. The Makefile of each ROM sets NAME, and EXTENSION for the SuperGrafx

EXTENSION ?= pce
SHARED = ../shared
ROM = $(NAME).$(EXTENSION)

.PHONY: all clean

all: $(ROM)

$(ROM): $(wildcard *.asm) $(wildcard $(SHARED)/*.asm) $(wildcard $(SHARED)/*.inc) $(SHARED)/rom.mk $(EXTRA)
	PCE_INCLUDE=$(SHARED) pceas --raw -l 0 -o $(ROM) $(NAME).asm

clean:
	rm -f $(ROM) $(NAME).lst $(NAME).sym $(EXTRA)
