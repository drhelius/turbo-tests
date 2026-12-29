# sprites

In the shape checks, sprite 0 holds the pattern at (48, 48). Sprite 1 puts an opaque pixel over a selected mark. Coordinates in the shape tables are relative to sprite 0’s top left corner. Read the resulting collision bit to find which part of the pattern the VDC used.

Status `$01` means collision, `$02` overflow and `$03` both. A zero result means neither flag was set at the read.

The [shared video setup](../shared/video.asm#L12) uses MWR `$0010`, VSR `$1702`, VDR `$00DF`, VCR `$000C`, dot clock 0 and a 262-line frame.

Unless a case changes them, HSR and HDR are `$0202` and `$031F`. Count fast cycles from the first CPU boundary after the indicated raster request, one to three master clocks later.

At 352 pixels the ROM uses DCC 1 with HSR/HDR `$0303/$062B`. At 512 pixels it uses `$0B02/$053F` with DCC 2 unless specified otherwise. The 272-pixel case uses `$0202/$0321` with DCC 0.

## Collision flags

### 1. COLLISION

Sprites 0 and 1 use patterns with one opaque pixel and start together at (64, 64). The routine shifts sprite 1 by one pixel in X, then in Y, swaps in an empty pattern, and finally restores the overlap with both priority bits clear.

Each case collects status flags for about one frame. A flag on either shift suggests box or misaligned pixel comparison. A flag with the empty pattern means transparent pixels count, and no flag in the last case means the priority bit suppresses contact.

| # | Check | Expected |
|---|---|---|
| 1 | Coincident opaque pixels | `$01` |
| 2–3 | Move the second pixel one step right, then one step down from the original position | `$00` each |
| 4 | Replace the second cell with a transparent cell | `$00` |
| 5 | Put both pixels back and give both sprites low background priority | `$01` |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_collision`](sprites.asm#L118)

### 2. SPRITE ZERO

Sprites 1 and 63 first share an opaque pixel at (48, 64) while sprite 0 is absent, so the collision flag must stay clear. The routine then moves sprite 1 to x = 64 and puts sprite 0 over sprite 63.

A flag in the first case means any sprite pair can collide. A clear flag in the second means the comparison with sprite 0 misses the last SATB entry.

| # | Check | Expected |
|---|---|---|
| 1 | Sprites 1 and 63 touch, sprite 0 is absent | `$00` |
| 2 | Move sprite 1 away and put sprite 0 over sprite 63 | `$01` |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_zero`](sprites.asm#L134)

### 3. ENABLE

Sprites 0 and 1 overlap at (64, 64) throughout, and only CR changes. The status must stay clear with both layers on but the collision enable off, and with the enable on but sprites off.

It must report the contact with sprites on and the background off. A flag in the first case means the status latches without its enable bit. A missing flag in the last case ties collision detection to the background layer.

| # | Check | Expected |
|---|---|---|
| 1 | Both layers visible, collision interrupt disabled | `$00` |
| 2 | Interrupt enabled, only the background visible | `$00` |
| 3 | Interrupt enabled, only sprites visible | `$01` |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_enable`](sprites.asm#L144)

### 4. 16X16

Eight cells follow each other in VRAM, each with one mark at a different position, but a 16 × 16 sprite must show only cell 0. A one-pixel probe looks for that mark at (1, 2), then for the marks of cells 1 and 2 where a larger sprite would place them.

With both flips set, the mark must move to (14, 13) and leave its old position. A hit outside the cell points to a wrong sprite size, and a wrong flipped position points to reflection across the wrong extent.

| # | Check | Expected |
|---|---|---|
| 1 | Probe (1, 2) | `$01` |
| 2–3 | Probe (19, 4) and (5, 22) in neighboring cells | `$00` each |
| 4 | Flip both axes and probe (14, 13) | `$01` |
| 5 | Probe the original position | `$00` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_small`](sprites.asm#L199)

### 5. 16X32 AND 16X64

Narrow sprites taller than one cell still advance 128 pattern words per 16 rows, so they show cells 0, 2, 4 and 6 and skip the right column. The probe finds those marks in 16 × 32 and 16 × 64 sprites.

It also checks (3, 20), where a 64-word stride would show cell 1. A hit there exposes that packed layout. Hits at (9, 42) in the shorter sprite or at (27, 44) in the taller one mean the height or width is too large.

| # | Check | Expected |
|---|---|---|
| 1–2 | 16 × 32, probe (1, 2) and (5, 22) | `$01` each |
| 3 | Probe (3, 20), where a 64-word stride would put the next mark | `$00` |
| 4 | Probe (9, 42), below the sprite | `$00` |
| 5–6 | 16 × 64, probe (9, 42) and (13, 62) | `$01` each |
| 7 | Probe (27, 44), in the unused column | `$00` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_tall`](sprites.asm#L210)

### 6. 32X16 AND 32X32

A 32-pixel width adds the odd cell to the right of each even cell. The probe finds cells 0 and 1 in a 32 × 16 sprite, then cells 2 and 3 in the second row of a 32 × 32 sprite.

The mark just below each selected height must stay absent. Losing (19, 4) or (23, 24) points to the second-column address or width decode. A hit below the sprite means it draws too many rows.

| # | Check | Expected |
|---|---|---|
| 1–2 | 32 × 16, probe (1, 2) and (19, 4) | `$01` each |
| 3 | Probe (23, 24), below the sprite | `$00` |
| 4–5 | 32 × 32, probe (5, 22) and (23, 24) | `$01` each |
| 6 | Probe (9, 42), below the sprite | `$00` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_wide`](sprites.asm#L223)

## Eight different marks

Each cell has one opaque pixel at a different location. The pattern starts at VRAM word `$4000`. Cells are numbered left to right, then top to bottom.

Each group checks the mark, one pixel to its right, then one pixel immediately below the mark. A missing mark points to the address or flip calculation. An unexpected neighbor can reveal a pixel decoding error.

### 7. 32X64

Each cell of an unflipped 32 × 64 sprite has one opaque pixel at a unique position. For all eight cells, a one-pixel sprite probes the mark, the pixel to its right and the pixel below it.

Only the mark may collide. A missing mark points to the cell address, row or bit order for that cell. A hit on a neighbor means the decoded pixel is shifted or wider than one dot.

| # | Check | Expected |
|---|---|---|
| 1–3 | Cell 0, (1, 2), right, below | `$01`, `$00`, `$00` |
| 4–6 | Cell 1, (19, 4), right, below | `$01`, `$00`, `$00` |
| 7–9 | Cell 2, (5, 22), right, below | `$01`, `$00`, `$00` |
| 10–12 | Cell 3, (23, 24), right, below | `$01`, `$00`, `$00` |
| 13–15 | Cell 4, (9, 42), right, below | `$01`, `$00`, `$00` |
| 16–18 | Cell 5, (27, 44), right, below | `$01`, `$00`, `$00` |
| 19–21 | Cell 6, (13, 62), right, below | `$01`, `$00`, `$00` |
| 22–24 | Cell 7, (31, 49), right, below | `$01`, `$00`, `$00` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_large`](sprites.asm#L235)

### 8. HORIZONTAL FLIP

Horizontal flip must mirror the full 32-pixel width, so each expected X is 31 minus the original X while Y stays the same. This exchanges the two columns and reverses the pixels inside each cell.

The routine probes all eight marks and their right and lower neighbors. If only the pixels reverse, marks appear 16 pixels away in the wrong column. If only the columns swap, marks keep their unflipped position inside the cell.

| # | Check | Expected |
|---|---|---|
| 1–3 | Cell 0, (30, 2), right, below | `$01`, `$00`, `$00` |
| 4–6 | Cell 1, (12, 4), right, below | `$01`, `$00`, `$00` |
| 7–9 | Cell 2, (26, 22), right, below | `$01`, `$00`, `$00` |
| 10–12 | Cell 3, (8, 24), right, below | `$01`, `$00`, `$00` |
| 13–15 | Cell 4, (22, 42), right, below | `$01`, `$00`, `$00` |
| 16–18 | Cell 5, (4, 44), right, below | `$01`, `$00`, `$00` |
| 19–21 | Cell 6, (18, 62), right, below | `$01`, `$00`, `$00` |
| 22–24 | Cell 7, (0, 49), right, below | `$01`, `$00`, `$00` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_x`](sprites.asm#L242)

### 9. VERTICAL FLIP

Vertical flip must mirror the full 64-line height, so each expected Y is 63 minus the original Y while X stays the same. The four cell rows reverse order, and so do the lines inside each cell.

The routine probes all eight marks and their right and lower neighbors. Marks in the wrong 16-line band point to missing cell-row reversal. Marks in the right band but on the wrong line point to missing reversal inside the cell.

| # | Check | Expected |
|---|---|---|
| 1–3 | Cell 0, (1, 61), right, below | `$01`, `$00`, `$00` |
| 4–6 | Cell 1, (19, 59), right, below | `$01`, `$00`, `$00` |
| 7–9 | Cell 2, (5, 41), right, below | `$01`, `$00`, `$00` |
| 10–12 | Cell 3, (23, 39), right, below | `$01`, `$00`, `$00` |
| 13–15 | Cell 4, (9, 21), right, below | `$01`, `$00`, `$00` |
| 16–18 | Cell 5, (27, 19), right, below | `$01`, `$00`, `$00` |
| 19–21 | Cell 6, (13, 1), right, below | `$01`, `$00`, `$00` |
| 22–24 | Cell 7, (31, 14), right, below | `$01`, `$00`, `$00` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_y`](sprites.asm#L249)

### 10. BOTH FLIPS

With both flips set, a mark at (x, y) must appear at (31 - x, 63 - y), which moves cell 0 from the upper left to the lower right. The probe checks each of the eight marks and its right and lower neighbors.

If tests 8 and 9 pass and this one fails, look at how the two flips combine in the cell address. An extra hit beside a mark points to pixel decoding.

| # | Check | Expected |
|---|---|---|
| 1–3 | Cell 0, (30, 61), right, below | `$01`, `$00`, `$00` |
| 4–6 | Cell 1, (12, 59), right, below | `$01`, `$00`, `$00` |
| 7–9 | Cell 2, (26, 41), right, below | `$01`, `$00`, `$00` |
| 10–12 | Cell 3, (8, 39), right, below | `$01`, `$00`, `$00` |
| 13–15 | Cell 4, (22, 21), right, below | `$01`, `$00`, `$00` |
| 16–18 | Cell 5, (4, 19), right, below | `$01`, `$00`, `$00` |
| 19–21 | Cell 6, (18, 1), right, below | `$01`, `$00`, `$00` |
| 22–24 | Cell 7, (0, 14), right, below | `$01`, `$00`, `$00` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_xy`](sprites.asm#L256)

### 11. PLANES

Sprite 0 has a plane 0 pixel and sprite 1 has only a plane 2 pixel at the same position. Sprite access mode 1 fetches two planes, so sprite 1 becomes transparent until bit 0 of its pattern word selects planes 2 and 3.

A hit in check 2 means the fetch still includes plane 2. A miss in check 3 means the selection bit did not expose it. Check 4 establishes that mode 3 can use plane 2 with bit 0 clear. It does not test the other setting in that mode.

| # | Check | Expected |
|---|---|---|
| 1 | Normal access mode | `$01` |
| 2 | Sprite mode 1, select planes 0 and 1 | `$00` |
| 3 | Select planes 2 and 3 with bit 0 of the pattern word | `$01` |
| 4 | Sprite mode 3, bit 0 clear. Plane 2 remains opaque | `$01` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_planes`](sprites.asm#L292)

### 12. CELL LIMIT

Only sprite 0 and the last sprite sit at x = 64. The sprites between them lie off the left edge but still use cells on the row. With 16 narrow or 8 wide sprites, the last one is fetched and collides. One more sprite must set overflow and lose the collision.

A collision past the limit means the extra cell still reaches the comparison. A missing overflow can mean off-screen sprites or both halves of wide sprites are not counted. The last case must read `$00` with the overflow enable off.

| # | Check | Expected |
|---|---|---|
| 1–2 | 16 and 17 narrow sprites | `$01`, `$02` |
| 3–4 | 8 and 9 wide sprites | `$01`, `$02` |
| 5 | 9 wide sprites with the overflow interrupt disabled | `$00` |

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [`test_limit`](sprites.asm#L350)

### 13. HALF SPRITE

Fifteen narrow sprites precede a wide one, so the cell limit falls between its halves. Sprite 0 first touches the left half, cell 16, at x = 64 and must report both collision and overflow. It then moves to x = 80, where the right half, cell 17, must be absent.

Removing one narrow sprite brings that half back and clears the overflow. Losing the first collision means the limit drops whole sprites. A collision in the second case means it keeps whole sprites.

| # | Check | Expected |
|---|---|---|
| 1 | Probe the first half, cell 16, at x = 64 | `$03` |
| 2 | Probe the second half, cell 17, at x = 80 | `$02` |
| 3 | Remove one intervening sprite and probe the second half again | `$01` |

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [`test_half`](sprites.asm#L362)

### 14. 272 PIXELS

A 272-pixel display leaves 48 dots for sprite patterns, less than 16 cells need. The routine puts sprite 0 and the last sprite at x = 64 and tests both sides of the limit, at 12 cells in mode 0, 6 in mode 2 and 3 in mode 3.

The last cell that fits must collide, and the next must only set overflow. A renderer with a fixed 16-cell limit reports collisions for 13 and 16 cells in mode 0.

| # | Check | Expected |
|---|---|---|
| 1–3 | Mode 0, 12, 13 and 16 cells | `$01`, `$02`, `$02` |
| 4–5 | Mode 2, 6 and 7 cells | `$01`, `$02` |
| 6–7 | Mode 3, 3 and 4 cells | `$01`, `$02` |

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [`test_272`](sprites.asm#L375)

### 15. SLOW ACCESS

With 256 pixels, the row leaves 64 dots for sprite patterns. Modes 1, 2 and 3 spend 4, 8 and 16 dots per cell, so 16, 8 and 4 cells fit. Each pair checks that the last fitting cell collides with sprite 0 and that one more cell gives overflow without collision.

In mode 1 the time limit and the 16-cell limit coincide. If only modes 2 and 3 accept the extra cell, sprite fetch time is not limiting the row.

| # | Check | Expected |
|---|---|---|
| 1–2 | Mode 1, 16 and 17 cells | `$01`, `$02` |
| 3–4 | Mode 2, 8 and 9 cells | `$01`, `$02` |
| 5–6 | Mode 3, 4 and 5 cells | `$01`, `$02` |

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [`test_slow`](sprites.asm#L389)

### 16. OVERFLOW TIME

Seventeen cells on row 64 trigger overflow before that row's display begins. The test times the interrupt from the raster interrupt of row 63, so row 64 has its reference at cycle 455. It repeats the measurement with 256, 352 and 512 pixels and checks the handler status only at 256.

The 512-pixel range covers the alignment between CPU cycles and dots. A result inside the visible part of row 64 means the event waits for drawing. An error at only one width points to that mode's horizontal timing.

| # | Check | Expected |
|---|---|---|
| 1 | 256 pixels, interrupt cycle | 558 |
| 2 | Status in handler | `$02` |
| 3 | 352 pixels, interrupt cycle | 550 |
| 4 | 512 pixels, interrupt cycle | 563–564 |

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [`test_overflow`](sprites.asm#L402)

### 17. COLLISION TIME

Two one-pixel sprites overlap on row 64, first near the left edge and then at the last visible column. The test times the collision interrupt from the raster interrupt of row 63 at 256, 352 and 512 pixels. The time must follow the contact's X position at each dot clock.

Equal times at both edges mean the event is raised per line. A shift of both values points to the display start, while a wrong difference points to the dot rate. The 352-pixel ranges cover the alignment between CPU cycles and dots.

| # | Check | Expected |
|---|---|---|
| 1–2 | 256 pixels, x = 0, interrupt cycle and status | 588, `$01` |
| 3 | 256 pixels, x = 255 | 928 |
| 4–5 | 352 pixels, x = 1 and 351 | 573–574, 923–924 |
| 6–7 | 512 pixels, x = 1 and 511 | 579, 919 |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_time`](sprites.asm#L447)

### 18. PIXEL STEPS

The contact moves one dot at a time from x = 63 to x = 78 on a 256-pixel row. The measurement starts at row 63 raster interrupt. Each dot takes four master clocks. The CPU sees the contact on a cycle boundary, so every three pixels add four CPU cycles in uneven steps.

The results at x = 64 and 65 select one of three alignments between CPU cycles and dots, and all other checks must follow it. A sequence that drifts or repeats another pattern points to rounded dot time or a changing CPU phase.

| # | Check | Expected |
|---|---|---|
| 1 | x = 63 | 672 / 672 / 672 |
| 2 | x = 64 | 674 / 673 / 673 |
| 3 | x = 65 | 675 / 675 / 674 |
| 4 | x = 66 | 676 / 676 / 676 |
| 5 | x = 67 | 678 / 677 / 677 |
| 6 | x = 68 | 679 / 679 / 678 |
| 7 | x = 69 | 680 / 680 / 680 |
| 8 | x = 70 | 682 / 681 / 681 |
| 9 | x = 71 | 683 / 683 / 682 |
| 10 | x = 72 | 684 / 684 / 684 |
| 11 | x = 73 | 686 / 685 / 685 |
| 12 | x = 74 | 687 / 687 / 686 |
| 13 | x = 75 | 688 / 688 / 688 |
| 14 | x = 76 | 690 / 689 / 689 |
| 15 | x = 77 | 691 / 691 / 690 |
| 16 | x = 78 | 692 / 692 / 692 |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_steps`](sprites.asm#L474)

### 19. TWO CONTACTS

Sprite 0 touches sprite 1 at x = 59 and sprite 2 at x = 90 on row 64. One `LDA` of the status ends at the cycle shown, counted from the raster interrupt for row 64. A second read follows 110 cycles later. At 253, the read that clears the first contact also loses the second.

With the first contact removed, the same read finds no flag to clear and the later read must report the contact. If both cycle 253 cases keep the second contact, the clearing interval is missing. If both lose it, the read clears even when no flag was set.

| # | Check | Expected |
|---|---|---|
| 1–2 | Cycle 225, well between contacts | `$01`, `$01` |
| 3–4 | Cycle 251, just before the second contact | `$01`, `$01` |
| 5–6 | Cycle 253, the second contact falls in the clearing interval | `$01`, `$00` |
| 7–8 | Cycle 254, both contacts have already set the same flag | `$01`, `$00` |
| 9–10 | Cycle 253 again with the first contact removed. The read finds no flag to clear | `$00`, `$01` |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_two`](sprites.asm#L545)

### 20. ENABLE LIMITS

Each case changes one CR bit during row 64, and the listed cycle marks the end of the write relative to the raster interrupt for row 64. Every bit has its own deadline.

At x = 90, the contact occurs at clock 624. A cycle 252 write ends at 622–624 and qualifies even at equality. Cycle 253 ends at 625–627 and misses. The layer and overflow bits have different deadlines. Latching all CR bits together fails at least one group. If a sprite change at 91 affects the row, the layer bit is being read too late.

| # | Check | Expected |
|---|---|---|
| 1–2 | Collision enabled at 200 or 252, before the contact | `$01` each |
| 3 | Collision enabled at 253, too late | `$00` |
| 4–5 | Sprites shown at 86 or 91 | `$01`, `$00` |
| 6–7 | Sprites hidden at 86 or 91 | `$00`, `$01` |
| 8–9 | Overflow enabled at 100 or 105, with 17 cells in the row | `$02`, `$00` |

[Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [`test_deadline`](sprites.asm#L588)

### 21. PATTERN BITS

A sprite with several cells replaces the low bits of its pattern number with the cell row and column. The routine sets the bits that the size should replace, then probes marks from the first and last parts of the sprite.

The final case selects height value 3 and must find the same 64-line shape as value 2. Missing marks in the first six checks mean the cell offset is added to an unmasked number. A miss at (13, 62) points to the decode of height 3.

| # | Check | Expected |
|---|---|---|
| 1–2 | 32×16, pattern word bit 1 set. Marks at (1, 2) and (19, 4), one in each column | `$01` each |
| 3–4 | 16×32, pattern word bit 2 set. Marks at (1, 2) and (5, 22), one in each row of cells | `$01` each |
| 5–6 | 32×64, pattern word bits 1–3 set. Marks at (1, 2) and (31, 49), in the first cell and in the last one | `$01` each |
| 7 | 32×64 with the value 3 for the height, which is the same as 2. The mark at (13, 62), in the last row of cells | `$01` |

[Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [`test_bits`](sprites.asm#L630)

### 22. CLIPPING

Two identical sprites cross each edge of the 256 × 224 picture with one opaque corner pixel. At the first position that pixel occupies the outermost visible row or column, so it must collide.

One step farther puts it outside, where it must not. A miss at -15 means the renderer rejects sprites with a negative origin or wraps their coordinates. A hit at -16, 256 or 224 means collision detection continues outside the picture.

| # | Check | Expected |
|---|---|---|
| 1–2 | Left edge, x = -15 and -16, with the pixel in the last column | `$01`, `$00` |
| 3–4 | Right edge, x = 255 and 256, with the pixel in the first column | `$01`, `$00` |
| 5–6 | Top edge, y = -15 and -16, with the pixel in the last row | `$01`, `$00` |
| 7–8 | Bottom edge, y = 223 and 224, with the pixel in the first row | `$01`, `$00` |

[Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [`test_clipping`](sprites.asm#L654)
