# visual-sgx

The two VDCs and the VPC of the SuperGrafx should draw this still picture. **Red is always an error.** Check for missing shapes too. Leave the sprite limit on.

![The correct picture](reference.png)

Use the numbers to find each check below. Count rows from 0 at the top of the picture. If several parts fail together, check [vpc](../vpc), [dual](../dual) and [geometry](../geometry) first.

**1 – CIRCLE**. The VPC shows B between the ends of the windows and A on both sides. The widths change on every row. In the upper half of the circle window 2 is the wide one, and in the lower half window 1 is. After sync the ROM moves the left edge to x = 32 and the right edge beyond the screen.

| What you see | What to look for |
|---|---|
| Large red areas beside the circle | The VPC must [copy the widths at horizontal sync](../docs/huc6202.md#7-changes-in-the-middle-of-the-picture) and keep them for the whole line. |
| A thin red edge | Check the last dot inside each window. The [first pixel outside](../docs/huc6202.md#52-where-a-window-ends) is W − 64. |
| Red inside the circle | Check the window origin and the [rules](../docs/huc6202.md#31-the-rules): window 2 only for the upper half, window 1 only for the lower half. |

**2 – BAR**. The ROM writes the rule that shows B just before sync. Just after sync it hides both VDCs in the bar. If the bar is red, check when the VPC [copies the rules](../docs/huc6202.md#7-changes-in-the-middle-of-the-picture). With neither VDC enabled, the VPC sends index `$000`, which is red here.

**3 – PRIORITY GRID**. All 40 rectangles should be white. A red rectangle shows which [priority case](../docs/huc6202.md#63-all-the-cases) failed. Read the modes from top to bottom. A dash means transparent, BG means background and SP means sprite.

| Column | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| VDC A | – | – | BG | BG | BG | SP | SP | SP | BG | SP over BG |
| VDC B | BG | SP | – | BG | SP | – | BG | SP | SP behind BG | BG |
| MODE 0 | B | B | A | A | A | A | A | A | A | A |
| MODE 1 | B | B | A | A | **B** | A | A | A | A | A |
| MODE 2 | B | B | A | A | A | A | **B** | A | A | **B** |
| MODE 3 | B | B | A | A | A | A | A | A | A | A |

Each VDC [chooses its own pixel first](../docs/huc6202.md#62-when-both-are-visible). In column 9, B hides its sprite behind its background. In MODE 1 that sprite cannot cover A. In column 10, A sends a sprite. In MODE 2 it loses to B's background. A's own background cannot come back.

**4 – 24 RECTANGLES**. Each group of three comes from A, B, A. At 256 pixels each VDC has 64 free dots. A uses 4 dots per cell in mode 0. B uses 8 in mode 2.

| What you see | What to look for |
|---|---|
| Red between rectangles | B drew more than 8 cells. Check the [time available for sprites](../docs/huc6270.md#82-too-many-sprites). |
| Red between the number and the first rectangle | A drew more than 16 cells. |
| Missing rectangles | Check the access mode and the limit of [each VDC separately](../docs/huc6202.md#2-two-display-controllers). |

**5 – NARROW PICTURE**. B draws only 64 pixels, from x = 96 to 159. The two holes in A should show the dark blue border of B.

| What you see | What to look for |
|---|---|
| Red holes | When both pixels are transparent, the VPC [chooses B](../docs/huc6202.md#63-all-the-cases). B sends `$100` in its border. A sends `$000` in the holes. |
| The center bar is missing or displaced | Check B's [horizontal start and width](../docs/huc6270.md#51-the-four-parts-of-a-line). Each VDC takes its own values. |

**6 – TRIANGLE**. Both VDCs use 512 pixels on these rows. The reference shows each pair of dots as one pixel. A small horizontal shift of the whole band can come from the [color pipeline](../docs/huc6260.md#6-the-color-pipeline) or the way the picture is scaled.

| What you see | What to look for |
|---|---|
| Red beside the triangle | The windows [count dots from sync](../docs/huc6202.md#52-where-a-window-ends). At 512 pixels the first pixel outside is W − 136. |
| The number is too wide or the next shapes are broken | Check the [SuperGrafx dot counter](../docs/huc6260.md#35-changing-the-dot-clock) and the moments when both VDCs take HDS and HDW. |

**7 – SECOND PICTURE**. B draws 171 rows. Then it spends 3 lines in VCR, 1 in VSW and 3 in VDS. Its next row 0 is on line 178. The same sprite table is still in use. Eight white sprites behind the background should show through eight transparent holes.

| What you see | What to look for |
|---|---|
| No rectangles | When VCR ends before vertical sync, B [starts VSW again](../docs/huc6270.md#61-the-four-parts-of-a-frame). The border is dark blue until B draws again. |
| A red band or a red line above or below the rectangles | Check the length of each part and the [first visible row](../docs/huc6270.md#62-the-rows-come-one-line-later). B must load BYR again at row 0. |
| Red rectangles | Check that the sprite row also starts at 0. A missing sprite exposes `$000` in its hole. An opaque red background can hide the sprite too. |

**8 – THREE DISPLAYS IN ONE LINE**. On lines 196–215, A draws three rows of 32 pixels each. The number, circle and triangle use the same map columns in successive rows. They start in display areas at x = 0, 112 and 224.

| What you see | What to look for |
|---|---|
| Shapes mixed at the left or missing | If HSW ends before sync, [start HDS again](../docs/huc6270.md#55-lines-that-do-not-fit). |
| Broken shapes | Advance the map row for each display. |
| Red between shapes | A sends its border index `$100` in the gaps. |
| Red to the right of the triangle | Window 2 ends before x = 240. Only [horizontal sync resets the VPC counter](../docs/huc6202.md#53-details). The last 16 pixels should come from B. |

## The code

[art.py](art.py) builds the maps, sprites, row tables and [reference.png](reference.png). The reference uses the same RGB565 conversion as [visual](../visual). The loop in [visual-sgx.asm](visual-sgx.asm) takes 455 fast CPU cycles per line. The two writes to PR1 end 6–8 master clocks before sync and 10–12 after it.

The ROM sets `$2209` to 2 after six runs and keeps drawing. A nonzero `$220E` means synchronization failed at least once. Check [CPU timing](../cpu) and [raster interrupts](../raster) before interpreting the shapes.
