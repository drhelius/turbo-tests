# visual-maps — How the background wraps and changes color

The PC Engine draws a window onto a larger grid of 8 × 8 pixel tiles. The [background map](https://github.com/drhelius/turbo-tests/wiki/Tiles#from-screen-to-map) selects a tile for each position. What happens when the window crosses the right edge of that grid? The video display controller (VDC) must go back to the first column of the **same row**.

Reading the next word in video memory would take it to the row below. This ROM puts both edges of the map in the middle of the picture so even a one-tile error breaks a familiar shape.

![Two rings around the number, a triangle above, two bars below, a square on the left and a circle on the right](reference.png)

**Only the number should change.** On both PC Engine and SuperGrafx, watch a full count from 1 to 11. Each number lasts 60 frames, about a second. The number itself is a sprite. The rings and the four white corner marks belong to the background. Look for an unbroken triangle and two straight bars across x = 128, and a complete square and circle across y = 112. Count from (0, 0) at the top left of the 256 × 224 picture.

The ROM gives each state its own background palette and sets unused colors and old palettes to red. Red can expose an old map entry or a wrong color number. A wrong address can also point to a valid tile, so compare the shapes even when the colors look right.

## Two views of the same four corners

Bits 4 and 5 of the memory width register (MWR) select the [map width](https://github.com/drhelius/turbo-tests/wiki/Tiles#map-size). Codes 0, 1, 2 and 3 give 32, 64, 128 and 128 tiles per row. Bit 6 selects 32 rows when clear and 64 when set.

The horizontal and vertical scroll registers (BXR and BYR) give the starting pixel. At the start of each state the ROM writes (896, 400) for frames 1–30. For frames 31–60 it rewrites just the high bytes to put the starting pixel inside the map.

The last column of the table gives that position. In states 7 and 8 both coordinates already fit. A jump halfway through a number is a clue about which coordinate failed to wrap.

For example, state 1 has 256 pixels in each direction. Subtracting three map widths from 896 leaves 128. Subtracting one map height from 400 leaves 144. Starting at (128, 144) leaves 128 pixels to the right edge and 112 to the bottom. The four corners meet under the number in both halves of the test.

The first eight states exercise the map sizes. States 9 and 10 also change which color bits the VDC reads. In the MWR values `$03` and `$83`, the low two bits select access mode 3. Bit 7 (CM) chooses the lower or upper pair of color bits. State 11 changes the size setting temporarily to check when the VDC takes it.

| State | MWR values written for the picture | Map in tiles | Frames 1–30 | Frames 31–60 |
|---|---|---|---|---|
| 1 | `$00` | 32 × 32 | (896, 400) | (128, 144) |
| 2 | `$10` | 64 × 32 | (896, 400) | (384, 144) |
| 3 | `$20` | 128 × 32 | (896, 400) | (896, 144) |
| 4 | `$30` | 128 × 32 | (896, 400) | (896, 144) |
| 5 | `$40` | 32 × 64 | (896, 400) | (128, 400) |
| 6 | `$50` | 64 × 64 | (896, 400) | (384, 400) |
| 7 | `$60` | 128 × 64 | (896, 400) | (896, 400) |
| 8 | `$70` | 128 × 64 | (896, 400) | (896, 400) |
| 9 | `$03` | 32 × 32 | (896, 400) | (128, 144) |
| 10 | `$83` then `$03` | 32 × 32 | (896, 400) | (128, 144) |
| 11 | Temporary `$50` then `$10` | 64 × 32 | (896, 400) | (384, 144) |

## Crossing the right edge

The first four maps are 32 tiles high. Each row on screen uses the last 16 columns of the map followed by its first 16. The distance in memory between successive map rows changes with the width.

### 1. 32 × 32

**Does column 0 follow column 31 on the same row?**

The whole width of the map fits on screen, split into columns 16–31 on the left and 0–15 on the right. Follow the two bars across the join. If the VDC simply increments the address past column 31, the right half comes from one tile row farther down and appears eight pixels too high.

### 2. 64 × 32

**Can the display skip the middle 32 columns of a wide map?**

Both starting positions select column 48. Columns 48–63 must join columns 0–15, leaving 16–47 out of view. If the bars joined in state 1 but break here, check that each new map row begins 64 words after the last and that the column counter wraps at 64.

### 3. 128 × 32

**Does the VDC use the full seven-bit column number?**

At x = 896 the window starts at column 112. A six-bit counter would start at 48 and fetch the wrong left half. The right half should follow column 127 with column 0.

Only BYR changes at frame 31. If the picture jumps then, check why y = 400 and y = 144 select different rows of a 256-pixel-high map.

### 4. 128 × 32 alternate code

**Do both encodings of the largest width give the same result?**

The ROM changes the width field from 2 to 3 and lays out the same 128-word rows. The join must still run from column 127 to 0, and the change in BYR must still be invisible. A difference from state 3 singles out the alternate width code for inspection.

## Crossing the bottom edge

Adding 32 tile rows doubles the map height to 512 pixels. Now y = 400 selects tile row 50 directly. The top half of the picture uses rows 50–63 and the bottom half uses 0–13. Check the rings and the two shapes that straddle the horizontal join.

### 5. 32 × 64

**Does the height bit expose rows 32–63?**

With the narrowest row width restored, the VDC must advance from row 63 to row 0 through the middle of the square and circle. Ignoring the height bit substitutes rows 18–31 for rows 50–63. If the picture changes halfway through, check the horizontal scroll instead. Only BXR changes, from 896 to 128.

### 6. 64 × 64

**Can both coordinates wrap independently on a 512 × 512 pixel map?**

Column 63 must lead to 0 on each row, and row 63 must lead to 0 at the same column. The midpoint change subtracts exactly one map width from x. If states 2 and 5 passed, check how the address combines six column bits with six row bits. A carry from one field into the other can spoil just one quadrant of a ring.

### 7. 128 × 64

**Can the VDC reach both ends of the largest map?**

The map occupies 8,192 video memory words, `$0000` through `$1FFF`. Just above and left of the center the VDC reaches the final entry, (127, 63). Just below and right it reaches (0, 0). The number covers that exact crossing, so follow the rings outward and check all four corner marks for missing or duplicated tiles.

Neither coordinate changes at the midpoint. This state checks the address range even if a missing address bit happens to select another correctly colored tile.

### 8. 128 × 64 alternate code

**Does width code 3 still work with the height bit set?**

The ROM repeats the largest map with width code 3. As in state 7, both halves use (896, 400), and the joins are 127 to 0 and 63 to 0. If states 4 and 7 work but this one differs, inspect how the width decoder handles code 3 together with the extra row bit.

## Changing which bits the VDC uses

Each tile stores four bits per pixel in separate layers of bits called planes. The bits form a color number within a palette. In [background access mode 3](https://github.com/drhelius/turbo-tests/wiki/Tiles#two-planes-in-access-mode-3) the VDC uses just two planes. Bit 7 of MWR, called CM, selects the pair. The ROM keeps the tile data fixed and puts the intended colors at different palette positions.

| Color | All four planes, states 1–8 and 11 | Low pair, planes 0 and 1 | High pair, planes 2 and 3 |
|---|---|---|---|
| Dark blue | 13 | 1 | 12 |
| White | 6 | 2 | 4 |
| Cyan | 11 | 3 | 8 |

### 9. Low planes

**Does mode 3 discard the high pair when CM is clear?**

State 9 repeats the scroll and map size of state 1 with mode 3 selected. For instance, the white ring uses color 6 in the tile. Keeping only bits 0 and 1 gives 2, the white entry in this palette. Entry 6 is red here. If state 1 worked but this picture turns red, check for a four-plane fetch or selection of the high pair.

### 10. Switching plane pairs

**Can the selected pair change partway down the picture?**

The ROM starts each picture with CM set, then clears it while the beam crosses a band where either pair works. The high bits keep their original positions. For example, the white ring must use entry 4 above the band and entry 2 below it. A single selection for the whole frame cannot draw both correctly.

| Picture rows | Palette entries for dark blue, white and cyan | What to check if red appears |
|---|---|---|
| 0–63 | 12, 4, 8 | The upper pair must be active at the top. Check for the previous frame's low pair. |
| 64–143 | 12, 4, 8 or 1, 2, 3 | Both pairs work here. Check for all four planes or a wrong map entry. |
| 144–223 | 1, 2, 3 | The lower pair must be active by this point. Check for a selection held all frame. |

The wide middle band allows the change to fall on different rows. A correct picture establishes that the selection can change within a frame. It does not locate the exact sampling cycle.

### 11. Changing SCREEN

**Does a temporary change to the map size during vertical blank affect the coming picture?**

The three size bits together form the SCREEN field. The VDC [takes these bits](https://github.com/drhelius/turbo-tests/wiki/Latches#mwr) at the start of vertical blank for use throughout the next picture. The ROM leaves `$10` for 64 × 32 in place until the blank flag appears. Only then does it write `$50` for 64 × 64. The ROM restores `$10` during display, in time for the next sample. Both halves must look like state 2.

Taking the size at the first visible row can produce a distinctive reversal. In frames 1–30, y = 400 would start at row 50 and expose unused rows above the number. In frames 31–60, y = 144 would start at row 18 and continue into unused row 32 below the number. Red can move from the top half to the bottom even though the number stays at 11.

MODE LIMIT in `vram.pce` checks the related access mode bits at the start of blanking. If both tests fail, check when the VDC loads the frame settings from MWR. If only state 11 fails, look at the map size bits and the row stride.

## Following the count in a debugger

If the number stops, check the completion flags for the sprite table transfer and the video memory copies. The ROM waits for both when it changes maps. If only the number is wrong, inspect the sprite independently of the background.

For captures, wait until `$2209` reaches 2. The state number at `$220C` changes before the ROM finishes setting up the picture. Use a complete frame after that change and another after the midpoint. Compare the 256 × 224 image with the reference, excluding the 32 × 32 sprite at (112, 96) for states 2–11.
