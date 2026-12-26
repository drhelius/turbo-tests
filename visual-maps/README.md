# visual-maps

This visual test counts from 1 to 11 and starts again at 1. Each number stays for 60 frames, about one second. **Only the number should change. There should be no red.** The PC Engine and SuperGrafx should show the same picture.

![Two rings around the number, a triangle above, two bars below, a square on the left and a circle on the right](reference.png)

The four corners of the [map](../docs/huc6270.md#43-the-map) meet behind the number. The right edge wraps to the left through the triangle and the two bars. The bottom edge wraps to the top through the square and the circle. Both rings should be complete. The number is a sprite so you can still read it if the background is wrong.

| Number | MWR | SCREEN | Map in tiles | What to check |
|---|---|---|---|---|
| 1 | `$00` | 0 | 32 × 32 | One row of the map is exactly as wide as the picture. Wrap within the same row. |
| 2 | `$10` | 1 | 64 × 32 | The last 16 columns join the first 16. Skip the 32 columns in between. |
| 3 | `$20` | 2 | 128 × 32 | Each row now takes 128 words. Column 127 joins column 0. |
| 4 | `$30` | 3 | 128 × 32 | Use the same width as 3. |
| 5 | `$40` | 4 | 32 × 64 | Keep the width of 1. Row 63 now joins row 0. |
| 6 | `$50` | 5 | 64 × 64 | Use the width of 2 and the height of 5. |
| 7 | `$60` | 6 | 128 × 64 | The largest map spans 8192 words from `$0000` to `$1FFF`. |
| 8 | `$70` | 7 | 128 × 64 | Use the same size as 7. |
| 9 | `$03` | 0 | 32 × 32 | VRAM access mode 3, CM = 0. Read only planes 0 and 1. |
| 10 | `$83`, then `$03` | 0 | 32 × 32 | VRAM access mode 3, CM = 1 in the upper part and CM = 0 in the lower part. With CM = 1, read only planes 2 and 3 and keep them in bits 2 and 3. |
| 11 | `$10` | 1 | 64 × 32 | The same as 2, but the ROM also writes other values to MWR at moments when they should do nothing. |

## If the picture changes

**A jump halfway through a number.** The first 30 frames use BXR = 896 and BYR = 400. The next 30 start 128 pixels before the right edge and 112 before the bottom edge of that map. The two positions are the same after [wrapping](../docs/huc6270.md#71-position-in-the-map). For example, in 1 the second position is (128, 144). In 7 and 8 the register values stay the same.

**Red across part of the picture.** Each number has its own background palette. Old map entries and unused colors give red. Check the row width and the two wrap points at x = 128 and y = 112.

**Red only in 11.** The map sizes are correct, but the VDC takes the SCREEN field of [MWR](../docs/huc6270.md#32-mwr-use-of-the-memory) at the wrong moment. It takes it once per frame, when the vertical blank starts. In 11 the ROM writes a map height of 64 (`$50`) just after that moment, and `$10` again during the picture, in time for the next frame. The VDC should always use `$10`. An emulator that takes SCREEN at the first row uses the wrong height. The upper half is red for the first 30 frames, and the lower half for the next 30. The test MODE LIMIT of [vram](../vram) has the exact cycle for the VM field, which is taken at the same moment.

**Red in 9 or 10.** The [tile data](../docs/huc6270.md#42-tiles) stays the same throughout. Dark blue, white and cyan use color numbers 13, 6 and 11 with all four planes. With only the low pair they give 1, 2 and 3. With only the high pair they give 12, 4 and 8. Using all four planes or choosing the wrong pair turns the background red.

**Red only in the upper or lower part of 10.** The VDC takes CM in each row. The ROM sets it before the first row and clears it during the picture. Rows 0 to 63 need the high pair, rows 144 to 223 need the low pair, and rows 64 to 143 accept both. Taking CM only at the vertical blank makes the upper part red. Taking it only at the start of the picture makes the lower part red.

**The number stops.** Check [sprite table transfers](../docs/huc6270.md#102-the-sat-transfer) and [VRAM transfers](../docs/huc6270.md#103-the-vram-transfer). The ROM waits for both when it changes the map.

For automatic captures, wait for `$2209` to reach 2. The current number is at `$220C`. Compare the 256 × 224 picture with the reference, leaving out the 32 × 32 sprite at (112, 96) for numbers 2–11.
