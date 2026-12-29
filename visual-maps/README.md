# visual-maps

This visual test counts from 1 to 11 and starts again at 1. Each number stays for 60 frames, about one second. **Only the number should change. There should be no red.** The PC Engine and SuperGrafx should show the same picture.

![Two rings around the number, a triangle above, two bars below, a square on the left and a circle on the right](reference.png)

The four corners of the map meet behind the number. The right edge wraps to the left through the triangle and the two bars. The bottom edge wraps to the top through the square and the circle. Both rings should be complete. The number is a sprite so you can still read it if the background is wrong.

## The eleven states

For the first 30 frames the ROM sets BXR and BYR to (896, 400). For the next 30 it uses the position in the table. Both positions must wrap to the same point in the map. A change at the midpoint isolates the scroll inputs that changed.

| State | MWR | Map in tiles | Second position | What must join |
|---:|---|---|---|---|
| 1 | `$00` | 32 × 32 | (128, 144) | Column 31 to 0 within the same row |
| 2 | `$10` | 64 × 32 | (384, 144) | Column 63 to 0, skipping the middle 32 columns |
| 3 | `$20` | 128 × 32 | (896, 144) | Column 127 to 0. Only BYR changes |
| 4 | `$30` | 128 × 32 | (896, 144) | Same as 3 with the other 128-column code |
| 5 | `$40` | 32 × 64 | (128, 400) | Row 63 to 0. Only BXR changes |
| 6 | `$50` | 64 × 64 | (384, 400) | Column 63 to 0 and row 63 to 0 |
| 7 | `$60` | 128 × 64 | (896, 400) | Column 127 to 0 and row 63 to 0 |
| 8 | `$70` | 128 × 64 | (896, 400) | Same as 7 with the other 128-column code |
| 9 | `$03` | 32 × 32 | (128, 144) | Same as 1 using only planes 0 and 1 |
| 10 | `$83` then `$03` | 32 × 32 | (128, 144) | The two plane pairs draw the same rings |
| 11 | `$10` with a temporary `$50` | 64 × 32 | (384, 144) | Same as 2 despite the extra MWR writes |

### 1. 32 × 32

The screen is exactly one map row wide. If the right half comes from the next row, the fetch continued through the end of the row instead of wrapping at x = 128. The right half shifts up by eight pixels.

### 2. 64 × 32

The left half uses columns 48–63 and the right half uses 0–15. If state 1 passes, check for a 32-word stride or an early wrap.

### 3. 128 × 32

A 64-column wrap fetches columns 48–63 instead of 112–127. A midpoint jump here points to vertical wrapping because BXR never changes.

### 4. 128 × 32 alternate code

The layout matches state 3. A difference isolates the decoding of width field 3, which also selects 128 columns.

### 5. 32 × 64

The top half uses rows 50–63. Ignoring the height bit selects rows 18–31 instead. A midpoint jump points to horizontal wrapping because BYR stays at 400.

### 6. 64 × 64

This combines the width of state 2 and the height of state 5. If both passed separately, check the combined row stride and address mask.

### 7. 128 × 64

All 8192 map words fit between `$0000` and `$1FFF`. Neither scroll coordinate changes. Check for duplicated columns or missing details even if no red appears. An address bit stuck low can select another valid tile.

### 8. 128 × 64 alternate code

Compare with state 7. Both use the largest map, but the MWR width field changes from 2 to 3. A failure only here isolates that combination with the height bit set.

### 9. Low planes

Mode 3 with CM clear reads planes 0 and 1. The palette makes the low two bits produce the reference colors. Fetching the full four-bit color can turn the background red.

### 10. Switching plane pairs

Rows 0–63 need planes 2 and 3 in their original bit positions. Rows 144–223 need planes 0 and 1. The ROM changes CM in the middle band, where either pair works.

A red top can mean the low pair remained selected or the VDC sampled CM only at blanking. A red bottom can mean the high pair stayed selected. Check the CM sample on each row.

### 11. Changing SCREEN

During blanking, after the VDC has sampled SCREEN, the ROM writes `$50` to select 64 rows. During display it restores `$10` before the next sample. The picture should always use 32 rows.

Sampling at the first picture row instead can turn the top half red for 30 frames and the bottom half red for the next 30. [MODE LIMIT](../vram/README.md#18-mode-limit) brackets the corresponding VM deadline.

[Map and plane selection](https://github.com/drhelius/turbo-tests/wiki/Tiles) · [Register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [Map generator](art.py) · [Frame loop](visual-maps.asm)

## If the picture changes

**Red across part of the picture.** Each number has its own background palette. Old map entries and unused colors give red. Check the row width and the two wrap points at x = 128 and y = 112.

**Red in 9 or 10.** The tile data stays the same throughout. Dark blue, white and cyan use color numbers 13, 6 and 11 with all four planes. With only the low pair they give 1, 2 and 3. With only the high pair they give 12, 4 and 8. Using all four planes or choosing the wrong pair turns the background red.

**The number stops.** Check sprite table transfers and VRAM transfers. The ROM waits for both when it changes the map.

For automatic captures, wait for `$2209` to reach 2. The current number is at `$220C`. It changes before the ROM finishes setting up the new picture. Capture the next complete frame after the number changes. Compare the 256 × 224 picture with the reference, leaving out the 32 × 32 sprite at (112, 96) for numbers 2–11.
