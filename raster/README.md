# raster

The raster interrupt and the vertical blank interrupt of the HuC6270: the rows in which they come, their exact cycles, and the last cycle in which a program can change them. The documentation is in [The raster interrupt](../docs/huc6270.md#63-the-raster-interrupt) and [The vertical blank](../docs/huc6270.md#64-the-vertical-blank).

The times are CPU cycles from the raster interrupt of a row. A line has 455 of them. The row 0 has the value 64 in RCR. If ROW TO ROW fails, check raster timing before investigating SYNC in other ROMs.

**1 – ROW TO ROW**: time from the raster interrupt of the row 100 to the one of another row.

| # | Check | Expected |
|---|---|---|
| 1 | Row 101 | 455 |
| 2 | Row 102 | 910 |
| 3 | Row 110 | 4550 |

**2 – FIRST AND LAST**: which values of RCR give an interrupt. The bit 2 of the status is read after two frames. The count of the rows does not stop at the end of the picture.

| # | Check | Expected |
|---|---|---|
| 1 | 64, the row 0 | `$04` |
| 2–3 | 63 and 0 | `$00` each |
| 4 | 288, the line after a picture of 224 rows | `$04` |
| 5–6 | 325 and 326, with a frame of 262 lines | `$04`, `$00` |
| 7–8 | 326 and 327, with a frame of 263 lines | `$04`, `$00` |

**3 – FRAME LINES**: from the row 250 to the row 10 of the next frame.

| # | Check | Expected |
|---|---|---|
| 1 | Frame of 262 lines: 22 lines | 10010 |
| 2 | Frame of 263 lines: 23 lines | 10465 |

**4 – FLAG AND ENABLE**: the flag in the status.

| # | Check | Expected |
|---|---|---|
| 1–2 | After the interrupt, and in a second read | `$04`, `$00` |
| 3 | A row that passes while the interrupt is disabled in CR. The program enables it later in the same row, but it has been lost | `$00` |

**5 – NO REPEAT**: the VDC compares the row once in each line.

| # | Check | Expected |
|---|---|---|
| 1 | The interrupt of the row 101 | `$04` |
| 2 | RCR written again with the row 101 during that row | `$00` |
| 3 | RCR with a row that has already passed | `$00` |

**6 – EVERY ROW**: a handler that asks for the next row each time.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts in 20 rows | `$14` |

**7 – BLANK LINE**: the interrupts in the line after the picture, from the row 220. The CPU phase at power-on determines which of the two cycles is observed.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of the row 224 | 1820 |
| 2 | Vertical blank interrupt, 99 or 100 cycles later | 1919–1920 |
| 3 | The status in its handler | `$20` |
| 4 | Vertical blank with a picture of 200 rows, from the row 196 | 1919–1920 |

**8 – BLANK, 352 PIX.**: the same with a picture of 352 pixels.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of the row 224 | 1820 |
| 2 | Vertical blank interrupt, 92 or 93 cycles later | 1912–1913 |

**9 – BLANK, 512 PIX.**: the same with a picture of 512 pixels.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of the row 224 | 1820 |
| 2 | Vertical blank interrupt, 106 or 107 cycles later | 1926–1927 |

**10 – BURST MODE**: with the background and the sprites disabled in the complete frame, the interrupts do not change.

| # | Check | Expected |
|---|---|---|
| 1 | From a row to the next one | 455 |
| 2 | Vertical blank interrupt, from the row 220 | 1919–1920 |

**11 – RCR DEADLINE**: a write to the low byte of RCR near the interrupt of the next row, which comes in the cycle 455. The table has the last cycle of the write. A write in the cycle 452 is in time, and in the cycle 453 it is late.

| # | Check | Expected |
|---|---|---|
| 1–3 | From another row to the next one, in the cycles 430, 452 and 453. A late write misses the interrupt | `$04`, `$04`, `$00` |
| 4–6 | From the next row to another one. A late write cannot stop the interrupt | `$00`, `$00`, `$04` |

**12 – RCR HIGH BYTE**: the same with the high byte.

| # | Check | Expected |
|---|---|---|
| 1–3 | From another row to the next one, in the cycles 430, 452 and 453 | `$04`, `$04`, `$00` |
| 4–5 | From the next row to another one, in the cycles 452 and 453 | `$00`, `$04` |

**13 – RASTER ENABLE**: a write to CR near the interrupt. A write that disables it has to be a little earlier than one that enables it, because the comparison is active [for one dot more](../docs/huc6270.md#63-the-raster-interrupt). If only the last checks fail, both writes have the same limit.

| # | Check | Expected |
|---|---|---|
| 1–3 | The write enables the interrupt in the cycles 430, 453 and 458 | `$04`, `$04`, `$00` |
| 4–5 | The write disables it in the cycles 452 and 456 | `$00`, `$04` |
| 6 | The write enables it in the cycle 454, still in time in all the power-ons | `$04` |
| 7 | The write disables it in the cycle 455, already too late | `$04` |
| 8 | Two runs joined with OR: the write disables it in 454, and enables it in 455. In every power-on at least one of them gives the flag | `$04` |

**14 – BLANK ENABLE**: the same with the vertical blank, which comes 99 or 100 cycles after the raster interrupt of the row 224. The checks read the bit 5 of the status.

| # | Check | Expected |
|---|---|---|
| 1–3 | The write enables the interrupt in the cycles 80, 98 and 100 | `$20`, `$20`, `$00` |
| 4–5 | The write disables it in the cycles 98 and 100 | `$00`, `$20` |
