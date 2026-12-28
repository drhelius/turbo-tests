# geometry

The HuC6270 divides a line into HDS, HDW, HDE and HSW. It loads each length when that part starts. The same applies to the [four vertical parts](../docs/huc6270.md#6-vertical-timing). Each horizontal unit is eight dots and each vertical unit is one row. The length is the register value plus one.

Times are decimal fast CPU cycles from the raster interrupt for the named row. A normal line takes 455 cycles. A range allows for different power-on alignments. Status `$04` means the raster flag was set and `$00` means it was clear. NONE means there was no interrupt before the finite observation window ended. See [lines that do not fit](../docs/huc6270.md#55-lines-that-do-not-fit) and the [clock sheets](../docs/README.md#13-clock-sheets).

**1 – DISPLAY WIDTH** changes HDW for row 101. Measure the interrupt for row 102 from row 100. At 256 pixels three characters take 32 cycles.

| # | Check | Expected |
|---|---|---|
| 1 | Normal width, 32 characters | 910 |
| 2 | 29 characters | 878 |
| 3 | 35 characters | 942 |

**2 – DISPLAY START** moves the display by changing HDS for row 101. Measure the same interval.

| # | Check | Expected |
|---|---|---|
| 1 | HDS = 0, two characters earlier | 888–889 |
| 2 | HDS = 5, three characters later | 942 |

**3 – TWO ROWS** reduces HDW to 11. The second display starts in dot 210 of the same line. Its raster request comes in dot 323.

| # | Check | Expected |
|---|---|---|
| 1 | Read the row 102 flag after the first short display | `$04` |
| 2 | Clear it and ask for row 103 in the same line | `$04` |
| 3 | Interrupt for row 103 measured from row 100 | 931–932 |
| 4 | Restore the normal width. Row 104 arrives after three physical lines | 1365 |

**4 – THREE ROWS** reduces HDW to 3. The three displays start in dots 34, 146 and 258. The last one ends in dot 290, the usual end of a single display.

| # | Check | Expected |
|---|---|---|
| 1 | Row 104 from row 100, after the three short displays | 910 |
| 2 | Row 105 after a normal display | 1365 |

**5 – CUT DISPLAY** extends HDW to 63 for row 101. Horizontal sync cuts the display in dot 10 of the next line. Its raster request comes in dot 27.

| # | Check | Expected |
|---|---|---|
| 1 | Row 102 from row 100 | 991–992 |
| 2 | The following row is back on the normal schedule | 1365 |

**6 – MISSING ROW** uses the same cut, then changes HDS for the next display. The comparison for the cut row is due in dot 26. If the next display starts earlier, the VDC loses the comparison and the row counter stays put.

| # | Check | Expected |
|---|---|---|
| 1 | HDS = 1, next display starts in dot 26. Read row 102 flag | `$04` |
| 2 | Row 103 from row 100, one character early | 1354–1355 |
| 3 | HDS = 0, next display starts in dot 18. Read row 102 flag at the same time | `$00` |
| 4 | Row 103 now takes one extra physical line | 1820 |

## Horizontal register deadlines

Tests 7–12 briefly change one field and put it back. The two write cycles straddle the deadline in all three phases. The result is the time of the row 102 interrupt measured from row 100. The write cycles in the tables are relative to the indicated row.

**7 – HDS LIMIT** raises HDS from 2 to 5 around the start of HDS in row 101.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 57, in time | 942 |
| 2 | Write ends at 59, late | 910 |

**8 – HDW LIMIT** raises HDW from 31 to 34 around the start of HDW in row 101.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 89, in time | 942 |
| 2 | Write ends at 91, late | 910 |

**9 – HDE LIMIT** sets HSW to 1 and briefly reduces HDE to 0. If the write arrives in time, a second display starts in dot 338, just before sync cuts it.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 430 of row 100, in time | 536–537 |
| 2 | Write ends at 432, late | 910 |

**10 – HSW LIMIT** sets HDE to 0 and briefly reduces HSW from 2 to 1. This gives the same short sequence by changing a different register.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 441 of row 100, in time | 536–537 |
| 2 | Write ends at 443, late | 910 |

**11 – LATCHES 352** uses three master clocks per dot. Decrease each length by two characters, one field per trial, in row 101.

| # | Check | Expected |
|---|---|---|
| 1–2 | HDS at 52 and 54 | 894, 910 |
| 3–4 | HDW at 84 and 86 | 894, 910 |

**12 – LATCHES 512** uses two master clocks per dot. Decrease each length by three characters in row 101.

| # | Check | Expected |
|---|---|---|
| 1–2 | HDS at 36 and 38 | 894, 910 |
| 3–4 | HDW at 100 and 102 | 894, 910 |

## Vertical register deadlines

Tests 13–16 use 263 lines. Each length is taken at the HDW edge in its own line. Writes at 544 and 546 are measured from the preceding row. For VSW and VDS, each trial adds three lines briefly and reads the row 0 flag four times. Each read clears it. The four samples fall before the normal start, just after it, just before the delayed start and just after it. Each trial starts from a settled frame.

**13 – VSW LIMIT** extends the vertical sync from three to six lines. The reference is row 234.

| # | Check | Expected |
|---|---|---|
| 1–4 | VSW write at 544, row 0 moves three lines | `$00`, `$00`, `$00`, `$04` |
| 5–8 | VSW write at 546, normal start | `$00`, `$04`, `$00`, `$00` |

**14 – VDS LIMIT** extends the wait before display from 24 to 27 lines. The reference is row 237.

| # | Check | Expected |
|---|---|---|
| 1–4 | VDS write at 544, row 0 moves three lines | `$00`, `$00`, `$00`, `$04` |
| 5–8 | VDS write at 546, normal start | `$00`, `$04`, `$00`, `$00` |

**15 – VDR LIMIT** temporarily sets VDR to 7. Watch for vertical blank from row 261.

| # | Check | Expected |
|---|---|---|
| 1 | Write at 544. The next picture has eight rows | 4649–4650 |
| 2 | Write at 546. The normal blank is outside the observation window | NONE |

**16 – VCR LIMIT** uses 168 display rows and briefly shortens VCR from 80 to 4. With only five lines after the display, the VDC can start another vertical sequence before the VCE sends vertical sync.

| # | Check | Expected |
|---|---|---|
| 1 | Write at 544 of row 166. The extra row 0 comes 34 lines later | 15470 |
| 2 | Write at 546. No extra row 0 in the window | NONE |

**17 – HEIGHT** checks VDR at two ordinary heights. VCR is 255, long enough for the VCE to interrupt it.

| # | Check | Expected |
|---|---|---|
| 1 | 100 rows, blank interrupt from row 96 | 1919–1920 |
| 2 | 232 rows, blank interrupt from row 220 | 5559–5560 |

**18 – TOO HIGH** requests more rows than fit in the frame. Vertical sync forces the display to end. Measure vertical blank from row 220 with VCR = 0.

| # | Check | Expected |
|---|---|---|
| 1 | 240 rows requested in a 262-line frame. Only 235 fit | 6924–6925 |
| 2 | 240 rows in 263 lines. Now 236 fit | 7379–7380 |
| 3–4 | 301 and 512 rows in 263 lines. The same limit applies | 7379–7380 each |

## Cut lines at the edges of the picture

Tests 19 and 20 use HSW = 27 and HDW = 109, so the horizontal sync cuts the display in every line. With HDS = 0 these lines [lose their raster events](../docs/huc6270.md#55-lines-that-do-not-fit), and with HDS = 1 they keep them. The frame has 263 lines.

**19 – CUT LAST ROWS** cuts the lines from the last rows to the blank. The vertical blank starts in its normal line even if the raster events are lost. Read the status three times: just before the blank, just after it, and again in the following line. The cycles are relative to the raster interrupt of row 224 in a normal picture, where the interrupt of the blank comes at 99–100.

| # | Check | Expected |
|---|---|---|
| 1–3 | HDS = 1, cut from row 222. Read at 76, 100 and 565 | `$00`, `$20`, `$00` |
| 4–6 | HDS = 0, cut from row 222. Read at 66, 90 and 555 | `$00`, `$20`, `$00` |
| 7–9 | HDS = 0, cut from row 216. Read at 66, 90 and 555 | `$00`, `$20`, `$00` |

**20 – CUT FIRST ROWS** cuts 33 lines from row 240, during the vertical sync, the wait before the display and the first rows. The [row counter](../docs/huc6270.md#62-the-rows-come-one-line-later) needs the raster event in the last line of VDS to restart. Measure the next raster interrupt from row 240.

| # | Check | Expected |
|---|---|---|
| 1 | HDS = 1, row 20. The counter restarts in its normal line | 19565 |
| 2 | HDS = 0, row 20. The counter does not restart, and does not reach 20 during the test | NONE |
| 3 | HDS = 0, row 250. The counter continues from the picture before, with 32 steps missing | 19110 |
