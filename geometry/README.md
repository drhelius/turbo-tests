# geometry

Horizontal fields count groups of eight dots. Vertical fields count lines. Each length is the field value plus one. Tests 7–16 change one field at a time around its sampling edge.

One line takes 455 fast cycles. Status bits `$04` and `$20` mark raster and vertical blank. NONE means the [observation window](../README.md#timing-windows) ended before the interrupt arrived.

The [shared video setup](../shared/video.asm#L12) uses MWR `$0010`, VSR `$1702`, VDR `$00DF`, VCR `$000C`, dot clock 0 and a 262-line frame.

Unless a case changes them, HSR and HDR are `$0202` and `$031F`. Count fast cycles from the first CPU boundary after the indicated raster request, one to three master clocks later.

At 352 pixels the ROM uses DCC 1 with HSR/HDR `$0303/$062B`. At 512 pixels it uses `$0B02/$053F` with DCC 2 unless specified otherwise.

## Display length and restart

Count the following positions from the raster interrupt for row 100. A register write ends at the cycle shown. A flag read is timed at the end of the load. HDR low sets HDW. HSR high sets HDS.

| Test | Temporary change | Return to normal |
|---|---|---|
| 1 | HDW write ends at 210 | Restore at 595 |
| 2 | HDS write ends at 215 | Restore at 600 |
| 3, flag checks | HDW write ends at 210. First status read ends at 756. Set RCR for row 103 by 780. | Restore HDW at 830 |
| 3 and 4, timed runs | Write HDW at 234 | Restore HDW at 835 or 875, respectively |
| 5 | Write HDW at 434 | Restore at 615 |
| 6 | Write HDS at 642 after extending HDW | Restore HDS at 1053. The flag read ends at 1066. |

### 1. DISPLAY WIDTH

The program changes HDW only for row 101, from 32 characters to 29 or 35, and restores it before the next row loads it. It measures the interrupt for row 102 from the one for row 100.

The raster event follows the end of the display, so three characters move it by 32 cycles at 256 pixels. If the result stays at 910, the event has a fixed place in the line or the new HDW was not loaded.

| # | Check | Expected |
|---|---|---|
| 1 | Normal width, 32 characters | 910 |
| 2 | 29 characters | 878 |
| 3 | 35 characters | 942 |

[Horizontal timing and sync](https://github.com/drhelius/turbo-tests/wiki/Horizontal) · [`test_width`](geometry.asm#L34)

### 2. DISPLAY START

Changing HDS moves the start of row 101 without changing its width. The end moves by the same distance, and the raster interrupt for row 102 follows it.

HDS = 0 brings it 16 dots forward, about 21.3 cycles, and HDS = 5 delays it by 24 dots, or 32 cycles. If test 1 passes and both results stay at 910, the start of the display does not depend on HDS.

| # | Check | Expected |
|---|---|---|
| 1 | HDS = 0, two characters earlier | 888–889 |
| 2 | HDS = 5, three characters later | 942 |

[Horizontal timing and sync](https://github.com/drhelius/turbo-tests/wiki/Horizontal) · [`test_start`](geometry.asm#L58)

### 3. TWO ROWS

With HDW = 11, one complete VDC line takes 176 dots, so two rows fit in one VCE line. The second display starts in dot 210, and its raster request comes in dot 323.

The program reads the flag for row 102, asks for row 103 in the same line and then measures when rows 103 and 104 arrive. If row 103 comes near 1365, the VDC allowed only one row per line.

| # | Check | Expected |
|---|---|---|
| 1 | Read row 102 flag after the first short display | `$04` |
| 2 | Clear it and ask for row 103 in the same line | `$04` |
| 3 | Interrupt for row 103 measured from row 100 | 931–932 |
| 4 | Restore the normal width. Row 104 arrives after three physical lines | 1365 |

[Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [`test_two`](geometry.asm#L76)

### 4. THREE ROWS

HDW = 3 shortens a complete VDC line to 112 dots, so three displays start in dots 34, 146 and 258. The last one ends in dot 290, where a single normal display also ends.

The interrupt for row 104 must therefore arrive at 910, the usual time of row 102. If test 3 passes and this one is a line late, look for a limit of two displays per line.

| # | Check | Expected |
|---|---|---|
| 1 | Row 104 from row 100, after the three short displays | 910 |
| 2 | Row 105 after a normal display | 1365 |

[Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [`test_three`](geometry.asm#L112)

### 5. CUT DISPLAY

With HDW = 63 in row 101, the display is still active when horizontal sync arrives. The sync cuts it in dot 10 of the next line, and its raster request comes in dot 27.

The interrupt for row 102 is late, but row 103 must return to its normal time. If both rows are late, the VDC finished the long display instead of cutting it. A normal 910 for row 102 means that the raster event ignored the cut.

| # | Check | Expected |
|---|---|---|
| 1 | Row 102 from row 100 | 991–992 |
| 2 | The following row is back on the normal schedule | 1365 |

[Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [`test_cut`](geometry.asm#L130)

### 6. MISSING ROW

After the same cut, the comparison for row 102 is due in dot 26. The program changes HDS so that the next display starts in dot 26 or in dot 18. In the first case the event survives.

In the second, the new display starts first, so the VDC loses the event and the row counter stays put. If row 103 does not move to 1820 with HDS = 0, the counter still advanced on the cut line.

| # | Check | Expected |
|---|---|---|
| 1 | HDS = 1, next display starts in dot 26. Read row 102 flag | `$04` |
| 2 | Row 103 from row 100, one character early | 1354–1355 |
| 3 | HDS = 0, next display starts in dot 18. Read row 102 flag at the same time | `$00` |
| 4 | Row 103 now takes one extra physical line | 1820 |

[Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [`test_missing`](geometry.asm#L148)

## Horizontal register deadlines

Tests 7–12 briefly change one field and put it back. The two write cycles straddle the deadline at every CPU alignment. The result is the time of row 102 interrupt measured from row 100. The write cycles in the tables are relative to the indicated row.

### 7. HDS LIMIT

The program raises HDS from 2 to 5 around the start of HDS in row 101, then restores it 75 cycles later. A write in time delays the display by three characters and row 102 interrupt by 32 cycles.

If both writes give 942, HDS is loaded too late. If both give 910, HDS did not load during the temporary change.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 57, in time | 942 |
| 2 | Write ends at 59, late | 910 |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_hds`](geometry.asm#L184)

### 8. HDW LIMIT

HDW changes from 31 to 34 around the start of the display in row 101. A write that ends at cycle 89 must add three characters, and one at 91 must leave the row unchanged.

HDW has a later limit than HDS because the VDC loads it when its own part starts. If test 7 passes but both writes here give 910, check whether both fields are loaded together.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 89, in time | 942 |
| 2 | Write ends at 91, late | 910 |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_hdw`](geometry.asm#L198)

### 9. HDE LIMIT

The program sets HSW to 1 and briefly reduces HDE from 3 to 0 at the end of row 100. A write in time ends the VDC line early enough for a second display to start in dot 338, just before sync cuts it.

That display brings row 102 interrupt forward to 536–537. If the early write gives 910, HDE did not load during the temporary change or the short second display did not count as a row.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 430 of row 100, in time | 536–537 |
| 2 | Write ends at 432, late | 910 |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_hde`](geometry.asm#L212)

### 10. HSW LIMIT

HDE stays at 0 while HSW changes briefly from 2 to 1. A write that ends at cycle 441 of row 100 produces the same short second display as test 9, but through a different register.

HSW starts one character after HDE here, so its limit comes later. If test 9 passes and this one fails, look at the moment when HSW is loaded instead of the handling of the cut display.

| # | Check | Expected |
|---|---|---|
| 1 | Write ends at 441 of row 100, in time | 536–537 |
| 2 | Write ends at 443, late | 910 |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_hsw`](geometry.asm#L227)

### 11. LATCHES 352

At 352 pixels, each dot takes three master clocks and the HDS and HDW limits move. The program reduces one field by two characters around its start in row 101, which brings row 102 interrupt forward by 16 cycles.

If tests 7 and 8 pass but this one fails, the limits may use fixed CPU cycles instead of the start of each part in dots.

| # | Check | Expected |
|---|---|---|
| 1–2 | HDS at 52 and 54 | 894, 910 |
| 3–4 | HDW at 84 and 86 | 894, 910 |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_352`](geometry.asm#L242)

### 12. LATCHES 512

The same test at 512 pixels uses two master clocks per dot and reduces HDS or HDW by three characters in row 101. A write in time brings row 102 interrupt forward by 16 cycles.

Here HDS lasts 12 characters, so the two limits are 64 cycles apart instead of 32. If only the HDW pair fails, check that its limit follows the length of HDS.

| # | Check | Expected |
|---|---|---|
| 1–2 | HDS at 36 and 38 | 894, 910 |
| 3–4 | HDW at 100 and 102 | 894, 910 |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_512`](geometry.asm#L272)

## Vertical register deadlines

Tests 13–16 use 263 lines. Each vertical field loads at the start of HDW, one line before that part appears on screen. Writes at 544 and 546 are measured from the preceding row.

For VSW and VDS, each trial adds three lines briefly and reads row 0 flag four times. Each read clears it. The four samples fall before the normal start, just after it, just before the delayed start and just after it. Each trial starts from a settled frame.

### 13. VSW LIMIT

The program extends vertical sync from three to six lines around the limit for VSW, then restores the register. VSW loads at the start of HDW in row 235.

Four status reads show whether row 0 comes at its normal time or three lines later. If both halves show the normal start, VSW did not load during the temporary change. If both show the delay, it loaded after the later write but before the restore.

| # | Check | Expected |
|---|---|---|
| 1–4 | VSW write at 544, row 0 moves three lines | `$00`, `$00`, `$00`, `$04` |
| 5–8 | VSW write at 546, normal start | `$00`, `$04`, `$00`, `$00` |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_vsw`](geometry.asm#L320)

### 14. VDS LIMIT

VDS changes from 23 to 26 around the end of vertical sync, which extends the wait before the display from 24 to 27 lines.

The write is measured from row 237, three lines after the VSW case, because each vertical part loads its own length when it starts. If test 13 passes and the early write here has no effect, check whether VSW and VDS are loaded together.

| # | Check | Expected |
|---|---|---|
| 1–4 | VDS write at 544, row 0 moves three lines | `$00`, `$00`, `$00`, `$04` |
| 5–8 | VDS write at 546, normal start | `$00`, `$04`, `$00`, `$00` |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_vds`](geometry.asm#L333)

### 15. VDR LIMIT

The program sets VDR to 7 around its load in row 262, one line before row 0, then restores 223. A write in time gives a picture of eight rows, with vertical blank 4649–4650 cycles after the interrupt for row 261.

A late write leaves the normal height, and its blank falls outside the observation window. NONE in the first check means that VDR did not load during the temporary change or that the short picture produced no blank.

| # | Check | Expected |
|---|---|---|
| 1 | Write at 544. The next picture has eight rows | 4649–4650 |
| 2 | Write at 546. The normal blank is outside the observation window | NONE |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_vdr`](geometry.asm#L368)

### 16. VCR LIMIT

With 168 display rows, the program shortens VCR from 80 to 4 around the end of the picture. A write in time leaves only five lines, so the VDC starts another vertical sequence before the VCE sends vertical sync.

The extra row 0 comes 34 lines after row 166. NONE in the first check means that VCR did not load during the temporary change or that the VDC waited for the VCE instead of starting again.

| # | Check | Expected |
|---|---|---|
| 1 | Write at 544 of row 166. The extra row 0 comes 34 lines later | 15470 |
| 2 | Write at 546. No extra row 0 in the window | NONE |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_vcr`](geometry.asm#L384)

## Picture height

### 17. HEIGHT

VDR sets the number of display rows as its value plus one. The program selects 100 and 232 rows, waits for a new frame and measures vertical blank from a row near the end.

VCR is 255, long enough for the VCE to interrupt it. An error of 455 cycles in both checks points to one row too many or too few. If only one height fails, check for a blank tied to a fixed line.

| # | Check | Expected |
|---|---|---|
| 1 | 100 rows, blank interrupt from row 96 | 1919–1920 |
| 2 | 232 rows, blank interrupt from row 220 | 5559–5560 |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [`test_height`](geometry.asm#L400)

### 18. TOO HIGH

Measure all four intervals from row 220.

VDR can request more rows than fit, but vertical sync ends the display and vertical blank still occurs. With VCR = 0, a request for 240 rows gives 235 in a 262-line frame and 236 in a 263-line frame.

Requests for 301 and 512 rows must stop at the same place as the second case. NONE there means that the blank waited for the complete VDR count or that its event was lost.

| # | Check | Expected |
|---|---|---|
| 1 | 240 rows requested in a 262-line frame. Only 235 fit | 6924–6925 |
| 2 | 240 rows in 263 lines. Now 236 fit | 7379–7380 |
| 3–4 | 301 and 512 rows in 263 lines. The same limit applies | 7379–7380 each |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [`test_high`](geometry.asm#L417)

## Cut lines at the edges of the picture

The cut-line results below apply to CoreGrafx. The same boundary cases have not been established separately on every console. Count from the named reference interrupt even after the row counter stops. Read times give the end of `LDA`. The timing model samples the status four master clocks earlier.

Tests 19 and 20 use HSW = 27 and HDW = 109, so the horizontal sync cuts the display in every line. With HDS = 0 these lines lose their raster events, and with HDS = 1 they keep them. The frame has 263 lines.

### 19. CUT LAST ROWS

The program cuts every line from row 222 or row 216 until the vertical blank. With HDS = 0 those lines lose their raster events, but the vertical counter still advances and the blank starts in its normal line. Three status reads place it just before, just after and one line later.

If only the HDS = 0 groups fail, check whether the vertical counter depends on raster events. The cycles are relative to the raster interrupt of row 224 in a normal picture, where the blank interrupt comes at 99–100.

| # | Check | Expected |
|---|---|---|
| 1–3 | HDS = 1, cut from row 222. Read at 76, 100 and 565 | `$00`, `$20`, `$00` |
| 4–6 | HDS = 0, cut from row 222. Read at 66, 90 and 555 | `$00`, `$20`, `$00` |
| 7–9 | HDS = 0, cut from row 216. Read at 66, 90 and 555 | `$00`, `$20`, `$00` |

[Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [`test_last`](geometry.asm#L469)

### 20. CUT FIRST ROWS

The program cuts 33 lines. The writes start in row 240 after the current display has loaded. The cuts span nominal rows 241–262 and 0–10 of the next frame.

The row counter needs the raster event in the last line of VDS to restart. When HDS returns to 2, the last pending comparison survives. That leaves 32 lost events across 33 cuts.

HDS = 1 keeps that event, and row 20 arrives normally. HDS = 0 loses it, so the counter continues from the previous picture and reaches 250 instead. `19565` in the second check means that the counter restarted without its event.

| # | Check | Expected |
|---|---|---|
| 1 | HDS = 1, row 20. The counter restarts in its normal line | 19565 |
| 2 | HDS = 0, row 20. The counter does not restart, and does not reach 20 during the test | NONE |
| 3 | HDS = 0, row 250. The counter continues from the picture before, with 32 steps missing | 19110 |

[Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [`test_first_rows`](geometry.asm#L494)
