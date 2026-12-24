# sprites

The HuC6270 can report a collision between sprite 0 and another sprite. A single opaque pixel makes a probe for the shape of the other sprite. These tests read the [collision and overflow flags](../docs/huc6270.md#8-the-sprites) and time their interrupts.

The status values are `$00` for neither event, `$01` for collision, `$02` for overflow and `$03` for both. In the shape tests the origin is the top left of sprite 0 at (48, 48). Coordinates in the tables are relative to that corner.

**1 – COLLISION** starts with two one-pixel patterns at (64, 64).

| # | Check | Expected |
|---|---|---|
| 1 | Coincident opaque pixels | `$01` |
| 2–3 | Move the second pixel one step right, then one step down from the original position | `$00` each |
| 4 | Replace the second cell with a transparent cell | `$00` |
| 5 | Put both pixels back and give both sprites low background priority | `$01` |

**2 – SPRITE ZERO** checks which sprite can cause a collision.

| # | Check | Expected |
|---|---|---|
| 1 | Sprites 1 and 63 touch, sprite 0 is absent | `$00` |
| 2 | Move sprite 1 away and put sprite 0 over sprite 63 | `$01` |

**3 – ENABLE** tests the layer and interrupt enables in CR.

| # | Check | Expected |
|---|---|---|
| 1 | Both layers visible, collision interrupt disabled | `$00` |
| 2 | Interrupt enabled, only the background visible | `$00` |
| 3 | Interrupt enabled, only sprites visible | `$01` |

**4 – 16X16** uses the first cell of an eight-cell pattern.

| # | Check | Expected |
|---|---|---|
| 1 | Probe (1, 2) | `$01` |
| 2–3 | Probe (19, 4) and (5, 22) in neighboring cells | `$00` each |
| 4 | Flip both axes and probe (14, 13) | `$01` |
| 5 | Probe the original position | `$00` |

**5 – 16X32 AND 16X64** checks the 128-word vertical stride even when the sprite is only one cell wide.

| # | Check | Expected |
|---|---|---|
| 1–2 | 16 × 32, probe (1, 2) and (5, 22) | `$01` each |
| 3 | Probe (3, 20), where a 64-word stride would put the next mark | `$00` |
| 4 | Probe (9, 42), below the sprite | `$00` |
| 5–6 | 16 × 64, probe (9, 42) and (13, 62) | `$01` each |
| 7 | Probe (27, 44), in the unused column | `$00` |

**6 – 32X16 AND 32X32** checks the second column and the height boundary.

| # | Check | Expected |
|---|---|---|
| 1–2 | 32 × 16, probe (1, 2) and (19, 4) | `$01` each |
| 3 | Probe (23, 24), below the sprite | `$00` |
| 4–5 | 32 × 32, probe (5, 22) and (23, 24) | `$01` each |
| 6 | Probe (9, 42), below the sprite | `$00` |

## Eight different marks

Each cell has one opaque pixel at a different location. The pattern starts at VRAM word `$4000`. Cells are numbered left to right, then top to bottom. Each group checks the mark, one pixel to its right, then one pixel immediately below the mark. A missing mark points to the address or flip calculation. An unexpected neighbor can reveal a pixel decoding error.

**7 – 32X64** checks all eight cells without flips.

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

**8 – HORIZONTAL FLIP** reflects the entire sprite across its vertical axis. The two columns exchange places.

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

**9 – VERTICAL FLIP** reflects the entire sprite across its horizontal axis. The four cell rows reverse order.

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

**10 – BOTH FLIPS** combines both flips. The upper left cell moves to the lower right.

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

**11 – PLANES** checks which planes make an opaque pixel. The second sprite has only plane 2 set.

| # | Check | Expected |
|---|---|---|
| 1 | Normal access mode | `$01` |
| 2 | Sprite mode 1, select planes 0 and 1 | `$00` |
| 3 | Select planes 2 and 3 with bit 0 of the pattern word | `$01` |
| 4 | Sprite mode 3, bit 0 cleared again. All four planes are read | `$01` |

**12 – CELL LIMIT** puts the first and last sprites at x = 64. The intervening sprites are off the left edge and still consume cells. Only the last sprite can touch sprite 0.

| # | Check | Expected |
|---|---|---|
| 1–2 | 16 and 17 narrow sprites | `$01`, `$02` |
| 3–4 | 8 and 9 wide sprites | `$01`, `$02` |
| 5 | 9 wide sprites with the overflow interrupt disabled | `$00` |

**13 – HALF SPRITE** puts a 32-pixel sprite after fifteen 16-pixel sprites. Each half has a pixel at its left edge.

| # | Check | Expected |
|---|---|---|
| 1 | Probe the first half, cell 16, at x = 64 | `$03` |
| 2 | Probe the second half, cell 17, at x = 80 | `$02` |
| 3 | Remove one intervening sprite and probe the second half again | `$01` |

**14 – 272 PIXELS** leaves 48 free dots. The last sprite collides only if its cell fits in that time.

| # | Check | Expected |
|---|---|---|
| 1–3 | Mode 0, 12, 13 and 16 cells | `$01`, `$02`, `$02` |
| 4–5 | Mode 2, 6 and 7 cells | `$01`, `$02` |
| 6–7 | Mode 3, 3 and 4 cells | `$01`, `$02` |

**15 – SLOW ACCESS** uses 256 pixels and 64 free dots. Modes 1, 2 and 3 take 4, 8 and 16 dots per cell.

| # | Check | Expected |
|---|---|---|
| 1–2 | Mode 1, 16 and 17 cells | `$01`, `$02` |
| 3–4 | Mode 2, 8 and 9 cells | `$01`, `$02` |
| 5–6 | Mode 3, 4 and 5 cells | `$01`, `$02` |

**16 – OVERFLOW TIME** measures the interrupt for 17 cells in row 64. The clock starts at the raster interrupt for row 63, 455 fast CPU cycles before the reference for row 64.

| # | Check | Expected |
|---|---|---|
| 1 | 256 pixels, interrupt cycle | 558 |
| 2 | Status in handler | `$02` |
| 3 | 352 pixels, interrupt cycle | 550 |
| 4 | 512 pixels, interrupt cycle | 563–564 |

**17 – COLLISION TIME** measures a one-pixel collision in row 64 from the same reference. A range allows for the CPU phase at power-on.

| # | Check | Expected |
|---|---|---|
| 1–2 | 256 pixels, x = 0, interrupt cycle and status | 588, `$01` |
| 3 | 256 pixels, x = 255 | 928 |
| 4–5 | 352 pixels, x = 1 and 351 | 573–574, 923–924 |
| 6–7 | 512 pixels, x = 1 and 511 | 579, 919 |

**18 – PIXEL STEPS** moves the contact right by one dot at a time. At 256 pixels, the contact follows the row 64 raster request by 399 + 4x master clocks. Every three pixels add four CPU cycles. The three values in each row are the three power-on alignments, in the same order throughout. The observations at 64 and 65 select one column for all sixteen checks.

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

**19 – TWO CONTACTS** puts contacts with two different sprites at x = 59 and 90 in row 64. Each pair reads status at the indicated cycle from the row 64 raster request, then again after the second contact. A read that clears a set flag can also swallow a contact during the last clocks of the read.

| # | Check | Expected |
|---|---|---|
| 1–2 | Cycle 225, well between contacts | `$01`, `$01` |
| 3–4 | Cycle 251, just before the second contact | `$01`, `$01` |
| 5–6 | Cycle 253, the second contact falls in the clearing interval | `$01`, `$00` |
| 7–8 | Cycle 254, both contacts have already set the same flag | `$01`, `$00` |
| 9–10 | Cycle 253 again with the first contact removed. The read finds no flag to clear | `$00`, `$01` |

**20 – ENABLE LIMIT** enables the collision interrupt around the single contact at x = 90. The deadline is 759 master clocks after the raster request for row 64.

| # | Check | Expected |
|---|---|---|
| 1–2 | CR write ends at cycle 200 or 252 | `$01` each |
| 3 | CR write ends at 253 | `$00` |
