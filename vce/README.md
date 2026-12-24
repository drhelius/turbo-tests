# vce

The HuC6260: palette access, the length of the lines and the frames, and changes of the dot clock in the middle of a line. The tests 1 to 6 need no exact timing. The documentation is in [HuC6260](../docs/huc6260.md).

**1 – COLORS**: four colors written in a row from the entry `$1C0`, and read again. A color has 9 bits, and the other 7 are read as 1.

| # | Check | Expected |
|---|---|---|
| 1–4 | `$111`, `$022`, `$133` and `$044` | `$FF11`, `$FE22`, `$FF33`, `$FE44` |

**2 – NEXT COLOR**: an access to the high byte goes to the next color, and an access to the low byte does not.

| # | Check | Expected |
|---|---|---|
| 1 | The low byte, the third time | `$11` |
| 2 | The low byte after one read of the high byte | `$22` |
| 3 | The color after two more reads of the high byte | `$FE44` |
| 4–6 | Write low bytes `$55`, `$66`, then high bytes `$00`, `$01`. Read three colors | `$FE66`, `$FF22`, `$FF33` |

**3 – LAST COLOR**: after the entry `$1FF` comes the entry `$000`.

| # | Check | Expected |
|---|---|---|
| 1–3 | Read three colors starting at `$1FF` | `$FE77`, `$FF2A`, `$FE88` |
| 4–5 | Select `$000` explicitly and read the two colors that wrapped | `$FF2A`, `$FE88` |

**4 – ADDRESS BYTES**: a program can write only one byte of the address.

| # | Check | Expected |
|---|---|---|
| 1 | Only the low byte, to the entry `$1C2` | `$FF33` |
| 2 | The low byte of the entry `$1C1` | `$22` |
| 3 | A new address before the high byte of that color is read | `$FE44` |
| 4 | Write address high byte `$FF` to switch from `$0C0` to `$1C0`. A result of `$FE55` means the low bank was read | `$FF11` |

**5 – HALF A COLOR**: each byte of a color changes when it is written, without the other one.

| # | Check | Expected |
|---|---|---|
| 1 | The color `$111` after a write of its low byte | `$FF99` |
| 2 | The color `$022` after a write of its high byte | `$FF22` |

**6 – BLOCK COPY**: `TIA` writes the complete palette, and `TAI` reads it.

| # | Check | Expected |
|---|---|---|
| 1 | OR of all byte differences, ignoring the unused high bits. Each of the 512 entries holds a distinct color | `$00` |
| 2 | The bits 1 to 7 of the first high byte | `$FE` |

**7 – LINE LENGTH**: a line has 455 CPU cycles with any dot clock. The time is measured between two raster interrupts.

| # | Check | Expected |
|---|---|---|
| 1–3 | Dot clock 0 with 256 pixels, 1 with 352 pixels and 2 with 512 pixels | 455 each |
| 4 | Dot clock 3. The dots move a little from one line to the next one | 454–456 |

**8 – 262 AND 263**: the bit 2 of the control register selects the lines of the frame. The time goes from the row 220 to the row 10 of the next frame.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 2 = 0: 52 lines | 23660 |
| 2 | Bit 2 = 1: 53 lines | 24115 |

**9 – 264 LINES**: the VCE looks at the bit in the line 255 of the frame. If it is 1, it looks again in the line 256. If then it is 0, the frame has 264 lines. The test changes the bit between both looks.

| # | Check | Expected |
|---|---|---|
| 1 | From 1 to 0: 264 lines | 24570 |
| 2 | The frame after it has 262 again | 23660 |
| 3 | From 0 to 1: the first look has already decided 262 | 23660 |

**10 – NEVER 265**: there is no third look.

| # | Check | Expected |
|---|---|---|
| 1–2 | From 1 to 0 and to 1 again, one or two lines later | 24570 each |

**11 – FRAME DEADLINE**: the last cycle of a write that arrives in time for each look, from the raster interrupt of the row 230.

| # | Check | Expected |
|---|---|---|
| 1–2 | From 1 to 0 in the cycles 55 and 56, for the first look: 262 or 264 lines | 23660, 24570 |
| 3–4 | From 1 to 0 in the cycles 510 and 511, for the second look: 264 or 263 lines | 24570, 24115 |
| 5–6 | From 0 to 1 in the cycles 55 and 56, for the first look: 263 or 262 lines | 24115, 23660 |

**12 – SAME CLOCK**: the VDC counts dots. Tests 12–14 write the VCE control twice, 48 fast cycles apart, and measure the next raster interrupt. Here both writes keep the current speed.

| # | Check | Expected |
|---|---|---|
| 1 | PC Engine / SuperGrafx. A SuperGrafx control write can restart the dot counter | 455 / 454–456 |

**13 – FASTER DOTS**: with faster dots the VDC gets to the end of the row sooner. The 48 cycles are 144 clocks: 36 dots of 4 clocks, 48 of 3 clocks or 72 of 2 clocks.

| # | Check | Expected |
|---|---|---|
| 1 | From the clock 0 to the clock 1: 12 dots more, 16 cycles sooner | 438–440 |
| 2–3 | From the clock 0 to the clocks 2 and 3: 36 dots more, 48 cycles sooner | 406–408 each |
| 4 | From the clock 1 to the clock 2: 24 dots more, 24 cycles sooner | 430–432 |

**14 – SLOWER DOTS**: with slower dots it gets there later.

| # | Check | Expected |
|---|---|---|
| 1 | From the clock 2 to the clock 0: 36 dots less, 24 cycles later | 478–480 |
| 2 | From the clock 2 to the clock 1: 24 dots less, 16 cycles later | 470–472 |
