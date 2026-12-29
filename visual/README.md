# visual

The PC Engine and SuperGrafx should show the same still picture. Wait for the picture to settle and leave the sprite limit on. Count rows from 0 at the top of the 256 × 224 picture. The screen may stretch the picture or crop the edges.

![The ten visual checks](reference.png)

**There should be no red.** A red number means the ROM could not synchronize that check. Look at raster interrupts and CPU timing first. For RECTANGLE, inspect bit 1 (`$02`) of `$220E` even if digit 2 stays cyan.

The sprite uses palette entry `$106`, but the error routine updates `$107`. If synchronization succeeded, inspect the shape. Only checks 3 and 10 use the CPU to read the status and color the result.

The ROM uses VCE control `$04` for 263 lines, MWR `$0058` for a 64 × 64 map with sprite mode 2 and VRAM mode 0, and DCR `$10` for automatic sprite table transfers. See [Trace a missing effect](#trace-a-missing-effect) for row and cycle positions.

## 1. CIRCLE

The ROM keeps `$7E00` in DVSSR during the picture and writes `$7F00` just after row 223 ends, before the VDC takes the address for the automatic SAT transfer. The two tables differ in one sprite. Only `$7F00` holds the right half of the circle, a flipped 32 × 64 sprite at x = 52, y = 12.

A red right half means the VDC used the first table, so check for an address taken too early. If that half breaks into blocks, the horizontal flip must swap the two 16-pixel columns as well as the pixels inside them. For automatic transfers without a new request, see [satb, test 4](../satb/README.md#4-automatic).

[Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [Source](visual.asm)

## 2. RECTANGLE

On rows 24–39 the ROM splits each BXR write around the moment when the VDC takes the value. The low byte arrives in time for the current row and the high byte only affects the next one, so X alternates between 8 and 256.

Both sides of the rectangle at x = 124–139 should stay straight. A red band means the high byte changed the wrong row and exposed the other map page.

A one-row delay of the low byte can shift alternate rows by +8 and −8 pixels, making a 16-pixel step. The circle and the hollow square share these rows, so check this case first if several shapes break at the same height.

[Scroll writes and split screens](https://github.com/drhelius/turbo-tests/wiki/Scroll) · [Source](visual.asm)

## 3. HOLLOW SQUARE

Two 32 × 32 sprites overlap at x = 196, y = 16. The white one comes first in the table but sits behind the background, and the red one sits in front. The VDC must choose the white sprite first and then let the background cover its center.

A red center means the red sprite came back after the background hid the white one. A solid white square means the white sprite ignored its priority bit.

If the outline is missing, check both sprites.

A **red outline** can also report a wrong collision flag. Sprite 0 touches two other sprites behind the background at x = 224 and 255. Two status reads per row should give `1, 1` on row 86, `1, 0` on row 87 and `0, 1` on row 88.

On row 87 the first read clears a set flag and loses the second contact, which comes at the end of that read. On row 88 no flag is set, so the same read loses nothing. See [sprites, test 19](../sprites/README.md#19-two-contacts).

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [Source](visual.asm)

## 4. LONG BAR

On rows 60–75 a TIA writes 36 bytes to unused palette entries from `$080` while the bar is on the screen. The background is white only at x = 32–33 and 223, with red between them. The VCE must hold the last white pixel over x = 34–222.

If the hold starts before x = 32 it repeats the dark background. If it starts on red at x = 34, the whole interior can stay red, just as it would with no hold. A red tail suggests an early release. White beyond x = 223 suggests a late release.

[Palette accesses during display](https://github.com/drhelius/turbo-tests/wiki/Palette-timing) · [Source](visual.asm)

## 5. EIGHT SQUARES

Sprite access mode 2 needs 8 dots per cell, and this 256-pixel display leaves 64 free dots, enough for eight cells. Seven 16-pixel sprites and the first half of a 32-pixel sprite draw the white squares at x = 36–189.

The second half of that sprite and one more sprite are red. Red at x = 194–207 or 214–227 means the VDC drew more than eight cells. Seven squares mean it dropped the whole wide sprite. Keep its first cell and reject only the second.

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [Source](visual.asm)

## 6. TRIANGLE

The point should face up. For each pair of rows from 124 to 155, the ROM writes the same BYR low byte twice before the first row. The pairs start on map lines 318 down to 258. Each write makes a reload request, and the second lands on either side of the moment when the VDC clears the first.

On rows 124–139 it comes after the clear, so the second row must repeat the map line. Red stripes there mean the request was lost. On rows 140–155 it comes before the clear, so the second row must advance one line. Red stripes there mean an extra request survived. If the sides wobble, check the low three bits of BXR.

[Scroll writes and split screens](https://github.com/drhelius/turbo-tests/wiki/Scroll) · [Source](visual.asm)

## 7. SHARED WORD

The whole bar at x = 32–95 should be white. On each of rows 168–183, the map entry at x = 64 points to a tile whose first word is that same entry. The CPU replaces the word after the map fetch and before the tile fetch, so the VDC must use the old tile address and the new pixels.

On row 168 it should read `$F0B1` and then `$214E` at VRAM word `$0B10`. Red on the left means the new pixels appeared too soon. Red on the right means the old pixels lasted too long. For a red strip at the join, trace both reads.

[Changing a tile during display](https://github.com/drhelius/turbo-tests/wiki/Live-VRAM) · [Source](visual.asm)

## 8. COLORS

The squares at x = 152, 184 and 216 should be blue, orange and yellow. All three use palette entry `$031`, which the CPU changes one byte at a time on every row from 168 to 183. In the first gap the low byte turns blue to red and then red to orange.

In the second gap the high byte turns orange to yellow. Red in the middle means the orange write came late or was missed. Blue there suggests the low byte waits for the high byte.

If the last square stays orange, the high byte did not set bit 8 of the same entry. Neither low byte write should advance the palette address.

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [Source](visual.asm)

## 9. DMA BAR

Near the end of vertical blank the CPU requests a five-word VRAM transfer to the map entries of this bar. Only four words can start before the display cancels the transfer, and those four must finish.

The first four entries start red and receive white. The fifth starts white and would receive red. Red at x = 32–63 means a word is missing. Red at x = 64–71 means the VDC copied one word too many.

[VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [Source](visual.asm)

## 10. LAST PIXEL

The raster request for row 100 comes while the end of row 99 is still visible. Sprite 0 touches another sprite at x = 255 of row 99, the last pixel of the display. The first status read falls between the two events and should see only the raster flag.

The second, 22 cycles later, should see only the collision. The ROM turns the bar red if either read differs. Check for a raster request that comes after the last pixel, a collision set too early for the whole row, or a status read that does not clear the raster flag.

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [Source](visual.asm)

## Trace a missing effect

Each timed region uses three raster interrupts four rows apart. Check 5 needs no interrupt. Checks 7 and 8 share one sequence. Add 64 to each row for RCR.

Count fast CPU cycles from the first CPU cycle boundary strictly after the target row's raster request, 1–3 master clocks later. Include the extra video cycle. Times are access ends except for TIA.

| Check | Mask | Interrupt rows | Timing |
|---|---|---|---|
| 1 | `$10` | 213, 217, 221 | DVSSR high at 551 from row 223 |
| 2 | `$02` | 12, 16, 20 | BXR low at 81, high at 96 on rows 24–39 |
| 3 | `$20` | 77, 81, 85 | First reads at 471, 473 and 473 from rows 86, 87 and 88. Second reads 110 cycles later |
| 4 | `$01` | 47, 51, 55 | TIA starts at 165 on rows 60–75 |
| 6 | `$08` | 112, 116, 120 | Second BYR write on even rows, at 91 on rows 124–138 and 89 on rows 140–154 |
| 7 and 8 | `$04` | 158, 162, 166 | VWR high at 189. Palette low at 363 and 373, high at 410 on rows 168–183 |
| 9 | `$80` | 251, 255, 259 | LENR high at 432 from row 262 of the 263-line frame |
| 10 | `$40` | 91, 95, 99 | Status at 6 and 28 from row 100 |

`$220E` combines the masks of the regions that missed synchronization in the last frame. Zero means all eight regions synchronized. After six pictures the ROM sets `$2209` to 2 and keeps running.
