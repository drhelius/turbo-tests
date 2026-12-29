# sprites — Finding sprite pixels with the collision flag

A sprite can look right and still cause a game to miss a hit. The PC Engine's video display controller (VDC) reports when an opaque pixel of sprite 0 meets an opaque pixel of another sprite.

It also reports [overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites#cells-that-fit-in-a-row) when more sprite data is needed than it can fetch for one row. The ROM uses collision to locate a known pixel. If that pixel disappears from a crowded row, overflow can tell us why.

For example, put a single opaque pixel at (1, 2) inside sprite 0. Put the only opaque pixel of sprite 1 at that exact spot, then move it one pixel right. Both sprite rectangles overlap in either position.

The collision bit should change from 1 to 0. Once that works, the same method can locate a mark in a flipped sprite or tell whether the last half of a wide sprite made it onto a busy row.

**Read the test name first, then use `#` to find the first failed check within that test.** `GOT` is the observed value and `EXP` is the expected value. In a group of checks, read the results in the order of the listed positions or settings. The usual flag check loads the sprite table, reads status to clear old events, waits about one frame, then reads status again and keeps just these two bits.

| Value | Events recorded |
|---|---|
| `$00` | Neither event |
| `$01` | Collision with sprite 0 |
| `$02` | Sprite overflow |
| `$03` | Both events |

Keep the hardware sprite limit enabled. The ordinary picture is 256 × 224 pixels in a 262-line frame. Coordinates start at (0, 0) in the upper left. The timing tests also use other widths and report decimal CPU cycles.

## What counts as a collision

Establish the collision rules before using the bit to diagnose a missing pixel. The first three tests separate pixel transparency, sprite table order and the controls that enable the detector.

### 1. COLLISION

**Do the opaque pixels themselves have to meet?**

Sprites 0 and 1 start with one opaque pixel each at (64, 64). The ROM moves the second by one pixel along each axis in turn, then puts a transparent pattern at the original position. A hit after either shift suggests a comparison of rectangles or a misplaced pixel. A hit with the empty pattern suggests a transparency error.

Finally both marks coincide again, with both sprites set behind the background. The priority bit controls which color reaches the screen. The two opaque sprite pixels should still register a contact.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1 | Coincident opaque pixels | `$01` |
| 2–3 | Move the second pixel one step right, then one step down from the original position | `$00` each |
| 4 | Replace the second cell with a transparent cell | `$00` |
| 5 | Put both pixels back and give both sprites low background priority | `$01` |

### 2. SPRITE ZERO

**Can two ordinary sprites set the flag without sprite 0?**

Entries 1 and 63 of the 64-entry sprite attribute table share a pixel at (48, 64). Entry 0 is off the row, so the flag must stay clear. The ROM moves sprite 1 away and puts sprite 0 in its place. The same contact now counts.

A hit in the first check suggests that any pair can set the flag. If only the second check fails, verify that the search includes the last table entry.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1 | Sprites 1 and 63 touch, sprite 0 is absent | `$00` |
| 2 | Move sprite 1 away and put sprite 0 over sprite 63 | `$01` |

### 3. ENABLE

**Which control bits must be on for a contact to reach status?**

The two marks stay together at (64, 64). The ROM changes only the VDC control register (CR). Bit 0 enables the collision interrupt. Bits 6 and 7 show sprites and background respectively. With both layers showing, disabling the collision interrupt must also suppress the status bit. With detection enabled, hiding the sprites removes the contact.

The last check hides the background alone. A missing hit there suggests that the implementation requires both layers for detection.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1 | Both layers visible, collision interrupt disabled | `$00` |
| 2 | Interrupt enabled, only the background visible | `$00` |
| 3 | Interrupt enabled, only sprites visible | `$01` |

## Building a sprite from cells

A [cell](https://github.com/drhelius/turbo-tests/wiki/Sprite-data#pattern-cells) is a 16 × 16 pattern stored in 64 words of video memory (VRAM). The ROM puts eight cells starting at word `$4000`, each with a single mark in a different place. In a full 32 × 64 sprite they form four rows of two cells, numbered 0 and 1 across the top through 6 and 7 across the bottom.

For these checks and test 21, sprite 0 begins at screen position (48, 48). The probe is the top left pixel of sprite 1. **Coordinates in the tables are relative to sprite 0.** Probing (1, 2) therefore puts the probe at screen position (49, 50).

The numbers below follow the source cells. A [horizontal flip](https://github.com/drhelius/turbo-tests/wiki/Sprite-data#flips) reverses both the cell order and the pixel position within a cell. In the full sprite, the mark in cell 0 moves from (1, 2) to (30, 2).

![The eight source cells swap columns in pairs. Mark coordinates before and after the flip are listed in tests 7 and 8.](horizontal-flip.svg)

*The grid shows the full sprite used in tests 7–10. A horizontal flip replaces x with 31 − x and keeps y unchanged. Each ring surrounds one marked pixel.*

### 4. 16X16

**Does the smallest sprite use just its first cell?**

The probe first finds cell 0 at (1, 2). It then visits the positions where cells 1 and 2 would put their marks if the sprite extended right or down. A hit at either position suggests an extra column or row.

The ROM flips both axes. With coordinates 0 through 15, the mark must move to (15 − 1, 15 − 2), or (14, 13). The original position should now be empty.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1 | Probe (1, 2) | `$01` |
| 2–3 | Probe (19, 4) and (5, 22) in neighboring cells | `$00` each |
| 4 | Flip both axes and probe (14, 13) | `$01` |
| 5 | Probe the original position | `$00` |

### 5. 16X32 AND 16X64

**Which cell follows the first 16 lines of a narrow sprite?**

The VDC advances by a full two-cell row, 128 words, even at a width of 16 pixels. The 16 × 32 sprite uses cells 0 and 2. Increasing the height to 64 adds cells 4 and 6.

The probe at (3, 20) distinguishes that layout from four cells packed vertically. A 64-word step would put cell 1 there. Checks 4 and 7 look beyond the selected height and width respectively.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1–2 | 16 × 32, probe (1, 2) and (5, 22) | `$01` each |
| 3 | Probe (3, 20), where a 64-word stride would put the next mark | `$00` |
| 4 | Probe (9, 42), below the sprite | `$00` |
| 5–6 | 16 × 64, probe (9, 42) and (13, 62) | `$01` each |
| 7 | Probe (27, 44), in the unused column | `$00` |

### 6. 32X16 AND 32X32

**Does a wide sprite use the neighboring cell on the right?**

At 32 × 16 the first row should contain marks from cells 0 and 1. The probe at (23, 24) should miss because cell 3 is below the sprite. Changing only the height to 32 makes that same probe hit and also exposes cell 2 on the left.

If the left marks work but both right marks fail, inspect selection of the second column. A final hit at (9, 42) would mean the VDC reached a third row.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1–2 | 32 × 16, probe (1, 2) and (19, 4) | `$01` each |
| 3 | Probe (23, 24), below the sprite | `$00` |
| 4–5 | 32 × 32, probe (5, 22) and (23, 24) | `$01` each |
| 6 | Probe (9, 42), below the sprite | `$00` |

## Following eight marks through a flip

Tests 7–10 keep the same 32 × 64 pattern. For each original cell the ROM probes the expected mark, then one pixel to its right, then one pixel below the mark. For example, checks 4, 5 and 6 always refer to cell 1. The cell number follows the source pattern even when the mark changes sides.

### 7. 32X64

**Can the VDC find all eight cells in their original order?**

With both flips off, the probe follows the marks from the first row to the fourth. Cell 7 puts its mark at (31, 49), on the last column. Its right neighbor is already outside the sprite.

Use this as the reference for the flips. A missing mark can indicate the wrong cell address, line or bit order. An extra hit next to a mark suggests a shifted or duplicated pixel.

| # | Source cell | Mark (x, y) | Mark, right, below |
|---|---|---|---|
| 1–3 | 0 | (1, 2) | `$01`, `$00`, `$00` |
| 4–6 | 1 | (19, 4) | `$01`, `$00`, `$00` |
| 7–9 | 2 | (5, 22) | `$01`, `$00`, `$00` |
| 10–12 | 3 | (23, 24) | `$01`, `$00`, `$00` |
| 13–15 | 4 | (9, 42) | `$01`, `$00`, `$00` |
| 16–18 | 5 | (27, 44) | `$01`, `$00`, `$00` |
| 19–21 | 6 | (13, 62) | `$01`, `$00`, `$00` |
| 22–24 | 7 | (31, 49) | `$01`, `$00`, `$00` |

### 8. HORIZONTAL FLIP

**Does a horizontal flip reverse the entire 32-pixel span?**

The probe visits (31 − x, y) for each original mark. Cell 0's mark moves from x = 1 to 30. Reversing pixels inside that cell alone would put it at 14. Exchanging only the two cells would put it at 17.

Both steps must happen for all four rows. The two empty neighbors still lie to the right and below the new mark in screen coordinates.

| # | Source cell | Mark (x, y) | Mark, right, below |
|---|---|---|---|
| 1–3 | 0 | (30, 2) | `$01`, `$00`, `$00` |
| 4–6 | 1 | (12, 4) | `$01`, `$00`, `$00` |
| 7–9 | 2 | (26, 22) | `$01`, `$00`, `$00` |
| 10–12 | 3 | (8, 24) | `$01`, `$00`, `$00` |
| 13–15 | 4 | (22, 42) | `$01`, `$00`, `$00` |
| 16–18 | 5 | (4, 44) | `$01`, `$00`, `$00` |
| 19–21 | 6 | (18, 62) | `$01`, `$00`, `$00` |
| 22–24 | 7 | (0, 49) | `$01`, `$00`, `$00` |

### 9. VERTICAL FLIP

**Does a vertical flip reverse both the rows of cells and the lines inside each cell?**

The probe keeps x and replaces y with 63 − y. The first mark moves from line 2 to line 61 in the bottom band. Reversing the four bands alone would leave it at line 50. Reversing lines only inside the original band would put it at 13.

If the unflipped test passes, use the expected 16-line band to separate an error in the cell row from an error in the line within that cell.

| # | Source cell | Mark (x, y) | Mark, right, below |
|---|---|---|---|
| 1–3 | 0 | (1, 61) | `$01`, `$00`, `$00` |
| 4–6 | 1 | (19, 59) | `$01`, `$00`, `$00` |
| 7–9 | 2 | (5, 41) | `$01`, `$00`, `$00` |
| 10–12 | 3 | (23, 39) | `$01`, `$00`, `$00` |
| 13–15 | 4 | (9, 21) | `$01`, `$00`, `$00` |
| 16–18 | 5 | (27, 19) | `$01`, `$00`, `$00` |
| 19–21 | 6 | (13, 1) | `$01`, `$00`, `$00` |
| 22–24 | 7 | (31, 14) | `$01`, `$00`, `$00` |

### 10. BOTH FLIPS

**Do the two reflections still work when enabled together?**

The ROM sets both flip bits and probes (31 − x, 63 − y) for all eight marks. The first mark goes from (1, 2) to (30, 61), diagonally across the sprite. Its right and lower neighbors must both remain empty.

If tests 8 and 9 pass separately, check whether calculating one reflected coordinate overwrites the other when forming the cell address.

| # | Source cell | Mark (x, y) | Mark, right, below |
|---|---|---|---|
| 1–3 | 0 | (30, 61) | `$01`, `$00`, `$00` |
| 4–6 | 1 | (12, 59) | `$01`, `$00`, `$00` |
| 7–9 | 2 | (26, 41) | `$01`, `$00`, `$00` |
| 10–12 | 3 | (8, 39) | `$01`, `$00`, `$00` |
| 13–15 | 4 | (22, 21) | `$01`, `$00`, `$00` |
| 16–18 | 5 | (4, 19) | `$01`, `$00`, `$00` |
| 19–21 | 6 | (18, 1) | `$01`, `$00`, `$00` |
| 22–24 | 7 | (0, 14) | `$01`, `$00`, `$00` |

## Which sprite data reaches the detector

Bits 2 and 3 of the memory width register (MWR) select the [sprite access mode](https://github.com/drhelius/turbo-tests/wiki/Sprite-data#sprite-access-modes). That choice can affect both the bits available for each pixel and the number of cells the VDC can read before it needs video memory for the background.

### 11. PLANES

**Can a pixel become transparent just by changing which planes are read?**

A sprite pixel has four color bits stored in separate planes. A pixel with all fetched bits zero is transparent. At (64, 64), sprite 0 has only bit 0 set and sprite 1 only bit 2. Both count in sprite access mode 0, which uses all four planes. In sprite mode 1, the default pair of planes 0 and 1 leaves sprite 1 transparent.

Word 2 of each sprite entry holds the pattern number shifted left by one. In mode 1 the remaining low bit chooses the plane pair. Setting bit 0 of sprite 1’s pattern word selects planes 2 and 3 for that sprite, restoring the hit.

The last check clears that bit and changes to mode 3. A hit there shows that plane 2 contributes in this setting. The other bit setting in mode 3 is outside this check.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1 | Normal access mode | `$01` |
| 2 | Sprite mode 1, select planes 0 and 1 | `$00` |
| 3 | Select planes 2 and 3 with bit 0 of the pattern word | `$01` |
| 4 | Sprite mode 3, bit 0 clear. Plane 2 remains opaque | `$01` |

### 12. CELL LIMIT

**Does the row limit count 16-pixel cells even when a sprite is off the left edge?**

On row 64, sprite 0 and the last sprite have marks at x = 64. Every intervening sprite starts at x = −32, entirely off screen. They still count toward the cell limit because they intersect the row. At 16 narrow sprites or eight wide ones the last mark fits. Adding one more should replace collision with overflow.

A late hit suggests that the off-screen entries or the second cells of wide sprites cost too little. In the last check the overflow interrupt is disabled. The extra sprite still cannot collide and overflow must no longer appear in status.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1–2 | 16 and 17 narrow sprites | `$01`, `$02` |
| 3–4 | 8 and 9 wide sprites | `$01`, `$02` |
| 5 | 9 wide sprites with the overflow interrupt disabled | `$00` |

### 13. HALF SPRITE

**What if the sixteenth cell is only half of a sprite?**

Fifteen narrow sprites, including sprite 0, precede a wide one. Its left mark at x = 64 occupies cell 16 on the row and collides. Its right mark at x = 80 needs a seventeenth cell and causes overflow. Moving sprite 0 to x = 80 must therefore remove the collision while preserving overflow.

If the first collision is missing, check for rejection of the whole wide sprite. If the second appears, check for acceptance of both halves. Removing one intervening sprite makes both halves fit and confirms that the right mark can collide.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1 | Probe the first half, cell 16, at x = 64 | `$03` |
| 2 | Probe the second half, cell 17, at x = 80 | `$02` |
| 3 | Remove one intervening sprite and probe the second half again | `$01` |

### 14. 272 PIXELS

**Can a wider display cause overflow before the sixteenth cell?**

At four master clocks per dot, a line of 1365 clocks holds 341 dots. Only complete groups of eight count toward the fetch time, giving 42 × 8 = 336 dot periods. The background uses the visible width plus 16 dots.

Extending the picture to 272 pixels leaves 336 − 272 − 16 = 48 periods for sprite patterns. With costs of 4, 8 and 16 periods per cell, modes 0, 2 and 3 fit 12, 6 and 3 cells.

As in test 12, only the last sprite can hit sprite 0. If mode 0 still collides at 13 or 16 cells, check for a fixed cap that ignores time spent fetching the background.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1–3 | Mode 0, 12, 13 and 16 cells | `$01`, `$02`, `$02` |
| 4–5 | Mode 2, 6 and 7 cells | `$01`, `$02` |
| 6–7 | Mode 3, 3 and 4 cells | `$01`, `$02` |

### 15. SLOW ACCESS

**Does slowing sprite access reduce the limit even at the normal width?**

The ROM returns to 256 visible pixels, leaving 64 dot periods. Mode 1 takes four periods per cell, so the available time and the 16-cell cap give the same limit. Mode 2 takes eight periods and mode 3 takes sixteen. The last sprite should now disappear after eight and four cells respectively.

Each pair adds one narrow sprite. A collision on the second check of either slower mode suggests the fetch time is too short or the row limit ignores the mode.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1–2 | Mode 1, 16 and 17 cells | `$01`, `$02` |
| 3–4 | Mode 2, 8 and 9 cells | `$01`, `$02` |
| 5–6 | Mode 3, 4 and 5 cells | `$01`, `$02` |

## When a row sets the flags

Tests 16, 17, 19 and 20 compare the full status byte when checking flags. An extra flag can fail a check even if collision and overflow are correct. For a failed timing range, `EXP` gives the nearer endpoint.

The VDC can request an interrupt when its raster counter reaches a chosen row. That request comes near the end of the preceding row. Tests 16–18 count fast CPU cycles from the first CPU cycle boundary strictly after the request for row 63, one to three master clocks later. Row 64 has its own reference 455 cycles later. Tests 19–20 give access times relative to **row 64** directly.

To time an interrupt, the CPU runs a series of two-cycle no-operation instructions. The return address saved by the interrupt tells how far it got. Repeating the measurement with a one-cycle offset distinguishes odd from even times. `NONE` means the expected interrupt did not arrive during the measurement. `SYNC` means the program could not establish reliable timing. Check raster interrupts and instruction timing before interpreting that result.

The dot clock setting (DCC) controls the duration of a pixel. The horizontal timing registers (HSR and HDR) also change with the width. These are the configurations used across the suite.

| Width | DCC | Master clocks per dot | HSR | HDR |
|---|---|---|---|---|
| 256 pixels | 0 | 4 | `$0202` | `$031F` |
| 272 pixels | 0 | 4 | `$0202` | `$0321` |
| 352 pixels | 1 | 3 | `$0303` | `$062B` |
| 512 pixels | 2 | 2 | `$0B02` | `$053F` |

The initial memory setting is MWR `$0010`, a 64 × 32 tile map with normal sprite access. Vertical timing stays at VSR `$1702`, VDR `$00DF` and VCR `$000C` for 224 visible rows.

### 16. OVERFLOW TIME

**Does the CPU see overflow before the first pixel of the crowded row?**

Seventeen narrow sprites intersect row 64. The [overflow request](https://github.com/drhelius/turbo-tests/wiki/Sprites#overflow-interrupt) comes while the VDC is preparing the row, before any sprite pixel appears. At 256 pixels the CPU takes the interrupt at cycle 558 from row 63, or 103 cycles from row 64. That is 30 cycles before the leftmost collision in test 17. Check 2 confirms the interrupt source in the handler.

The ROM repeats the timing at 352 and 512 pixels. A result during visible drawing suggests that overflow waits for a pixel. An error confined to one width points to the horizontal timing for that setting.

The CPU and the display can align in three ways at power-on. The console measurements gave 558 cycles at 256 pixels and 550 at 352 in all three, so the ROM requires an exact match there. At 512 pixels the alignment decides between 563 and 564, and the ROM accepts both.

| # | Display and measurement | Cycle from row 63 or status |
|---|---|---|
| 1 | 256 pixels, interrupt cycle | 558 |
| 2 | Status in handler | `$02` |
| 3 | 352 pixels, interrupt cycle | 550 |
| 4 | 512 pixels, interrupt cycle | 563–564 |

### 17. COLLISION TIME

**Does a collision interrupt follow the horizontal position of the contact?**

The ROM moves two coincident single pixels from the left side to the last column of row 64. At 256 pixels the move covers 255 dots. Each dot lasts four master clocks and one fast CPU cycle lasts three, so the time must increase by 255 × 4 ÷ 3 = 340 cycles, from 588 to 928 relative to row 63.

The other widths start at x = 1. Their different dot clocks give separations of 350 and 340 cycles. Equal times at opposite ends suggest a single event per row. A common shift of both ends suggests an error in the display start. The ranges at 352 allow for CPU and dot clock alignment.

| # | Display and measurement | Cycle from row 63 or status |
|---|---|---|
| 1–2 | 256 pixels, x = 0, interrupt cycle and status | 588, `$01` |
| 3 | 256 pixels, x = 255 | 928 |
| 4–5 | 352 pixels, x = 1 and 351 | 573–574, 923–924 |
| 6–7 | 512 pixels, x = 1 and 511 | 579, 919 |

### 18. PIXEL STEPS

**Does moving one pixel at a time preserve the fraction of a CPU cycle?**

In the 256-pixel setup, the raster request is 135 clocks before sync. The first pixel leaves the VDC 264 clocks after sync. A contact at x therefore follows the request by `399 + 4 × x` master clocks. The CPU sees four cycles for every three pixels.

Moving the contact from x = 63 to 78 on row 64 therefore adds 20 cycles in uneven steps. The first and last results are fixed. The placement of each two-cycle step depends on the alignment of the two clocks.

Read one column all the way down. At x = 64 a result of 674 selects A. With 673, the result at x = 65 selects B for 675 or C for 674. Later checks must follow that same sequence. Picking an allowed value independently for each pixel can hide a timing drift.

| # | Contact on row 64 | A, cycles | B, cycles | C, cycles |
|---|---|---|---|---|
| 1 | x = 63 | 672 | 672 | 672 |
| 2 | x = 64 | 674 | 673 | 673 |
| 3 | x = 65 | 675 | 675 | 674 |
| 4 | x = 66 | 676 | 676 | 676 |
| 5 | x = 67 | 678 | 677 | 677 |
| 6 | x = 68 | 679 | 679 | 678 |
| 7 | x = 69 | 680 | 680 | 680 |
| 8 | x = 70 | 682 | 681 | 681 |
| 9 | x = 71 | 683 | 683 | 682 |
| 10 | x = 72 | 684 | 684 | 684 |
| 11 | x = 73 | 686 | 685 | 685 |
| 12 | x = 74 | 687 | 687 | 686 |
| 13 | x = 75 | 688 | 688 | 688 |
| 14 | x = 76 | 690 | 689 | 689 |
| 15 | x = 77 | 691 | 691 | 690 |
| 16 | x = 78 | 692 | 692 | 692 |

### 19. TWO CONTACTS

**Can a second contact set the bit again after a status read?**

On row 64 a wide sprite 0 touches sprite 1 at x = 59 and sprite 2 at x = 90. The ROM moves the first status read closer to the second contact, then reads again 110 cycles later.

In the [timing model](https://github.com/drhelius/turbo-tests/wiki/Collision#reading-the-flag-during-a-row), a read samples status four master clocks before it ends. If collision is set then, the clear lasts through the end of the read. Each listed cycle is the end of the first read from the row 64 reference.

At cycle 253 clearing an existing flag also loses the second contact. The ROM removes the first contact and repeats that read. Now there is no flag to clear and the second contact survives. If the second read gives the same answer in both experiments, check whether clearing depends on the value read.

| # | First read on row 64 | First and second status |
|---|---|---|
| 1–2 | Cycle 225, well between contacts | `$01`, `$01` |
| 3–4 | Cycle 251, just before the second contact | `$01`, `$01` |
| 5–6 | Cycle 253, the second contact falls in the clearing interval | `$01`, `$00` |
| 7–8 | Cycle 254, both contacts have already set the same flag | `$01`, `$00` |
| 9–10 | Cycle 253 again with the first contact removed. The read finds no flag to clear | `$00`, `$01` |

### 20. ENABLE LIMITS

**Do sprite display, collision and overflow all respond to a control write at the same time?**

The ROM changes one bit of CR at a time and reads status later. The table gives the end of the write in fast cycles from row 64. For two marks at x = 90, enabling collision at cycle 252 still works. One cycle later it misses.

Counting master clocks from the leading edge of horizontal sync, the timing model puts the contact at 264 + 4 × 90 = 624. The row reference lies one to three clocks after the raster request at −135. Cycle 252 therefore ends at `−135 + (1 to 3) + 252 × 3`, or clocks 622–624. Even a write ending at 624 qualifies. Cycle 253 ends at 625–627 and misses.

The sprite display bit must already be set when the VDC prepares the row. The overflow enable can change later, before the VDC reports the extra cell. In the 256-pixel model their deadlines are clocks 132 and 174. That puts the last timely writes at cycles 88 and 102, with 89 and 103 too late.

The ROM samples either side of those limits at 86 and 91 for sprite display, then 100 and 105 for overflow. It can distinguish the two decisions without pinpointing either one to a single cycle.

| # | Control change and cycle on row 64 | Status |
|---|---|---|
| 1–2 | Collision enabled at 200 or 252, in time for contact | `$01` each |
| 3 | Collision enabled at 253, too late | `$00` |
| 4–5 | Sprites shown at 86 or 91 | `$01`, `$00` |
| 6–7 | Sprites hidden at 86 or 91 | `$00`, `$01` |
| 8–9 | Overflow enabled at 100 or 105, with 17 cells in the row | `$02`, `$00` |

## Pattern addresses and the picture edges

The final tests return to the frame-long flag check. One changes the starting pattern number while keeping the marks fixed. The other moves a known mark across each edge of the display.

### 21. PATTERN BITS

**Which bits of the pattern word does the VDC replace when selecting a cell?**

The ROM deliberately sets bits that a large sprite needs for its own column and row. The [alignment rules](https://github.com/drhelius/turbo-tests/wiki/Sprite-data#pattern-alignment) apply to the pattern number, which starts at bit 1 of the pattern word.

For example, a 32 × 16 sprite uses bit 1 of the pattern word to choose left or right. Starting with that bit set must still give cell 0 on the left and cell 1 on the right. A miss can mean the renderer added the column to an unadjusted starting address.

For 16 × 32 the row takes bit 2. At 32 × 64 the cell position supplies bits 1–3. The last check uses height code 3 in place of 2. Both select 64 lines, so the probe must still find the mark in the bottom band.

| # | Pattern word and probe position | Expected flags |
|---|---|---|
| 1–2 | 32 × 16, pattern word bit 1 set. Marks at (1, 2) and (19, 4), one in each column | `$01` each |
| 3–4 | 16 × 32, pattern word bit 2 set. Marks at (1, 2) and (5, 22), one in each row of cells | `$01` each |
| 5–6 | 32 × 64, pattern word bits 1–3 set. Marks at (1, 2) and (31, 49), in the first cell and in the last one | `$01` each |
| 7 | 32 × 64, height code 3 in place of 2. Probe (13, 62) in the bottom row | `$01` |

### 22. CLIPPING

**Does the last visible pixel of a partly hidden sprite still collide?**

Two identical sprites move together across each edge of the 256 × 224 picture. The listed coordinates give their top left corners. Add 32 to x and 64 to y to get the stored values.

For the left and top edges their only mark is in the bottom right corner of a 16 × 16 cell. An origin of −15 places that mark at coordinate 0. Moving to −16 puts it just outside. The right and bottom checks use the top left pixel instead.

A miss at −15 suggests that the implementation discarded a sprite because its origin was outside the picture. A hit one step beyond any edge suggests that off-screen pixels still entered collision detection.

| # | Sprite setup or probe position | Expected flags |
|---|---|---|
| 1–2 | Left edge, x = -15 and -16, with the pixel in the last column | `$01`, `$00` |
| 3–4 | Right edge, x = 255 and 256, with the pixel in the first column | `$01`, `$00` |
| 5–6 | Top edge, y = -15 and -16, with the pixel in the last row | `$01`, `$00` |
| 7–8 | Bottom edge, y = 223 and 224, with the pixel in the first row | `$01`, `$00` |
