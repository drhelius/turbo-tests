from pathlib import Path
from struct import pack
from zlib import compress, crc32

BACK, WHITE, CYAN, RED = 1, 2, 3, 15
colors = {BACK: 0o012, WHITE: 0o777, CYAN: 0o177, RED: 0o700}
digits = [
    (7, 5, 5, 5, 7), (2, 6, 2, 2, 7), (7, 1, 7, 4, 7), (7, 1, 7, 1, 7),
    (5, 5, 7, 1, 1), (7, 4, 7, 1, 7), (7, 4, 7, 5, 7),
    (7, 1, 2, 2, 2), (7, 5, 7, 5, 7), (7, 5, 7, 1, 7)
]
modes = (0x00, 0x10, 0x20, 0x30, 0x40, 0x50, 0x60, 0x70, 0x03, 0x03, 0x10)
starts = {10: 0x83, 11: 0x50}
pixels = (13, 6, 11)
split = (8, 18)
map_base = 0x2000
tile_base = 0x4800


def box(image, x, y, w, h, color):
    for row in image[y:y + h]:
        row[x:x + w] = [color] * w


def circle(image, x, y, r, color):
    for j in range(-r, r):
        for i in range(-r, r):
            if (2 * i + 1) ** 2 + (2 * j + 1) ** 2 <= (2 * r) ** 2:
                image[y + j][x + i] = color


def picture():
    image = [[BACK] * 256 for _ in range(224)]
    for x in (16, 200):
        for y in (16, 200):
            box(image, x, y, 40, 8, WHITE)
    for x in (16, 232):
        for y in (16, 168):
            box(image, x, y, 8, 40, WHITE)

    circle(image, 128, 112, 64, WHITE)
    circle(image, 128, 112, 52, BACK)
    circle(image, 128, 112, 36, CYAN)
    circle(image, 128, 112, 30, BACK)

    for i in range(24):
        box(image, 127 - i, 12 + i, 2 + 2 * i, 1, CYAN)
    box(image, 104, 188, 48, 8, CYAN)
    box(image, 104, 202, 48, 8, CYAN)
    box(image, 20, 96, 32, 32, CYAN)
    circle(image, 220, 112, 16, CYAN)
    return image


def number(n):
    image = [[BACK] * 32 for _ in range(32)]
    x = 10 if n < 10 else 2
    for digit in str(n):
        for j, bits in enumerate(digits[int(digit)]):
            for i in range(3):
                if bits & (4 >> i):
                    box(image, x + 4 * i, 6 + 4 * j, 4, 4, CYAN)
        x += 16
    return image


def png(image):
    def chunk(name, data):
        return pack('>I', len(data)) + name + data + pack('>I', crc32(name + data))

    def rgb(c):
        r, g, b = c >> 6, (c >> 3) & 7, c & 7
        return bytes((r * 31 // 7 << 3, g * 63 // 7 << 2, b * 31 // 7 << 3))

    lookup = {i: rgb(c) for i, c in colors.items()}
    data = b''.join(b'\0' + b''.join(lookup[c] for c in row) for row in image)
    header = pack('>2I5B', 256, 224, 8, 2, 0, 0, 0)
    return b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', header) + chunk(b'IDAT', compress(data, 9)) + chunk(b'IEND', b'')


def words(values):
    return b''.join(pack('<H', v) for v in values)


def plane(row, bit):
    value = 0
    for pixel in row:
        value = (value << 1) | ((pixel >> bit) & 1)
    return value


def sprite(image):
    return words(plane(row[x:x + 16], p) for y in (0, 16) for x in (0, 16)
                 for p in range(4) for row in image[y:y + 16])


def background(image):
    tiles = {}
    bat = []
    for y in range(0, 224, 8):
        for x in range(0, 256, 8):
            tile = [[pixels[c - 1] for c in row[x:x + 8]] for row in image[y:y + 8]]
            data = bytes(plane(row, b + i) for b in (0, 2) for row in tile for i in (0, 1))
            bat.append(tiles.setdefault(data, tile_base // 16 + len(tiles)))
    return bat, b''.join(tiles)


def layout(bat, palettes, width, height):
    entries = {}
    for i, tile in enumerate(bat):
        x = (i % 32 - 16) % width
        y = (i // 32 - 14) % height
        entries[y * width + x] = (palettes[i // 32] << 12) | tile

    runs = []
    addresses = sorted(entries)
    for address in addresses:
        if runs and address == runs[-1][0] + runs[-1][1]:
            runs[-1][1] += 1
        else:
            runs.append([address, 1])
    assert len(entries) == 896 and len(runs) <= 30
    return words(entries[a] for a in addresses), words(v for a, size in runs for v in (a, size - 1))


def palette(*masks, zero=RED):
    table = [zero] + [RED] * 15
    for mask in masks:
        for i, c in zip(pixels, (BACK, WHITE, CYAN)):
            table[i & mask] = c
    return words((c & 7) | ((c & 0o70) << 3) | ((c & 0o700) >> 3) for c in (colors[i] for i in table))


def generate():
    image = picture()
    bat, tiles = background(image)
    maps, lists, settings = bytearray(), bytearray(), bytearray()
    scroll_x, scroll_y = bytearray(), bytearray()
    for n, mode in enumerate(modes, 1):
        width = (32, 64, 128, 128)[(mode >> 4) & 3]
        height = 64 if mode & 0x40 else 32
        first = n if n <= 10 else n + 2
        palettes = [first] * 28
        sets = [[0x03 if mode & 3 else 0x0F], [], []]
        if n == 10:
            palettes = [first + (y >= split[0]) + (y >= split[1]) for y in range(28)]
            sets = [[0x0C], [0x0C, 0x03], [0x03]]
        block, runs = layout(bat, palettes, width, height)
        scroll_x.append((width * 8 - 128) >> 8)
        scroll_y.append((height * 8 - 112) >> 8)
        settings.extend(bytes((mode, starts.get(n, mode))))
        settings.extend(words((map_base + len(maps) // 2, 0x4000 + len(lists))))
        settings.extend(bytes((len(runs), first * 16)))
        maps.extend(block)
        lists.extend(runs)
        for masks in sets:
            lists.extend(palette(*masks))

    cells = b''.join(sprite(number(n)) for n in range(1, len(modes) + 1))
    assert map_base + len(maps) // 2 <= tile_base and tile_base + len(tiles) // 2 <= 0x6000
    data = bytearray(lists)
    offsets = [f'MAP_BASE = ${map_base:04X}\nTILE_BASE = ${tile_base:04X}\n']
    for name, block in [('MODES', settings), ('SCROLL_X', scroll_x), ('SCROLL_Y', scroll_y),
                        ('MAPS', maps), ('TILES', tiles), ('CELLS', cells),
                        ('OFF', palette() * 3), ('LABEL', palette(0x03, zero=BACK))]:
        offsets.append(f'{name}_DATA = ${0x4000 + len(data):04X}\n{name}_SIZE = ${len(block):04X}\n')
        data.extend(block)
    assert len(data) < 0x8000
    for y, row in enumerate(number(1)):
        image[96 + y][112:144] = row
    folder = Path(__file__).parent
    (folder / 'art.bin').write_bytes(data)
    (folder / 'art.inc').write_text(''.join(offsets))
    (folder / 'reference.png').write_bytes(png(image))


if __name__ == '__main__':
    generate()
