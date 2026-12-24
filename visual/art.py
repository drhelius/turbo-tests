from pathlib import Path
from struct import pack
from zlib import compress, crc32

BACK, WHITE, CYAN, EDGE, RED = 1, 2, 3, 4, 15
BLUE, ORANGE, YELLOW = 0x31, 512, 513
palette = [0] * 512
palette[:5] = [0o777, 0o012, 0o777, 0o177, 0o777]
palette[5:15] = [palette[CYAN]] * 10
palette[RED] = 0o700
palette[0x11] = palette[BACK]
palette[0x21] = palette[RED]
palette[BLUE] = 0o137
palette[0x100] = palette[BACK]
palette[0x101:0x110] = palette[1:16]
palette[0x111:0x120] = palette[1:16]
for i in range(1, 16):
    changed = (i & 1) == ((i >> 2) & 1)
    palette[0xE0 + i] = palette[RED if changed else WHITE]
    palette[0xF0 + i] = palette[WHITE if changed else RED]

digits = [
    (7, 5, 5, 5, 7), (2, 6, 2, 2, 7), (7, 1, 7, 4, 7), (7, 1, 7, 1, 7),
    (5, 5, 7, 1, 1), (7, 4, 7, 1, 7), (7, 4, 7, 5, 7),
    (7, 1, 2, 2, 2), (7, 5, 7, 5, 7), (7, 5, 7, 1, 7)
]

labels = [(12, 27), (92, 27), (172, 27), (12, 63), (12, 103),
          (12, 135), (12, 171), (120, 171), (12, 199), (124, 199)]
lights = (152, 184, 216)
alias_base = 44 * 64 + 16
dma_target = 25 * 64 + 4


def canvas(w=256, h=224, color=0):
    return [[color] * w for _ in range(h)]


def crop(image, x, y, w=16, h=16):
    return [row[x:x + w] for row in image[y:y + h]]


def box(image, x, y, w, h, color):
    for j in range(y, y + h):
        image[j][x:x + w] = [color] * w


def number(image, x, y, n):
    for digit in str(n):
        for j, bits in enumerate(digits[int(digit)]):
            for i in range(3):
                if bits & (4 >> i):
                    box(image, x + 2 * i, y + 2 * j, 2, 2, 4 + n)
        x += 8


def picture():
    image = canvas(color=BACK)
    for n, (x, y) in enumerate(labels, 1):
        number(image, x, y, n)
    for y in range(12, 52):
        for x in range(32, 72):
            if (2 * x - 103) ** 2 + (2 * y - 63) ** 2 <= 40 ** 2:
                image[y][x] = WHITE
    box(image, 124, 12, 16, 40, WHITE)
    box(image, 196, 16, 32, 32, WHITE)
    box(image, 204, 24, 16, 16, BACK)
    box(image, 32, 60, 192, 16, WHITE)
    for i in range(8):
        box(image, 36 + 20 * i, 101, 14, 14, WHITE)
    for j in range(32):
        box(image, 127 - j, 124 + j, 2 + 2 * j, 1, WHITE)
    box(image, 32, 168, 64, 16, WHITE)
    for x, color in zip(lights, (BLUE, ORANGE, YELLOW)):
        box(image, x, 168, 16, 16, color)
    box(image, 32, 200, 40, 8, WHITE)
    box(image, 152, 200, 40, 8, EDGE)
    return image


def layers(image):
    bg = crop(image, 0, 0, 256, 224)
    circle = canvas(32, 64)
    for y in range(12, 52):
        for x in range(52, 72):
            if bg[y][x] == WHITE:
                circle[y - 12][83 - x] = WHITE
                bg[y][x] = RED
    box(bg, 196, 16, 32, 32, 0)
    box(bg, 204, 24, 16, 16, BACK)
    box(bg, 34, 60, 189, 16, RED)
    box(bg, 32, 101, 192, 14, BACK)
    for n in (2, 6):
        x, y = labels[n - 1]
        box(bg, x, y, 6, 10, BACK)
    for x in lights:
        box(bg, x, 168, 16, 16, BLUE)
    return bg, circle


def png(scene):
    def chunk(name, data):
        return pack('>I', len(data)) + name + data + pack('>I', crc32(name + data))

    def rgb(c):
        r, g, b = c >> 6, (c >> 3) & 7, c & 7
        return bytes((r * 31 // 7 << 3, g * 63 // 7 << 2, b * 31 // 7 << 3))

    lookup = [rgb(c) for c in palette + [0o730, 0o770]]
    pixels = b''.join(b'\0' + b''.join(lookup[c] for c in row) for row in scene)
    header = pack('>2I5B', 256, 224, 8, 2, 0, 0, 0)
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) + chunk(b'IDAT', compress(pixels, 9)) + chunk(b'IEND', b'')


def words(values):
    return b''.join(pack('<H', v) for v in values)


def plane(row, bit):
    value = 0
    for pixel in row:
        value = (value << 1) | ((pixel >> bit) & 1)
    return value


def sprites(circle):
    patterns = bytearray()
    sat = bytearray()

    def sprite(x, y, image, flags=0x80):
        wide = len(image[0]) == 32
        height = len(image) // 16
        alignment = 2 * height if wide else 1
        patterns.extend(bytes(-len(patterns) % (128 * alignment)))
        index = len(patterns) // 128
        for j in range(0, len(image), 16):
            for i in range(0, len(image[0]), 16):
                cell = crop(image, i, j)
                patterns.extend(words(plane(row, b) for b in range(4) for row in cell))
        flags |= (wide << 8) | ((height // 2) << 12)
        sat.extend(words([y + 64, x + 32, (0x180 + index) << 1, flags]))

    probe = canvas(32, 16)
    left, right = canvas(16, 16), canvas(16, 16)
    for y in (86, 87):
        probe[y - 84][0] = left[y - 84][0] = WHITE
    for y in (86, 87, 88, 99):
        probe[y - 84][31] = right[y - 84][0] = WHITE
    sprite(224, 84, probe, 0)
    sprite(224, 84, left, 0)
    sprite(255, 84, right, 0)

    circle_offset = len(sat)
    sprite(52, 12, circle, 0x880)
    sprite(196, 16, canvas(32, 32, WHITE), 0x01)
    sprite(196, 16, canvas(32, 32, RED), 0x81)

    square = canvas(16, 16)
    box(square, 0, 1, 14, 14, WHITE)
    for i in range(7):
        sprite(36 + 20 * i, 100, square)
    last = canvas(32, 16)
    box(last, 0, 1, 14, 14, WHITE)
    box(last, 18, 1, 14, 14, RED)
    sprite(176, 100, last)
    box(square, 0, 1, 14, 14, RED)
    sprite(214, 100, square)
    for n in (2, 6):
        x, y = labels[n - 1]
        digit = canvas(16, 16)
        number(digit, 0, 0, n)
        sprite(x, y, digit)
    assert len(patterns) <= 124 * 128 and len(sat) <= 512
    good = sat.ljust(512, b'\0')
    early = bytearray(good)
    early[circle_offset:circle_offset + 8] = bytes(8)
    return patterns, early + good


def background(bg):
    page = canvas(512, 512, BACK)

    def place(y, x, row):
        for i, c in enumerate(row):
            page[y][(x + i) % 512] = c

    for y, row in enumerate(bg):
        if 24 <= y < 40:
            x = 8 if y % 2 == 0 else 256
            wrong = row[:]
            wrong[116:148] = [RED] * 32
            place(y, x, row)
            place(y, x + 256, wrong)
        elif 168 <= y < 184:
            place(352 + (y - 168) * 8, 64, row)
        elif not 124 <= y < 156:
            place(y, 0, row)

    for n in (7, 8):
        x, y = labels[n - 1]
        number(page, x, y, n)

    for i in range(16):
        v = 318 - 4 * i
        x = 8 + i % 8
        box(page, x + 32, v - 1, 192, 4, RED)
        box(page, x + 288, v - 1, 192, 4, RED)
        place(v, x, bg[124 + 2 * i])
        place(v + (i >= 8), x + 256, bg[125 + 2 * i])

    tiles = {}
    bat = []
    for y in range(0, 512, 8):
        for x in range(0, 512, 8):
            tile = crop(page, x, y, 8, 8)
            bank = tile[0][0] >> 4
            if y >= 352:
                tile = [tile[0]] * 8
            assert all(c >> 4 == bank for row in tile for c in row), (x, y)
            data = bytes(plane(row, b + i) for b in (0, 2) for row in tile for i in (0, 1))
            index = tiles.setdefault(data, 0x200 + len(tiles))
            bat.append((bank << 12) | index)

    restore = []
    for i in range(16):
        address = alias_base + 64 * i
        tile = address >> 4
        bat[address - 4:address] = [0xE000 | tile] * 4
        bat[address:address + 4] = [0xF000 | tile] * 4
        bat[address + 8] = 0x1100 | (tile ^ 255)
        restore.append(bat[address])

    white = bat[dma_target]
    red = tiles.setdefault(bytes([255] * 32), 0x200 + len(tiles))
    assert len(tiles) <= 0x300
    reset = words([red] * 4 + [white])
    source = words([white] * 4 + [red])
    solid = words([255] * 8 + [0] * 8)
    return words(bat) + solid * 256 + b''.join(tiles), words(restore), reset, source


def generate():
    image = picture()
    bg, circle = layers(image)
    patterns, sat = sprites(circle)
    tiles, restore, reset, source = background(bg)
    vce = words((c & 7) | ((c & 0o70) << 3) | ((c & 0o700) >> 3) for c in palette)
    data = bytearray()
    offsets = [f'ALIAS_BASE = ${alias_base:04X}\nDMA_TARGET = ${dma_target:04X}\n']
    for name, block in [('INITIAL', reset), ('SOURCE', source), ('MAP', tiles),
                        ('RESTORE', restore),
                        ('CELLS', patterns), ('SAT', sat), ('COLORS', vce)]:
        offsets.append(f'{name}_DATA = ${0x4000 + len(data):04X}\n{name}_SIZE = ${len(block):04X}\n')
        data.extend(block)
    assert len(data) < 0x8000
    folder = Path(__file__).parent
    (folder / 'art.bin').write_bytes(data)
    (folder / 'art.inc').write_text(''.join(offsets))
    (folder / 'reference.png').write_bytes(png(image))


if __name__ == '__main__':
    generate()
