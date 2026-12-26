#!/bin/sh
# Builds all the ROMs and the disc, and copies them to the folder of the first argument, if there is one, in a folder for each category

cd "$(dirname "$0")" || exit 1

category()
{
	case "$1" in
		cpu|timer|bus|interrupts) echo cpu ;;
		vdc|vce|raster|geometry|vram|dma|satb|sprites) echo video ;;
		visual|visual-maps) echo visual ;;
		vpc|dual|visual-sgx) echo supergrafx ;;
		cdrom) echo cdrom ;;
		*) echo "The folder $1 has no category in build-all.sh" >&2; return 1 ;;
	esac
}

for makefile in */Makefile
do
	folder=$(dirname "$makefile")
	group=$(category "$folder") || exit 1
	make -C "$folder" || exit 1
	if [ -n "$1" ]
	then
		mkdir -p "$1/$group" || exit 1
		for rom in "$folder"/*.pce "$folder"/*.sgx "$folder"/cdrom.cue "$folder"/cdrom.bin
		do
			[ -f "$rom" ] || continue
			cp "$rom" "$1/$group/" || exit 1
		done
	fi
done
exit 0
