# Draws the picture, and splits it between the two VDCs

from pathlib import Path
from struct import pack
from zlib import compress, crc32

WIDTH, HEIGHT = 256, 224
MAP_HEIGHT = 256
BACK, WHITE, CYAN, RED = 1, 2, 3, 15
COLORS = {BACK: 0o012, WHITE: 0o777, CYAN: 0o377, RED: 0o700}
palette = [0o700] + [0] * 511
for index, color in COLORS.items():
    palette[index] = palette[0x100 + index] = color
palette[0x100] = COLORS[BACK]

# The rows with new widths and rules, and the first row of each part
FIRST, LAST = 10, 216
CIRCLE, BAR, GRID, SQUARES, NARROW, FAST, SECOND, THREE = 10, 63, 79, 118, 136, 156, 178, 196
CENTER, RADIUS = 192, 24
LEFT, RIGHT = 48, 208
WINDOW, WINDOW_512 = 64, 136
NUMBERS = [(16, 29), (16, 63), (16, 90), (16, 120), (16, 138), (16, 156), (16, 181), (16, 201)]

# The VDC B has 64 pixels in the part 5, from this one
NARROW_LEFT = 96

# The second picture of the VDC B
SECOND_ROWS = 46

# In the part 8, the VDC A has three rows in each line, and one line more
A_ROWS = HEIGHT + 2 * 21

DIGITS = [(2, 6, 2, 2, 7), (7, 1, 7, 4, 7), (7, 1, 7, 1, 7), (5, 5, 7, 1, 1), (7, 4, 7, 1, 7), (7, 4, 7, 5, 7),
          (7, 1, 1, 2, 2), (7, 5, 7, 5, 7)]

# What the VDC A and the VDC B have in each column of the part 3: transparent, background, sprite, a sprite behind the
# background, or a sprite in front of it
CASES = ['-B', '-S', 'B-', 'BB', 'BS', 'S-', 'SB', 'SS', 'Bb', 'sB']

# The rules: the VDCs that are visible
NONE, ONLY_A, ONLY_B, BOTH = 0, 1, 2, 3


def winner(mode, case):
    if case[0] == '-' or (mode, case) in ((1, 'BS'), (2, 'SB'), (2, 'sB')):
        return 1
    return 0


# The maps have 512 pixels. The reference has 256
def canvas(color):
    return [[color] * 2 * WIDTH for _ in range(MAP_HEIGHT)]


def box(image, x, y, w, h, color):
    for j in range(y, y + h):
        image[j][x:x + w] = [color] * w


def number(image, x, y, n, scale=1):
    for j, bits in enumerate(DIGITS[n]):
        for i in range(3):
            if bits & (4 >> i):
                box(image, (x + 2 * i) * scale, y + 2 * j, 2 * scale, 2, CYAN)


def cell(color, x, y, w, h):
    rows = [[color if x <= i < x + w and y <= j < y + h else 0 for i in range(16)] for j in range(16)]
    return [sum(((row[i] >> p) & 1) << (15 - i) for i in range(16)) for p in range(4) for row in rows]


CELLS = [cell(WHITE, 1, 1, 14, 6), cell(RED, 1, 1, 14, 6), cell(WHITE, 0, 1, 6, 12), cell(RED, 6, 1, 3, 12),
         cell(RED, 0, 1, 6, 12), cell(WHITE, 2, 2, 12, 8)]
CELLS_ADDRESS = 0x6000


# The windows and the rules of a row, and the ones that the program writes after the sync. The rules are for the pixels
# inside both windows, inside the window 2 only, outside, and inside the window 1 only
class Row:
    def __init__(self):
        self.widths = self.late_widths = (0, 0)
        self.rules = self.late_rules = (ONLY_A, ONLY_A, ONLY_A, NONE)
        self.command = 0

    def set(self, first, second, both, middle, outside, first_only=NONE):
        self.widths = self.late_widths = (first + WINDOW, second + WINDOW)
        self.rules = self.late_rules = (both, middle, outside, first_only)

    def bytes(self):
        result = []
        for widths, rules in ((self.widths, self.rules), (self.late_widths, self.late_rules)):
            result += [widths[0] & 255, widths[0] >> 8, widths[1] & 255, widths[1] >> 8]
            result += [rules[1] << 4 | rules[0], rules[2] << 4 | rules[3]]
        return result + [2 * self.command]


COLUMNS = ['GOOD_W1L', 'GOOD_W1H', 'GOOD_W2L', 'GOOD_W2H', 'GOOD_P1', 'GOOD_P2',
           'LATE_W1L', 'LATE_W1H', 'LATE_W2L', 'LATE_W2H', 'LATE_P1', 'LATE_P2', 'COMMANDS']


def half(y, radius):
    return round((radius ** 2 - (y + 0.5 - radius) ** 2) ** 0.5)


def pictures():
    good, a, b, sprites = canvas(BACK), canvas(BACK), canvas(RED), ([], [])
    rows = [Row() for _ in range(HEIGHT)]

    # 1: the windows cut a circle of the VDC B. The window 2 is the wide one in the upper half, and the window 1 in the lower
    # half. After the sync, the wide one covers the rest of the line
    for y in range(2 * RADIUS):
        x, w = CENTER - half(y, RADIUS), 2 * half(y, RADIUS)
        for image, color in ((a, RED), (b, WHITE), (good, WHITE)):
            box(image, x, CIRCLE + y, w, 1, color)
        if y < RADIUS:
            rows[CIRCLE + y].set(x, x + w, ONLY_A, ONLY_B, ONLY_A)
            rows[CIRCLE + y].late_widths = (WINDOW + 32, 0x3FF)
        else:
            rows[CIRCLE + y].set(x + w, x, ONLY_A, NONE, ONLY_A, ONLY_B)
            rows[CIRCLE + y].late_widths = (0x3FF, WINDOW + 32)

    # 2: the rules show a bar of the VDC B. After the sync they show nothing
    for image, color in ((a, RED), (b, WHITE), (good, WHITE)):
        box(image, LEFT, BAR, RIGHT - LEFT, 10, color)
    for y in range(BAR, BAR + 10):
        rows[y].set(LEFT, RIGHT, ONLY_A, ONLY_B, ONLY_A)
        rows[y].late_rules = (ONLY_A, NONE, ONLY_A, NONE)

    # 3: all the cases of the priority
    for mode in range(4):
        for i, case in enumerate(CASES):
            x, y = LEFT + 16 * i, GRID + 8 * mode
            box(good, x + 1, y + 1, 14, 6, WHITE)
            for vdc, image in enumerate((a, b)):
                error = vdc != winner(mode, case)
                box(image, x, y, 16, 8, BACK)
                box(image, x + 1, y + 1, 14, 6, 0 if case[vdc] in '-S' else RED if error else WHITE)
                if case[vdc] in 'Sbs':
                    sprites[vdc].append((x, y, int(error), case[vdc] != 'b'))
        for y in range(8):
            rows[GRID + 8 * mode + y].set(LEFT, RIGHT, ONLY_A, mode << 2 | BOTH, ONLY_A)

    # 4: 16 sprites of the VDC A and 8 of the VDC B. Each VDC has more, which are red
    box(a, 32, SQUARES, 224, 14, 0)
    box(b, 32, SQUARES, 224, 14, BACK)
    for i in range(24):
        sprites[i % 3 == 1].append((32 + 9 * i, SQUARES, 2, True))
        box(good, 32 + 9 * i, SQUARES + 1, 6, 12, WHITE)
    sprites[0].append((24, SQUARES, 4, True))
    for i in range(8):
        sprites[1].append((32 + 9 * (2 * i + 4), SQUARES, 3, True))
    for y in range(SQUARES, SQUARES + 14):
        rows[y].set(32, 256, ONLY_A, BOTH, ONLY_A)

    # 5: the VDC B is narrow, and its border is visible in the holes of the VDC A
    for x in (NARROW_LEFT - 32, NARROW_LEFT + 64):
        for image, color in ((a, 0), (good, BACK)):
            box(image, x, NARROW, 32, 14, WHITE)
            box(image, x + 8, NARROW + 3, 16, 8, color)
    box(a, NARROW_LEFT, NARROW, 64, 14, 0)
    box(b, 0, NARROW, 64, 14, BACK)
    box(b, 4, NARROW, 56, 14, WHITE)
    box(good, NARROW_LEFT + 4, NARROW, 56, 14, WHITE)
    for y in range(NARROW, NARROW + 14):
        rows[y].set(NARROW_LEFT - 32, NARROW_LEFT + 96, ONLY_A, BOTH, ONLY_A)

    # 6: the windows cut a triangle of the VDC B, with 512 pixels
    for y in range(10):
        x, w = 126 - 8 * y, 4 + 16 * y
        for image, color in ((a, RED), (b, WHITE)):
            box(image, 2 * x, FAST + y, 2 * w, 1, color)
        box(good, x, FAST + y, w, 1, WHITE)
        rows[FAST + y].set(0, 0, ONLY_A, ONLY_B, ONLY_A)
        rows[FAST + y].widths = rows[FAST + y].late_widths = (2 * x + WINDOW_512, 2 * (x + w) + WINDOW_512)

    # 7: the second picture of the VDC B starts again in its row 0
    box(b, LEFT, 2, 128, 12, BACK)
    for i in range(8):
        x = LEFT + 16 * i
        box(b, x + 2, 4, 12, 8, 0)
        box(good, x + 2, SECOND + 4, 12, 8, WHITE)
        sprites[1].append((x, 2, 5, False))
    for y in range(SECOND + 2, SECOND + 14):
        rows[y].set(LEFT, LEFT + 128, ONLY_A, ONLY_B, ONLY_A)

    # 8: three displays of the VDC A in each line. The window 2 ends in the middle of the third one
    for n, (x, y) in enumerate(NUMBERS):
        number(good, x, y, n)
        if n < 7:
            number(a, x, y, n, 2 if n == 5 else 1)
    box(b, WIDTH - 16, SECOND_ROWS - 32, 16, 32, BACK)
    for y in range(20):
        first, second, third = (THREE + 3 * y + n for n in range(3))
        a[first][:32] = good[THREE + y][:32]
        box(a, 16 - half(y, 10), second, 2 * half(y, 10), 1, WHITE)
        box(good, 128 - half(y, 10), THREE + y, 2 * half(y, 10), 1, WHITE)
        w = 3 * y // 5 + 1
        box(a, 16 - w, third, w, 1, WHITE)
        box(a, 16, third, 16, 1, RED)
        box(good, 240 - w, THREE + y, w, 1, WHITE)
        rows[THREE + y].set(0, 240, ONLY_A, ONLY_A, ONLY_B)

    # The number of the routine of each row
    for y, command in ((20, 1), (NARROW - 1, 2), (NARROW + 14, 3), (FAST - 3, 4), (FAST + 10, 5), (FAST + 11, 6),
                       (THREE - 1, 7), (THREE + 20, 8)):
        rows[y].command = command
    return good, a, b, sprites, rows[FIRST:LAST + 1]


# A map of 64x32 tiles, and the different tiles after it
def background(image):
    tiles, table = {}, []
    for row in range(32):
        for column in range(64):
            pixels = [line[column * 8:column * 8 + 8] for line in image[row * 8:row * 8 + 8]]
            planes = [[sum(((r[x] >> p) & 1) << (7 - x) for x in range(8)) for r in pixels] for p in range(4)]
            data = tuple(planes[p][j] | planes[p + 1][j] << 8 for p in (0, 2) for j in range(8))
            table.append(0x80 + tiles.setdefault(data, len(tiles)))
    return table + [word for data in tiles for word in data]


def attributes(sprites):
    words = []
    for x, y, n, front in sprites:
        words += [y + 64, x + 32, (CELLS_ADDRESS + 64 * n) >> 5, 0x80 if front else 0]
    return words + [0] * (256 - len(words))


def png(image):
    def chunk(name, data):
        return pack('>I', len(data)) + name + data + pack('>I', crc32(name + data))
    rows = b''
    for line in image[:HEIGHT]:
        rows += b'\0'
        for index in line[:WIDTH]:
            c = palette[index]
            r, g, b = c >> 6, (c >> 3) & 7, c & 7
            rows += bytes((r * 31 // 7 << 3, g * 63 // 7 << 2, b * 31 // 7 << 3))
    return (b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', pack('>IIBBBBB', 256, 224, 8, 2, 0, 0, 0))
            + chunk(b'IDAT', compress(rows, 9)) + chunk(b'IEND', b''))


def generate():
    good, a, b, sprites, rows = pictures()
    vce = [(c & 7) | (c & 0o70) << 3 | (c & 0o700) >> 3 for c in palette]
    cells = [word for cell in CELLS for word in cell]
    blocks = [
        ('COLORS', pack('<512H', *vce)), ('CELLS', pack('<%dH' % len(cells), *cells)),
        ('SAT_A', pack('<256H', *attributes(sprites[0]))), ('SAT_B', pack('<256H', *attributes(sprites[1])))
    ]
    for name, image in (('MAP_A', a), ('MAP_B', b)):
        words = background(image)
        blocks.append((name, pack('<%dH' % len(words), *words)))
    tables = list(zip(COLUMNS, map(bytes, zip(*[row.bytes() for row in rows]))))
    text = 'HEAD_FIRST = %d\nHEAD_ROWS = %d\nA_ROWS = %d\nSECOND = %d\nSECOND_ROWS = %d\n' % (FIRST, len(rows), A_ROWS, SECOND, SECOND_ROWS)
    data = b''
    for name, block in tables + blocks:
        text += '%s_DATA = $%04X\n%s_SIZE = $%04X\n' % (name, 0x4000 + len(data), name, len(block))
        data += block
    assert len(data) < 0x8000
    folder = Path(__file__).parent
    (folder / 'art.bin').write_bytes(data)
    (folder / 'art.inc').write_text(text)
    (folder / 'reference.png').write_bytes(png(good))


if __name__ == '__main__':
    generate()
