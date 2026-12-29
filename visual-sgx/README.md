# visual-sgx

The two VDCs and the VPC of the SuperGrafx should draw this still picture. **Red is always an error.** Check for missing shapes too. Leave the sprite limit on.

![The correct picture](reference.png)

Use the numbers to find each check below. Line 0 here is the top of the reference picture. Each VDC has its own row count. If several parts fail together, check [vpc](../vpc), [dual](../dual) and [geometry](../geometry) first.

## 1. CIRCLE

The windows cut a white circle from B at x = 168–215 on rows 10–57. A is red inside the circle and B is red outside it, so any window error shows red. The ROM rewrites both widths for each row.

Window 2 is the wide one on rows 10–33 and window 1 on rows 34–57, which tests both single-window rules. Just after sync the ROM moves the left edge to x = 32 and the right edge beyond the screen. The VPC must keep the widths it copied at sync for the whole line.

| What you see | What to look for |
|---|---|
| Large red areas beside the circle | The VPC must copy the widths at horizontal sync and keep them for the whole line. |
| A thin red edge | Check the last dot inside each window. The first pixel outside is W − 64. |
| Red inside the circle | Check the window origin and both single-window rules. The upper half uses window 2 alone and the lower half window 1 alone. |

[Window boundaries and line timing](https://github.com/drhelius/turbo-tests/wiki/Windows) · [Source](visual-sgx.asm)

## 2. BAR

The bar at x = 48–207 on rows 63–72 tests when the VPC copies the rules. Just before sync the ROM writes the rule that shows the white pixels of B. Just after sync it writes one that hides both VDCs in the same region.

If the VPC copies PR1 too late, it takes the new hide rule and sends `$000`, which is red. If it copies too early, it can keep the previous line’s hide rule. A is also red here. Check the source selection as well as the copy time.

[Window boundaries and line timing](https://github.com/drhelius/turbo-tests/wiki/Windows) · [Source](visual-sgx.asm)

## 3. PRIORITY GRID

The grid at x = 48–207 on rows 79–110 crosses the four priority modes with ten combinations of background, sprite and transparent pixels. The VDC that should win draws white and the other opaque one draws red, so all 40 rectangles should be white.

A red rectangle identifies one wrong priority case. Read the modes from top to bottom. In the table, a dash means transparent, BG means background and SP means sprite.

| Column | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| VDC A | – | – | BG | BG | BG | SP | SP | SP | BG | SP over BG |
| VDC B | BG | SP | – | BG | SP | – | BG | SP | SP behind BG | BG |
| MODE 0 | B | B | A | A | A | A | A | A | A | A |
| MODE 1 | B | B | A | A | **B** | A | A | A | A | A |
| MODE 2 | B | B | A | A | A | A | **B** | A | A | **B** |
| MODE 3 | B | B | A | A | A | A | A | A | A | A |

Each VDC chooses its own pixel first. In column 9, B hides its sprite behind its background. In MODE 1 that sprite cannot cover A. In column 10, A sends a sprite. In MODE 2 it loses to B's background. A's own background cannot come back.

[Combining two pictures](https://github.com/drhelius/turbo-tests/wiki/Priority) · [Source](visual-sgx.asm)

## 4. 24 RECTANGLES

The two VDCs share 24 white rectangles on rows 119–130, in groups of three from A, B and A. Each VDC has 64 free dots at 256 pixels. A uses sprite access mode 0 with 4 dots per cell and draws 16 cells.

B uses mode 2 with 8 dots per cell and draws 8. Each sprite table also holds red sprites after its limit, at x = 24–29 for A and in the gaps between rectangles for B. Red or missing rectangles show which VDC has the wrong limit.

| What you see | What to look for |
|---|---|
| Red between rectangles | B drew more than 8 cells. Check the time available for sprites. |
| Red between the number and the first rectangle | A drew more than 16 cells. |
| Missing rectangles | Check the access mode and the limit of each VDC separately. |

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [Source](visual-sgx.asm)

## 5. NARROW PICTURE

On rows 136–149 A keeps its 256-pixel display while B draws only 64 pixels, from x = 96 to 159. B supplies the white bar at x = 100–155. A draws a white frame on each side with a transparent hole at x = 72–87 and 168–183.

Both holes lie in the border of B and should show its dark blue entry `$100`. The case separates a wrong B display position from a wrong choice between two transparent pixels.

| What you see | What to look for |
|---|---|
| Red holes | When both pixels are transparent, the VPC chooses B. B sends `$100` in its border. A sends `$000` in the holes. |
| The center bar is missing or displaced | Check B's horizontal start and width. Each VDC takes its own values. |

[Horizontal timing and sync](https://github.com/drhelius/turbo-tests/wiki/Horizontal) · [Source](visual-sgx.asm)

## 6. TRIANGLE

Both VDCs switch to 512 pixels for the triangle on rows 156–165. The two windows cut it from B and move outward on each row. A is red inside the triangle and B is red outside it, so a wrong window origin leaves a red edge.

The reference shows each pair of dots as one pixel. A small horizontal shift of the whole band can come from the color pipeline or the way the picture is scaled.

| What you see | What to look for |
|---|---|
| Red beside the triangle | The windows count dots from sync. At 512 pixels the first pixel outside is W − 136. |
| The number is too wide or the next shapes are broken | Check the VPC’s dot count from sync and the moments when both VDCs take HDS and HDW. |

[Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) · [Source](visual-sgx.asm)

## 7. SECOND PICTURE

B starts a second picture inside the same frame. It draws 171 rows, then spends 3 lines in VCR, 1 in VSW and 3 in VDS, so its next row 0 falls on line 178. The background and sprite rows must both start again there with the same sprite table.

Eight white sprites behind the background should show through transparent holes on lines 182–189, from x = 50 to 173. Missing, red or displaced rectangles tell you which part of the restart failed.

| What you see | What to look for |
|---|---|
| No rectangles | When VCR ends before vertical sync, B starts VSW again. The border is dark blue until B draws again. |
| A red band or a red line above or below the rectangles | Check the length of each part and the first visible row. B must load BYR again at row 0. |
| Red rectangles | Check that the sprite row also starts at 0. A missing sprite exposes `$000` in its hole. An opaque red background can hide the sprite too. |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [Source](visual-sgx.asm)

## 8. THREE DISPLAYS IN ONE LINE

On lines 196–215 a 4-character HDW lets A fit three 32-pixel displays in each line, starting at x = 0, 112 and 224. Each display advances the background by one pixel row. The number, circle and triangle sit in the same map columns of successive rows, so a missing row step mixes the shapes.

Window 2 ends at x = 240, halfway through the third display, and B covers the red pixels of A after it. The VPC must keep counting from sync and ignore the extra displays.

| What you see | What to look for |
|---|---|
| Shapes mixed at the left or missing | If HSW ends before sync, start HDS again. |
| Broken shapes | Advance one background pixel row per display. |
| Red between shapes | A sends its border index `$100` in the gaps. |
| Red to the right of the triangle | Window 2 ends too late or its counter restarts. B must take over at x = 240. An early edge instead clips the triangle before x = 240. |

[Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [Source](visual-sgx.asm)

## The code

[art.py](art.py) builds the maps, sprites, row tables and [reference.png](reference.png). The reference uses the same RGB565 conversion as [visual](../visual).

The loop in [visual-sgx.asm](visual-sgx.asm) takes 455 fast CPU cycles per line. The two PR1 writes straddle horizontal sync. Their ends are six fast CPU cycles apart.

The ROM sets `$2209` to 2 after six runs and keeps drawing. A nonzero `$220E` means synchronization failed at least once. Check [CPU timing](../cpu) and [raster interrupts](../raster) before interpreting the shapes.
