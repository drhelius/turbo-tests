# visual

The PC Engine and SuperGrafx should show the same still picture. Wait for the picture to settle and leave the sprite limit on. Count rows from 0 at the top of the 256 × 224 picture. The screen may stretch the picture or crop the edges.

![The ten visual checks](reference.png)

**There should be no red.** A red number means the ROM could not synchronize that check. Look at [raster interrupts](../docs/huc6270.md#63-the-raster-interrupt) and CPU timing first. With a cyan number, look at the shape. Only checks 3 and 10 use the CPU to read the status and color the result.

**1 – CIRCLE**. A red right half means the VDC may have taken the sprite table address too early. The [SAT transfer](../docs/huc6270.md#102-the-sat-transfer) starts with `$7E00` in DVSSR. The ROM changes it to `$7F00` before the VDC takes the address. Only the second table has the right half of the circle. If that half breaks into blocks, check the [horizontal flip of a 32 × 64 sprite](../docs/huc6270.md#44-sprites). For automatic transfers without a new request, see [satb, test 4](../satb/README.md).

**2 – RECTANGLE**. Both sides should be straight. A red band means the wrong page is visible. The low byte of [BXR](../docs/huc6270.md#72-the-horizontal-position) changes this row. The high byte changes the next one. On rows 24–39, X alternates between 8 and 256. If several shapes break at the same height, check this one first.

**3 – HOLLOW SQUARE**. A solid square points to [sprite priority](../docs/huc6270.md#83-who-is-in-front). The white sprite comes first in the list. It hides a red sprite even where the background covers the white one. If the center is red, check the order of those two decisions. If the outline is missing, check both 32 × 32 sprites.

A **red outline** can also mean the [collision flag](../docs/huc6270.md#85-collisions) was wrong. Sprite 0 touches two other sprites behind the background at x = 224 and 255. The two status reads should give collision bits `1, 1` on row 86, `1, 0` on row 87 and `0, 1` on row 88. On row 87 the first read clears a set flag and loses the second contact at the end of the read. On row 88 there is no first contact, so the read has no flag to clear. See [sprites, test 19](../sprites/README.md).

**4 – LONG BAR**. The CPU writes 36 bytes to unused palette entries with TIA. The [VCE holds white](../docs/huc6260.md#74-long-transfers) over the red pixels at x = 34–222. If the hold starts before the first white pixel at x = 32, most of the bar disappears. Red means the hold is missing, starts too late or ends too early. If it lasts too long, the bar extends past x = 223.

**5 – EIGHT SQUARES**. In sprite access mode 2, the VDC has 64 free dots and needs 8 per cell. Red squares mean it drew more than [eight cells](../docs/huc6270.md#82-too-many-sprites). If you see seven squares, keep the first cell of the last wide sprite. Only its second cell is over the limit.

**6 – TRIANGLE**. The point should face up. The ROM starts each pair of rows four map lines above the last pair, from line 318 to 258. It writes the same BYR value twice. Each write makes a [reload request](../docs/huc6270.md#73-the-vertical-position).

* Red stripes through the top mean a request was lost. The second write came after the clear. Repeat the map row.
* Red stripes through the bottom mean an extra request survived. The second write came before the clear. Advance one row.
* If the sides wobble, check the low three bits of BXR.

**7 – SHARED WORD**. The whole bar should be white. The map entry at x = 64 points to a tile whose first word is the map entry itself. The CPU writes that word after the [map fetch and before the tile fetch](../docs/huc6270.md#75-changing-the-vram-while-it-is-drawn). Use the old address and the new pixels.

* Red on the left means the new pixels appeared too soon. Red on the right means the old pixels lasted too long.
* For a red strip at the join, trace both reads. On row 168 the VDC should read `$F0B1` and then `$214E` at VRAM word `$0B10`.

**8 – COLORS**. The squares should be blue, orange and yellow. All use [palette entry](../docs/huc6260.md#53-reading-and-writing-colors) `$031`. The low byte turns blue to red in the first gap, then red to orange before the middle square. The high byte turns orange to yellow.

* Red in the middle means the orange write came late or was missed. Blue suggests the low byte waits for the high byte.
* If the last square stays orange, check the high byte write. It must set bit 8 of entry `$031`. Neither low byte write should advance the address.

**9 – DMA BAR**. The CPU requests five words near the end of vertical blank. Only four can start before the [display cancels the transfer](../docs/huc6270.md#105-when-the-time-ends). Let those four finish. Red in any of the first four blocks (x = 32–63) means a word is missing. A red fifth block (x = 64–71) means one word too many arrived.

**10 – LAST PIXEL**. This bar should match 9. A red bar means the raster and collision flags did not arrive in order. The [next raster request](../docs/huc6270.md#54-the-events-of-a-line) comes while row 99 is still visible. The first status read should see only raster. The second should see only the collision at x = 255 of row 99.

## Trace a missing effect

Each timed region uses three raster interrupts four rows apart. Check 5 needs no interrupt. Checks 7 and 8 share one sequence. Add 64 to each row for RCR. Count fast CPU cycles from the first CPU cycle boundary strictly after the target row's raster request, 1–3 master clocks later. Include the extra video cycle. Times are access ends except for TIA.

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
