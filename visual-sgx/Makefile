NAME = visual-sgx
EXTENSION = sgx
EXTRA = art.bin art.inc

include ../shared/rom.mk

art.bin: art.py
	python3 art.py

art.inc reference.png: art.bin
	@test -f $@ || python3 art.py

all: reference.png
