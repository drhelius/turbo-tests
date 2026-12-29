# visual — Ten video timing checks in one picture

A still picture can hide a lot of activity. The long white bar, for example, has 189 red pixels in the middle of every row. The CPU writes to the palette just as the video color encoder (VCE) reaches the bar.

While the port is busy the encoder [repeats white](https://github.com/drhelius/turbo-tests/wiki/Palette-timing#which-pixels-are-lost) over all 189 pixels. An emulator that ignores CPU palette accesses during display can show a red bar even with every tile in the right place.

![Ten checks with cyan numbers, white shapes and three colored squares](reference.png)

Wait for the picture to settle. On both PC Engine and SuperGrafx, leave the hardware sprite limit enabled. Compare the 256 × 224 picture with the reference, counting from (0, 0) at the top left. A display may stretch the image or crop the outer edges.

**There should be no red.** Read the number before interpreting the shape.

- A red number reports that the program missed its timing reference. The ROM skips the timed work for that region. Check the raster interrupts and CPU instruction times first.
- A cyan number identifies the shape to inspect. It does not certify the pixels. Checks 7 and 8 share a timing reference. Check 5 runs without one.
- In checks 3 and 10 the ROM also reads the video display controller (VDC) status and uses the result to color part of the picture. The VDC can detect a collision when opaque pixels of sprite 0 and another sprite overlap. These contacts are hidden elsewhere on screen.

The labels 2 and 6 are themselves sprites. The four bits of each color number occupy separate planes in the sprite pattern. The ROM draws a digit with color number 4 plus its test number, so these two use 6 and 10. Each needs data from both pairs of sprite planes. The program changes sprite palette entries `$106` and `$10A` to report synchronization for them.

## Assembling the top row

The timed checks count fast CPU cycles from the first CPU boundary after the [raster request](https://github.com/drhelius/turbo-tests/wiki/Raster#choosing-a-row) for a chosen row. The request comes 135 master clocks before the next horizontal sync, the signal that starts a physical line. The CPU boundary follows the request by one to three master clocks.

A fast cycle lasts three master clocks and one line takes 455 fast cycles. Cycle 551 from row 223 is therefore cycle 96 from row 224, the first row in vertical blank.

The circle joins a sprite to the background. The rectangle comes from alternating parts of the background map. The hollow square combines two sprites with the same background. If all three break across the same rows, examine the scroll change in check 2 first.

### 1. CIRCLE

**Can a source change at cycle 551 from row 223 still affect the automatic copy?**

During vertical blank, the interval between pictures, the VDC automatically copies a table of sprite positions and attributes from video memory. It decides to copy the table before it takes the source address.

During display the source register (DVSSR) points to word `$7E00`. The CPU changes it to `$7F00` at cycle 96 from row 224. That puts the write `96 × 3 − 135 + (1 to 3)`, or 154–156 master clocks, after horizontal sync.

In the timing model the VDC accepts the [automatic copy](https://github.com/drhelius/turbo-tests/wiki/SATB#start-of-the-transfer) at clock 140. The first word position is at 150 in mode 0, but the controller takes the source address only at 172. The change should still reach this transfer.

If the circle fails, check AUTOMATIC in `satb.pce` first. It checks refresh with the address held fixed. ADDRESS LIMIT then checks the timing of the change to the source.

The circle spans x = 32–71 and y = 12–51. Only the second table supplies the horizontally flipped 32 × 64 sprite at (52, 12). It covers the red right half of the circle with white.

If that half stays red, check when the VDC takes the source address and whether the sprite appeared. If the half breaks into blocks, check that the flip exchanges the two 16-pixel columns as well as reversing the pixels inside each.

### 2. RECTANGLE

**Can one row use the new low byte of a scroll position with the previous high byte?**

On rows 24–39 the CPU writes the horizontal scroll register (BXR) in two steps. The low byte write ends at cycle 81 and the high byte write at 96. The VDC [takes the scroll position](https://github.com/drhelius/turbo-tests/wiki/Scroll#horizontal-scroll) between writes.

On even rows the new low byte `$08` joins the previous high byte `$00` to give 8. On odd rows `$00` joins `$01` to give 256. The ROM places the rectangle at different map positions so the displayed sides stay at x = 124 and 139.

A red band suggests that the wrong high byte exposed the other half of the map. A low byte delayed one row can shift alternate rows by eight pixels in opposite directions, making a 16-pixel step.

### 3. HOLLOW SQUARE

**Which sprite wins when the background covers the first one?**

Two solid 32 × 32 sprites coincide at (196, 16). The white sprite comes first in the table and has low background priority. The red one comes later and has high priority. The priority rules select white first. The VDC then covers its middle 16 × 16 pixels with the opaque background. The transparent border lets white through.

A red center suggests that the renderer gave the second sprite another chance after hiding the first. A solid white square suggests that it ignored background priority. If the outline disappears, check the white sprite and the transparent background around the center. A missing second sprite can go unnoticed here.

**A red outline can also report a collision error.** Behind the background, sprite 0 touches one sprite at x = 224 and another at x = 255. The ROM reads the collision bit twice per row, 110 fast CPU cycles apart. It colors the white sprite red if any of the six bits differ.

In the high-speed timing model, the CPU samples status four master clocks before the read ends. If it finds a collision, the VDC keeps clearing the flag through the end of the read. A second contact in that short interval can disappear.

| Row | What happens during the first read | First bit | Second bit |
|---|---|---|---|
| 86 | The read clears the first contact in time for the second to set the bit again. | 1 | 1 |
| 87 | A read two cycles later clears the first contact and loses the second at the end of the read. | 1 | 0 |
| 88 | There is no contact at x = 224. The same late read finds nothing to clear, so the second contact survives. | 0 | 1 |

For a numerical check of the same clear and reassertion behavior, use [TWO CONTACTS in `sprites.pce`](../sprites/README.md#19-two-contacts). The contacts are at different coordinates, but their separation is also 31 pixels.

## What fits in one row

The next two checks use different limits. A busy palette port can make one pixel last for most of a row. A busy video memory interface can leave the VDC time to fetch only half of a sprite.

### 4. LONG BAR

**Does a palette transfer hold the current color for the full access?**

On rows 60–75 the background is white at x = 32–33 and 223, and red from 34 through 222. The CPU uses the `TIA` block transfer instruction to write 36 bytes to alternating palette data ports, starting at unused entry `$080`. The bar uses none of those entries.

At four clocks per dot, the gaps between consecutive writes are too short for a new pixel to reach the output. The bar’s interior becomes white because the encoder repeats the last white pixel throughout the transfer.

A hold that begins before the first white pixel can repeat dark blue. A hold that first captures red can look like no hold at all. A red tail suggests that the encoder resumed too soon. White beyond x = 223 suggests it resumed too late.

### 5. EIGHT SQUARES

**Can the last available sprite fetch draw just the left half of a wide sprite?**

The VDC fetches sprite patterns in 16-pixel units called cells. Of the 336 dot periods available for fetches, the background needs 256 + 16. The remaining 64 are available for sprite data. In sprite access mode 2 each cell costs eight periods, so seven narrow sprites leave room for one more cell. The next sprite is two cells wide.

Count eight white squares between x = 36 and 189 on rows 101–114. Seven suggest the VDC rejected the entire wide sprite. Red at x = 194–207 exposes its second cell. Red at x = 214–227 exposes the following sprite. Either extra square is a reason to check the fetch limit.

## Changing the background while it is being drawn

The triangle changes the map line the VDC reads. The two panels beneath it change the contents of video memory and the palette while the VDC is already drawing the row.

### 6. TRIANGLE

**Can a second write of the same scroll value make the next row repeat a map line?**

Writing the [vertical scroll register](https://github.com/drhelius/turbo-tests/wiki/Scroll#vertical-scroll) (BYR) requests a reload of the background line counter, even if the value stays the same. During display the VDC checks for a reload, clears the accepted request, then takes the value. The row shows that value plus one. A second write between the check and the clear loses its request. One just after the clear can request another reload for the next row.

For each pair of rows the CPU writes the same low byte twice before the first row. The first pair starts at map line 318, the next at 314, and so on down to 258.

The triangle spans x = 96–159. The CPU moves the second write two cycles earlier halfway down it. It also switches to the other half of the map for the second row in every pair. That half contains the next slice of the triangle only on the expected line.

| Picture rows | Second write on the even row | Map lines for the first pair in this band | Why the second row looks right |
|---|---|---|---|
| 124–139 | Cycle 91, after the first request clears | 318, 318 | The new request survives and reloads the same line. |
| 140–155 | Cycle 89, before the first request clears | 286, 287 | Both requests clear together and the counter advances. |

The point should face up. Red stripes in the upper half suggest a lost reload. Stripes below suggest an extra reload. If the sides wobble, also check the low three bits of BXR, which move the starting pixel within a tile.

### 7. SHARED WORD

**Can the VDC read one word as a map entry and then read its replacement as pixel data?**

On rows 168–183, the [map entry at x = 64](https://github.com/drhelius/turbo-tests/wiki/Live-VRAM#changing-a-word-after-the-map-fetch) selects a tile whose first word occupies that very same address. On row 168 the background starts at map pixel (64, 352). Screen x = 64 reaches tile column 16 of row 44. With 64 entries per row, the address is `44 × 64 + 16 = $0B10`.

Each new screen row advances the starting map line by eight. This selects the first pixel row of a new tile row every time. The eight map entries across the bar use the same pattern for that row. The entry at x = 64 coincides with the pattern’s first word.

On row 168 the word `$F0B1` selects palette `$F` and tile `$0B1`. Each tile takes 16 words, so tile `$0B1` starts at `$0B10`. The CPU requests the replacement `$214E` at cycle 189, between the deadlines for the two reads. The VDC must keep the original tile selection and fetch the new pixels.

The four tiles on the left use a palette that makes the old pixels white. The four on the right use one that makes the new pixels white. Expect a continuous white bar from x = 32 to 95.

Red on the left suggests the new data arrived too early. Red on the right suggests the old data lasted too long. For a narrow red strip at x = 64, check both the map read and the pixel read.

### 8. COLORS

**Does each byte written to a palette entry take effect immediately?**

All three 16-pixel squares use entry `$031`. On every row from 168 to 183 the CPU restores blue, writes the low byte twice in the first gap, then writes the high byte in the second gap. A low-byte write preserves both the high bit and the palette address. A high-byte write updates bit 8 and advances the address.

| Position | Write to entry `$031` | Result |
|---|---|---|
| x = 152–167 | Start with `$0CF` | Blue |
| First gap | Low byte `$38` | Temporary red, hidden in the gap |
| x = 184–199 | Low byte `$F8` in the first gap | Orange, `$0F8` |
| x = 216–231 | High byte `$01` in the second gap | Yellow, `$1F8` |

Red in the middle suggests the second low write missed the entry or came late. Blue there can indicate that the encoder waits for the high byte. If the last square stays orange, check that the high write reached the same entry.

## Two bars that report events elsewhere in the frame

Both bottom bars should be white on rows 200–207. The left one shows which words a transfer copied before display began. The right one reports the order of two events near the end of row 99.

### 9. DMA BAR

**Can a video memory copy finish its current word and stop before the next?**

Near the end of vertical blank the CPU requests a five-word copy using the VDC’s direct memory access (DMA) engine. Each word selects one eight-pixel tile. The ROM writes the high byte of the length register at cycle 432 from raster row 262, the last count before row 0.

Raster counts and physical line numbers have different origins. In this 263-line frame the request for row 262 falls on line 23. The write lands on line 24, just before the picture begins on line 25. Only four words can begin before [display cancels the rest](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA#running-out-of-blank-time). The fourth must finish and the fifth must keep its old value.

| Columns | Before the copy | Source | Expected |
|---|---|---|---|
| 32–63, words 1–4 | Red | White | All four white |
| 64–71, word 5 | White | Red | Still white |

A red tile on the left suggests a missing word. A red tile at the right end suggests the copy ran one word too far. Check the start time as well as the stopping rule.

### 10. LAST PIXEL

**Can the next row's raster request arrive before the current row's last collision?**

The raster request for row 100 arrives while row 99 is still visible. The last pixel follows 54 master clocks later, or 18 fast CPU cycles. At x = 255 of row 99, sprite 0 touches another sprite behind the background. The first status read should see the raster request and clear it. The collision should then set its own flag before the second read, 22 cycles later.

| Cycles from the row 100 request | Raster bit | Collision bit | Masked status |
|---|---|---|---|
| 6 | 1 | 0 | `$04` |
| 28 | 0 | 1 | `$01` |

Either mismatch turns the bar at x = 152–191 red. If both bits appear together, check when the VDC reports the collision relative to the raster request. If the raster bit appears twice, check how the first read clears status.

## Finding a timed access

The VCE control value `$04` selects a 263-line frame. The VDC memory width register (MWR) uses `$0058` for a 64 × 64 tile map, sprite access mode 2 and video memory access mode 0. Transfer control (DCR) uses `$10` for automatic sprite table copies.

Before each timed region the CPU synchronizes to three raster interrupts four rows apart. Add 64 to a row number to get the raster compare register (RCR) value. The first CPU boundary after the request falls one to three master clocks later, depending on alignment.

One line takes 455 cycles, so cycle 473 of row 87 is already 18 cycles past the reference for row 88. Times include the extra video access cycle and mark the end of each access except the start of `TIA`.

| Check | Error bit | Interrupt rows | Access and cycle |
|---|---|---|---|
| 1 | `$10` | 213, 217, 221 | Sprite table address (DVSSR) high byte at 551 from row 223 |
| 2 | `$02` | 12, 16, 20 | BXR low at 81, high at 96 on rows 24–39 |
| 3 | `$20` | 77, 81, 85 | First status reads at 471, 473 and 473 from rows 86, 87 and 88. Second reads 110 cycles later |
| 4 | `$01` | 47, 51, 55 | `TIA` starts at 165 on rows 60–75 |
| 6 | `$08` | 112, 116, 120 | Second BYR low write at 91 on even rows 124–138 and 89 on even rows 140–154 |
| 7 and 8 | `$04` | 158, 162, 166 | Video memory data (VWR) high at 189. Palette low at 363 and 373, high at 410 on rows 168–183 |
| 9 | `$80` | 251, 255, 259 | Copy length (LENR) high at 432 from row 262 |
| 10 | `$40` | 91, 95, 99 | Status reads at 6 and 28 from row 100 |

After six pictures `$2209` reaches 2 and the ROM continues running. Byte `$220E` combines the error bits of regions that missed synchronization in the last frame. Zero means all eight regions synchronized. The two status comparisons and the visible shapes still need inspection.
