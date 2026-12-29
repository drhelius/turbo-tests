# visual-sgx.sgx — How the SuperGrafx combines two pictures

The SuperGrafx has two video display controllers (VDCs), A and B. Each draws its own background and sprites. The video priority controller (VPC) chooses between their pixels.

The ROM gives the two chips different versions of the same shapes so that a mistake in the choice shows up in color. Inside the circle, for example, B draws white and A draws red. Just outside the circle, A draws dark blue and B draws red.

Run in SuperGrafx mode with the hardware sprite limit enabled. If startup cannot find separate RAM banks, the screen says `THIS ROM NEEDS A SUPERGRAFX`. Compare the stable picture with the reference below. **Red always indicates an error.** Also look for missing shapes, broken edges and changes from frame to frame. There is no automatic pass score.

![The correct picture](reference.png)

The cyan numbers identify the eight checks. Coordinates start at (0, 0) in the upper left of this 256 × 224 reference. A line is a position in the reference. A row is a position within one controller's picture. They can differ near the bottom of the screen.

A raster interrupt signals the approach of a chosen row. The ROM uses A’s raster interrupts to start a loop that changes the video settings once per line. Each line takes 455 fast CPU cycles of three master clocks each.

If several bands fail together, check CPU instruction timing and A's raster interrupts first. In a debugger, `$2209` becomes 2 after six runs and the ROM continues drawing. A nonzero `$220E` means synchronization failed at least once. The run count alone cannot tell you whether the timing was good.

If several bands are wrong, check `vpc.sgx` for register access, `dual.sgx` for the two controllers working together and `geometry.pce` for the timing of the display intervals.

## Choosing a source for part of a line

A window starts at horizontal sync, the signal that marks the start of a line. The VPC counts dots from there. For a width W, dot W is still inside and dot W + 1 is outside. [Two windows](https://github.com/drhelius/turbo-tests/wiki/Windows#finding-the-edge) let the ROM select one source while the pixel is inside both, another between the edges and a third outside both.

The middle rule depends on **which** window still contains the pixel. The VPC takes a copy of the edges and rules at the start of each line. Later writes should leave that line alone.

### 1. CIRCLE

**Do both window edges stay fixed for the entire line?**

The ROM moves the edges on every line from 10 through 57 to cut a white circle from B, spanning x = 168–215 at its widest. A supplies the rest of the line. Window 2 is wider on lines 10–33, so its rule alone selects B between the edges. On lines 34–57 window 1 is wider and its rule must do the same.

With this horizontal start, pixel 0 leaves the VDC at dot 65 from sync. Subtract those 65 dots from the first dot outside. Its screen coordinate is `x = W + 1 − 65 = W − 64`. An edge at 168 therefore needs W = 232.

Just after sync the ROM changes the two edges to x = 32 and beyond the right side of the screen. A VPC that uses these new values immediately will expose large areas of B's red background.

| What you see | What to check |
|---|---|
| Large red areas beside the circle | Whether the VPC keeps the widths sampled at sync through the entire line |
| A thin red outline | The window origin and whether the pixel at W − 64 is already outside |
| Red inside just one half | The rule for pixels inside only window 2 in the upper half or only window 1 in the lower half |
| Red inside both halves | The source chosen between the edges and the alignment of the two pictures |

### 2. BAR

**Which priority rule is in force at horizontal sync?**

For lines 63–72 the window edges stay at x = 48 and 208. The ROM writes the first priority byte (`PR1`) twice around horizontal sync. The first write selects B’s white bar. The second hides both controllers inside the bar. A correct line is white from x = 48 through 207.

In this setup the reference raster request comes 135 master clocks before sync. The CPU reference is the first fast cycle boundary after A’s request, one to three clocks later.

The first store ends 42 fast cycles after that boundary. That places the write `135 − 3 × 42 − (1 to 3)`, or 6–8 clocks, before sync. The second store takes six cycles, so it ends 18 clocks later, 10–12 clocks after sync.

With both chips hidden the VPC sends palette index `$000`, which the ROM colors red. Sampling too late can take that rule, and sampling too early can retain the previous line's late rule. A is red there too. A red bar alone cannot distinguish these errors. Check the selected source as well as the timing of the two writes.

## Combining backgrounds, sprites and borders

The next bands let both controllers contribute in the same region. Before the VPC makes a choice, each VDC has already chosen a pixel from its own background and sprites. The VPC can use that pixel's source and transparency, but it cannot retrieve a layer the VDC has already hidden.

### 3. PRIORITY GRID

**Which pixel wins for each combination of layers?**

The grid has 40 rectangles spanning x = 48–207 on lines 79–110. The four rows use [priority modes](https://github.com/drhelius/turbo-tests/wiki/Priority#complete-priority-grid) 0 through 3 from top to bottom. Each column supplies a different pair of pixels. The intended winner is white and any opaque alternative is red.

Selecting a transparent input by mistake can also show red because palette entry `$000` is red. Look for **four rows of ten white rectangles**. For a wrong rectangle, count columns from the left and read the expected winning controller below.

A dash means transparent, BG means background and SP means sprite. In modes 0 and 3, A wins unless it is transparent. Mode 1 also lets a B sprite cover A's background in column 5. Mode 2 also lets B's background cover an A sprite in columns 7 and 10.

| Column | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 | 10 |
|---|---|---|---|---|---|---|---|---|---|---|
| VDC A | – | – | BG | BG | BG | SP | SP | SP | BG | SP over BG |
| VDC B | BG | SP | – | BG | SP | – | BG | SP | SP behind BG | BG |
| Mode 0 | B | B | A | A | A | A | A | A | A | A |
| Mode 1 | B | B | A | A | **B** | A | A | A | A | A |
| Mode 2 | B | B | A | A | A | A | **B** | A | A | **B** |
| Mode 3 | B | B | A | A | A | A | A | A | A | A |

Column 9 gives B a sprite behind its own opaque background. Even in mode 1, the VPC receives a background pixel from B, so A wins. In column 10, A's sprite has already covered A's background. When B beats that sprite in mode 2, A's background cannot reappear. A failure confined to these columns points to the order in which the layers are combined.

### 4. 24 RECTANGLES

**Can A and B draw different numbers of sprites on the same line?**

On lines 119–130 the ROM arranges eight groups of three white rectangles. A draws the first and third in each group and B draws the middle one. Each sprite uses a 16-pixel cell even though only six pixels across it are white. With this 256-pixel display, each chip has 64 dot periods available to fetch sprite data.

A uses sprite access mode 0, taking four dots per cell, so 16 cells fit. B uses mode 2, taking eight dots per cell, so eight fit. The ROM puts red sprites after each chip's expected limit. All 24 white rectangles should appear with dark gaps between them.

| What you see | What to check |
|---|---|
| Red between rectangles | B fetched beyond its eight white cells. Check its sprite access mode and available fetch time. |
| Red at x = 24–29 between the number and the first rectangle | A drew its seventeenth cell. Check the hardware limit. |
| Missing rectangles | Use the A, B, A order to identify which controller lost cells. Check for a shared limit across both chips. |

### 5. NARROW PICTURE

**Which color appears when A is transparent and B is outside its display?**

On lines 136–149 A still draws 256 pixels. B starts later and draws just 64, from x = 96 to 159. Its white center bar runs from x = 100 to 155. A supplies the two white frames, with holes at x = 72–87 and 168–183 on lines 139–146.

In each hole A sends a transparent background pixel with palette index `$000`. B sends a transparent border pixel with index `$100`. When A is transparent the VPC chooses B, even when B is transparent too. The holes should therefore be dark blue.

| What you see | What to check |
|---|---|
| Red holes with the center bar in place | Whether B sends `$100` in its border and the VPC keeps B's index when both pixels are transparent |
| Missing or displaced center bar | B's own horizontal start and width. A shifted display can also put the wrong pixels in the holes. |

## Changing the dot clock and restarting a display

The last three checks separate the VPC's position in a line from the row and column counters inside the controllers. A faster dot clock changes how many dots fit in a line. A short display can also finish and start again before the next external sync.

### 6. TRIANGLE

**Do the windows count the faster dots from horizontal sync?**

Both controllers switch to a 512-pixel display. On lines 156–165 the windows move apart to reveal an expanding white triangle from B. A is red inside the triangle and B is red outside. The reference represents every two fast dots as one pixel. For this horizontal start, pixel 0 is dot 137 from sync. The first pixel outside is x = W − 136 in the 512-pixel picture.

The video color encoder (VCE) provides the dot clock. On SuperGrafx the [dot counter can restart](https://github.com/drhelius/turbo-tests/wiki/Dot-clock#supergrafx) when the CPU writes its control register, even if the speed stays the same. The VPC keeps counting the dots it receives until horizontal sync. If the number 6 is stretched or the next band is damaged, check both counters.

For example, the top line covers reference pixels 126–129. In the 512-pixel picture the edges are at x = 252 and x = 260. Add 137 to get dots 389 and 397 from sync. Each width is the last dot inside its window, so the ROM writes 388 and 396. Each new line moves the edges outward by 16 dots per side.

| What you see | What to check |
|---|---|
| Red along the sloping edges | The number of dots counted since sync and the origin of the 512-pixel display |
| The whole band shifts slightly, with clean edges | Check scaling and the delay from a pixel to its displayed color before changing the window calculation. |
| A stretched number 6 or damage to the next band | When the dot clock changes and when each VDC takes its horizontal start (`HDS`) and width (`HDW`) settings |

### 7. SECOND PICTURE

**Can B restart both its background and its sprites before the next frame?**

B's first picture lasts 171 rows. Its programmed sequence then spends three lines after the display (`VCR`), one in its vertical sync interval (`VSW`) and three waiting for the next display (`VDS`). That puts B's next row 0 on line 178. The ROM gives this second picture 46 rows. A continues drawing its original picture.

B reuses the same sprite table. Eight white sprites sit behind its background and show through holes in background rows 4–11. The result should be eight white rectangles on lines 182–189, spanning x = 50–173. The background and sprite row counters both have to restart for the holes and sprites to coincide.

| What you see | What to check |
|---|---|
| No rectangles, just dark blue | Whether B begins another vertical sequence after `VCR` expires. B's border stays dark blue while it is idle. |
| A red band or red line above or below the rectangles | Check the length of each interval and the reload of the vertical background scroll register (`BYR`) at row 0. |
| Red in place of white rectangles | A missing or displaced sprite exposes red `$000` in a hole. A misplaced opaque red background can also cover a sprite. |

### 8. THREE DISPLAYS IN ONE LINE

**Can A start a new display without restarting the VPC's window count?**

On lines 196–215 the ROM shortens A's display to four eight-pixel characters. [Three 32-pixel displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines#short-lines) fit in one line, beginning at x = 0, 112 and 224. The controller repeats its four horizontal intervals before the next external sync.

The VDC counts three characters of sync delay (HSW), three before display (HDS), four of display (HDW) and four after it (HDE). That makes `(3 + 3 + 4 + 4) × 8 = 112` dots. A advances its background by one pixel row for each display. The number 8, circle and triangle occupy the same map columns on three successive rows, so each appears at a different horizontal position.

Window 2 ends at x = 240, halfway through the third display. A draws red in its right half. The VPC must keep counting from horizontal sync and switch to B's dark blue at x = 240, even though A has already restarted twice.

| What you see | What to check |
|---|---|
| Shapes mixed at the left or missing | When A finishes its horizontal sync width (`HSW`) before external sync, it should begin another horizontal start interval (`HDS`). |
| Broken or interleaved shapes | A must advance one background pixel row per display, three per line in this band. |
| Red between shapes | A's border should supply the dark blue palette entry `$100` in the gaps. |
| Red to the right of the triangle | Window 2 may end too late or restart with A. Check that the VPC switches to B at x = 240. |
| Triangle clipped on the right | Check for a switch to B before x = 240. |

## How the reference is built

`art.py` generates the two background maps, sprite tables and per-line register values. It also draws `reference.png` from the intended shapes using the RGB565 color conversion. The ROM uses the two controllers and the line loop in `visual-sgx.asm` to produce the picture.
