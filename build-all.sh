#!/bin/sh
# Builds all the ROMs and the disc, and copies them to the folder of the first argument, if there is one

cd "$(dirname "$0")" || exit 1

if [ -n "$1" ]
then
	mkdir -p "$1" || exit 1
fi

for makefile in */Makefile
do
	folder=$(dirname "$makefile")
	make -C "$folder" || exit 1
	if [ -n "$1" ]
	then
		for rom in "$folder"/*.pce "$folder"/*.sgx "$folder"/cdrom.cue "$folder"/cdrom.bin
		do
			[ -f "$rom" ] || continue
			cp "$rom" "$1/" || exit 1
		done
	fi
done
exit 0
