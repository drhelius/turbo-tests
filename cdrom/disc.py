#!/usr/bin/env python3
"""Makes the image of the disc: disc.py <program.iso> <name>, for <name>.bin and <name>.cue

The tests know the places and the contents of this disc, so a change here can need another one in cd.inc and in the tests.
"""

import math
import os
import struct
import sys

SECTOR = 2352
SAMPLES = 588

# Number, kind, index 0 (None without it), index 1, more indexes, extra line of the CUE
TRACKS = [
    (1, "AUDIO", None, 0, (), None),
    (2, "MODE1/2352", 3365, 3590, (), None),
    (3, "AUDIO", 14765, 14915, (), None),
    (4, "AUDIO", 15667, 15817, (17317, 18067), None),
    (5, "AUDIO", None, 24817, (), None),
    (6, "AUDIO", None, 54817, (), None),
    (7, "AUDIO", 57817, 57967, (), "FLAGS PRE"),
    (8, "AUDIO", 60967, 61117, (), None),
    (9, "AUDIO", None, 62317, (), "ISRC XXTST2600001"),
    (10, "AUDIO", None, 63217, (), None),
    (11, "MODE1/2352", 64287, 64512, (), None),
]
END = 68758
GAP = 150
PROGRAM = 512

# Sectors with their own number, and sectors full of $08, the byte that makes no sound in the ADPCM
NUMBERED = ((4102, 1024), (13490, 16), (64512, 2048), (68592, 16))
QUIET = (11782, 256)


def mix(value):
    for _ in range(2):
        value = (value ^ value >> 16) * 0x45D9F3B & 0xFFFFFFFF

    return value ^ value >> 16


def crc_table(polynomial):
    table = []

    for value in range(256):
        value <<= 8

        for _ in range(8):
            value = (value << 1 ^ (polynomial if value & 0x8000 else 0)) & 0xFFFF

        table.append(value)

    return table


CRC = crc_table(0x1021)


def numbered(sector):
    """Eight pages of 256 bytes: "PT", the page, 0, the sector (3) and its inverse (3), bytes that depend on them, and a CRC-16"""
    result = b""

    for page in range(8):
        place = sector.to_bytes(3, "little")
        row = bytes((0x50, 0x54, page, 0)) + place + bytes(255 - i for i in place)
        row += struct.pack("<61I", *(mix((sector * 8 + page) * 64 + i) for i in range(61)))
        crc = 0xFFFF

        for value in row:
            crc = (crc << 8 & 0xFFFF) ^ CRC[crc >> 8 ^ value]

        result += row + crc.to_bytes(2, "little")

    return result


# The sectors of data: sync, address, EDC and ECC of ECMA-130

EDC = []
DOUBLE = []
THIRD = [0] * 256

for i in range(256):
    value = i

    for _ in range(8):
        value = value >> 1 ^ (0xD8018001 if value & 1 else 0)

    EDC.append(value)
    DOUBLE.append(i << 1 ^ (0x11D if i & 0x80 else 0))

for i in range(256):
    THIRD[i ^ DOUBLE[i]] = i


def parity(raw, place, rows, columns, step_row, step_column, size):
    for row in range(rows):
        index = (row >> 1) * step_row + (row & 1)
        a = b = 0

        for _ in range(columns):
            value = raw[12 + index]
            index += step_column

            if index >= size:
                index -= size

            a = DOUBLE[a ^ value]
            b ^= value

        a = THIRD[DOUBLE[a] ^ b]
        raw[place + row] = a
        raw[place + rows + row] = a ^ b


def encode(data, sector):
    raw = bytearray(SECTOR)
    raw[1:11] = b"\xFF" * 10
    raw[12:16] = address(sector) + b"\x01"
    raw[16:2064] = data
    edc = 0

    for value in raw[:2064]:
        edc = edc >> 8 ^ EDC[(edc ^ value) & 0xFF]

    raw[2064:2068] = edc.to_bytes(4, "little")
    parity(raw, 2076, 86, 24, 2, 86, 2064)
    parity(raw, 2248, 52, 43, 86, 88, 2236)
    return raw


def address(sector):
    sector += 150
    return bytes(value // 10 * 16 + value % 10 for value in (sector // 4500, sector // 75 % 60, sector % 75))


def data_track(first, count, contents):
    """The codes are linear, so a sector is the one with address 0 and the difference of each byte of its address"""
    parts = {}
    known = {}

    def number(data, place):
        return int.from_bytes(encode(data, place), "little")

    zero = -150
    empty = number(bytes(2048), zero)

    def shift(sector):
        result = 0

        for i, value in enumerate(address(sector)):
            if (i, value) not in parts:
                place = (value // 16 * 10 + value % 16) * (4500, 75, 1)[i] + zero
                parts[i, value] = number(bytes(2048), place) ^ empty

            result ^= parts[i, value]

        return result

    for sector in range(first, first + count):
        data = contents.get(sector, bytes(2048))

        if data not in known:
            code = number(data, zero)

            if len(known) < 8:
                known[data] = code
        else:
            code = known[data]

        yield (code ^ shift(sector)).to_bytes(SECTOR, "little")


def signals():
    """40 seconds of simple signals, for the tracks 6 and 7. The tests use the steady levels, in the seconds 2 to 4"""
    levels = (1, -1, 2, -2, 16, -16, 256, -256, 2048, -2048)
    sine = [round(6000 * math.sin(2 * math.pi * i * 10 / 441)) for i in range(441)]
    low = [round(4000 * math.sin(2 * math.pi * i * 4 / 441)) for i in range(441)]
    high = [round(4000 * math.sin(2 * math.pi * i * 60 / 441)) for i in range(441)]
    sizes = (1024, -1024, 4096, -4096, 8192, -8192)
    parts = (
        (2, lambda n, count: (0, 0)),
        (3, lambda n, count: (levels[n * 10 // count], -levels[9 - n * 10 // count])),
        (4, lambda n, count: (sizes[n * 6 // count] if n % 127 == 64 else 0, 0)),
        (4, lambda n, count: (0, sizes[n * 6 // count] if n % 131 == 64 else 0)),
        (3, lambda n, count: (n // 149 % 2 * 4096, 4096 - n // 157 % 2 * 8192)),
        (3, lambda n, count: ((n % SAMPLES - 294) * 16, (293 - n % SAMPLES) * 8)),
        (3, lambda n, count: ((1, 2, 4)[n * 3 // count] * (1 if n % 2 else -1), n // 2 % 2)),
        (15, lambda n, count: (sine[n % 441], sine[n % 441])),
        (3, lambda n, count: (low[n % 441], high[n % 441])),
    )
    result = []

    for seconds, sound in parts:
        count = seconds * 44100
        result.append(b"".join(struct.pack("<hh", *sound(n, count)) for n in range(count)))

    return b"".join(result)


def time(sectors):
    return f"{sectors // 4500:02d}:{sectors // 75 % 60:02d}:{sectors % 75:02d}"


def cue(name):
    lines = [f'FILE "{name}" BINARY']

    for number, kind, index0, index1, indexes, extra in TRACKS:
        lines.append(f"  TRACK {number:02d} {kind}")

        if extra:
            lines.append(f"    {extra}")

        if index0 is not None:
            lines.append(f"    INDEX 00 {time(index0)}")

        lines += [f"    INDEX {i:02d} {time(place)}" for i, place in enumerate((index1,) + indexes, 1)]

    return "\r\n".join(lines) + "\r\n"


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        return 1

    with open(sys.argv[1], "rb") as f:
        program = f.read()

    program += bytes(-len(program) % 2048)

    if len(program) > PROGRAM * 2048:
        sys.exit("the program is too long")

    contents = {TRACKS[1][3] + i // 2048: program[i:i + 2048] for i in range(0, len(program), 2048)}
    contents.update((QUIET[0] + i, b"\x08" * 2048) for i in range(QUIET[1]))

    for first, count in NUMBERED:
        contents.update((sector, numbered(sector)) for sector in range(first, first + count))

    sound = signals()

    with open(sys.argv[2] + ".bin", "wb") as f:
        for i, (number, kind, index0, index1, _, _) in enumerate(TRACKS):
            following = TRACKS[i + 1] if i + 1 < len(TRACKS) else None
            end = END if following is None else following[3] if following[2] is None else following[2]

            if kind == "AUDIO":
                f.seek(index1 * SECTOR)
                f.write(sound if number in (6, 7) else b"")
            else:
                f.seek((index1 - GAP) * SECTOR)
                f.writelines(data_track(index1 - GAP, end - index1 + GAP, contents))

        f.truncate(END * SECTOR)

    with open(sys.argv[2] + ".cue", "w", newline="") as f:
        f.write(cue(os.path.basename(sys.argv[2]) + ".bin"))

    return 0


if __name__ == "__main__":
    sys.exit(main())
