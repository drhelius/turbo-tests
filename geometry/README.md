# geometry.pce — How the video controller counts rows and sets picture size

A [physical scanline](https://github.com/drhelius/turbo-tests/wiki/Horizontal#finding-the-display) and a display row usually coincide. They come from different chips. The HuC6260 video color encoder (VCE) supplies the dot clock and sends a horizontal sync signal once per scanline. The HuC6270 video display controller (VDC) counts dots to decide when to start and stop drawing. Its registers can describe a row much shorter or longer than the time available.

An emulator that advances the VDC by one row per scanline can draw a normal picture yet miss an interrupt when a game changes the width. This ROM deliberately fits multiple short displays into one scanline or lets sync interrupt a long one. It checks which rows the VDC counted by asking for interrupts at particular row numbers.

## Reading the measurements

In a normal picture, row 0 is the first row of the picture. The raster count continues past the last row until the next picture starts. For a raster interrupt, the program writes the target row plus 64 to the raster compare register (RCR).

The event for a row normally occurs near the end of the preceding scanline. Vertical blank marks the end of the picture. Either event can be timed directly or detected by reading VDC status. Reading clears the flags, including `$04` for raster and `$20` for blank.

Three raster interrupts four rows apart establish the time reference. Cycle 0 is the first fast CPU boundary after the last of those requests, one to three master clocks later. A time measured from row 100 therefore starts near the end of row 99. The alignment can change at power-on and accounts for the ranges below.

The program uses the return address saved by the CPU to count how many two-cycle no-operation instructions (`NOP`) fit before the target interrupt, then shifts the sequence by one cycle in a second run to resolve odd times.

One scanline lasts 455 fast CPU cycles, or 1,365 master clocks. Store and load times below refer to the end of the instruction. In the timing model, a status read includes events up to four master clocks before the load ends.

For a direct interrupt time, the earliest reportable cycle is the start of the final `NOP` sequence. A request already pending there gives that time, even if it arrived earlier. An event missed before the source was armed may have to wait for the next match or give `NONE`.

For example, in test 4 (THREE ROWS) the setup starts at cycle 200 and takes 680 cycles. The jump and the remaining work before the first `NOP` take 18 more. The first run can therefore report a time no earlier than `200 + 680 + 18 = 898`.

![From the raster reference at 0, setup starts at 200 and ends at 880. The first NOP starts at cycle 898 after an 18-cycle handoff.](interrupt-window.svg)

*The lower scale expands the handoff and shows the first NOPs if no interrupt intervenes. A request that arrives after the source is armed and stays pending until 898 gives the same result as one first seen at 898.*

The screen reports the first failing check (`#`), the observed result (`GOT`) and the expected result (`EXP`). Ranges include both ends. `SYNC` means the initial alignment failed. `NONE` means the target did not interrupt the sequence before it ended. Some tests expect that outcome because a normal frame puts the target far beyond the time being measured.

## Moving the end of a display

The default picture has 256 × 224 pixels in a 262-line frame, with VCE clock setting 0 and memory width register (MWR) `$0010`. Its vertical registers are VSR `$1702` for vertical sync count and start delay, VDR `$00DF` for display height and VCR `$000C` for the delay after the picture. Each horizontal field counts groups of eight dots, called characters.

A field value of 2 means three characters. At this speed a dot takes four master clocks and a CPU cycle takes three, so changing a field by three characters moves an event by 24 × 4 ÷ 3 = 32 cycles.

The horizontal sync register (HSR `$0202`) sets the horizontal sync count (HSW 2) and the start delay (HDS 2). The [horizontal display register](https://github.com/drhelius/turbo-tests/wiki/Latches#horizontal-fields) (HDR `$031F`) sets the width (HDW 31) and the end delay (HDE 3). Tests 1–12 measure interrupt times from row 100.

Count dots from the first dot that begins after sync. In the default setup HDS begins at dot 10. Its 24 dots put the start of HDW at 34. Add the width of 256 dots to reach the end at 290.

HDW times the **internal display interval**. The first pixel leaves the VDC 31 dots after that interval starts. The request for the next row comes 17 dots after it ends, while the VDC is still sending the last pixels of this row.

![HDW spans dots 34–289. Pixel 0 leaves at dot 65 and pixel 255 at dot 320. The next raster request comes at dot 307.](raster-output.svg)

*The right edges at 290 and 321 are exclusive. The VDC still has 14 pixels to send at dot 307, including pixel 255 at dot 320.*

### 1. DISPLAY WIDTH

**Does the raster request move with the end of HDW?**

The program times row 102 with the normal width, then shortens or lengthens row 101 by three characters. It writes HDW at cycle 210 and restores it at 595, after the VDC has read the temporary width.

Two normal lines take 910 cycles. The next comparison moves with the end of the display, so the shorter and longer widths subtract and add 32 cycles. A constant 910 suggests a fixed interrupt position or a missed width change.

| # | Width of row 101 | Cycles to row 102 |
|---|---|---|
| 1 | 32 characters | 910 |
| 2 | 29 characters | 878 |
| 3 | 35 characters | 942 |

### 2. DISPLAY START

**Does moving the start have the same effect as moving the end?**

The program changes HDS at cycle 215 and restores it at 600. Row 101 retains its width, so shifting the start also shifts the end and the interrupt for row 102.

Reducing HDS by two moves the event forward by 16 dots, about 21⅓ cycles. Increasing it by three delays the event by 32 cycles. If the interrupt only moves when the width changes, check how the display start contributes to the comparison time.

| # | Start of row 101 | Cycles to row 102 |
|---|---|---|
| 1 | HDS 0, two characters earlier | 888–889 |
| 2 | HDS 5, three characters later | 942 |

## When a scanline contains extra or unfinished displays

If the VDC finishes HDE and HSW before sync, it [starts another HDS](https://github.com/drhelius/turbo-tests/wiki/Cut-lines#short-lines) and can reach a second display on the same scanline. With long settings sync can interrupt a display. The next four tests distinguish a late raster event from an event lost entirely.

### 3. TWO ROWS

**Can two displays in one scanline produce two raster matches?**

Setting HDW to 11 gives 12 characters of display. Add 4 for HDE, 3 for HSW and 3 for HDS to get 22 characters, or 176 dots, between display starts. The second display starts at dot 210, ends at 306 and requests row 103 at 323, all before sync.

The program changes the width at CPU cycle 210 from the row 100 reference. It reads and clears the row 102 flag at cycle 756, selects row 103 by 780 and restores the width at 830. It then reads status again.

Separate timed runs change HDW at 234 and restore it at 835. The second display ends 16 dots beyond the normal endpoint, placing row 103 about 21⅓ cycles after the usual time of row 102. A result near 1365 would suggest only one row counted.

| # | Observation from row 100 | Expected |
|---|---|---|
| 1 | Status after the first short display, targeting row 102 | `$04` |
| 2 | Status after the second, targeting row 103 | `$04` |
| 3 | Interrupt for row 103 | 931–932 cycles |
| 4 | Interrupt for row 104 after normal width returns | 1365 cycles |

### 4. THREE ROWS

**Can the VDC count a third display before sync?**

The program writes HDW 3 at 234 and restores the normal width at 875. Each short row now takes 112 dots including blanking. The three displays start at dots 34, 146 and 258. The third ends at dot 290, after two complete short rows and 32 more display dots. That covers the same 256 dots as one ordinary display.

Row 104 should therefore arrive at the usual time of row 102. If two rows work but the third is late, check whether the implementation limits the number of displays in a scanline.

| # | Target after shortening the rows | Cycles from row 100 |
|---|---|---|
| 1 | Row 104, after three short displays | 910 |
| 2 | Row 105, after a normal display | 1365 |

### 5. CUT DISPLAY

**Does horizontal sync interrupt an overlong display?**

The ROM sets HDW to 63 at cycle 434 and restores it at 615. At the original dot speed, the requested 512 pixels cannot fit in one scanline. In the timing model, sync cuts the display at dot 10 of the next line. The raster request follows at dot 27, clock 110.

Row 102 comes about 82 cycles late. Row 103 should recover its usual time. If both remain late, see whether the VDC finished counting the full width before restarting.

| # | Target after the cut | Cycles from row 100 |
|---|---|---|
| 1 | Row 102 | 991–992 |
| 2 | Row 103 | 1365 |

### 6. MISSING ROW

**Can the next display start soon enough to cancel a raster event?**

The ROM uses the same width as test 5 but writes HDW at cycle 437 and restores it at 622. It changes HDS at cycle 642, restores it at 1053 and finishes reading status at 1066. It also times row 103 in separate trials. The results fit a [raster comparison two characters after the cut](https://github.com/drhelius/turbo-tests/wiki/Cut-lines#losing-a-raster-event), one dot before the request.

With HDS 1, the next HDW begins at dot 26, exactly when the comparison is due. With HDS 0 it begins at dot 18, eight dots too soon. If the event is lost, the row count also misses a step. A clear flag without the extra line of delay would suggest that the counter advanced anyway.

| # | Start delay and observation | Expected |
|---|---|---|
| 1 | HDS 1, status for row 102 | `$04` |
| 2 | HDS 1, row 103 one character early | 1354–1355 cycles |
| 3 | HDS 0, status for row 102 | `$00` |
| 4 | HDS 0, row 103 one line late | 1820 cycles |

## When the VDC reads each horizontal field

A temporary change only affects a row if it is present when the VDC reads that field. Each pair of trials moves the same write two cycles later. The pair straddles the deadline at all three CPU alignments.

The first should affect the picture and the second should miss. Every result measures row 100 to row 102. For writes timed from the normal row 101 reference, add 455 to get the cycle from row 100. For example, 57 in test 7 means cycle 512 from row 100.

### 7. HDS LIMIT

**When does the VDC read the start delay?**

The program changes HDS from 2 to 5 near the start of the delay in row 101, then restores it 75 cycles later. Using the new value adds three characters, or 32 cycles.

Two results of 942 suggest the VDC accepted even the later write. Two results of 910 suggest it missed both temporary values.

| # | Store cycle from row 101 | Row 100 to 102 in cycles |
|---|---|---|
| 1 | 57, new delay applies | 942 |
| 2 | 59, original delay remains | 910 |

### 8. HDW LIMIT

**Does the VDC take the width when HDW begins?**

The ROM changes HDW from 31 to 34 for 75 cycles in row 101. The two write times put the end of the store on opposite sides of the width load. Using the temporary value adds the same 32 cycles as test 7.

The normal three-character start delay puts the width decision 32 cycles after the HDS decision. If test 7 passes but neither write here works, check whether the implementation reads both fields together.

| # | Store cycle from row 101 | Row 100 to 102 in cycles |
|---|---|---|
| 1 | 89, wider display | 942 |
| 2 | 91, normal width | 910 |

### 9. HDE LIMIT

**When does the delay after drawing become fixed?**

The program sets HSW to 1 and briefly reduces HDE from 3 to 0 near the end of row 100. It restores HDE 25 cycles later. The shorter delay leaves just enough time to start a second display before sync cuts it.

From the end of HDW at dot 290, add 8 dots for HDE, 16 for HSW and 24 for HDS. The second display starts at dot 338. Its cut delays the request by 81⅔ cycles as in test 5, but the extra display saves a line.

That puts row 102 at 455 + 81⅔ cycles from row 100. If the early write gives 910, check both the HDE decision and whether the short display counted.

| # | Store cycle from row 100 | Cycles to row 102 |
|---|---|---|
| 1 | 430, extra display begins | 536–537 |
| 2 | 432, ordinary row count | 910 |

### 10. HSW LIMIT

**Does the VDC load HSW separately from the end delay?**

The ROM holds HDE at 0 and changes HSW from 2 to 1 for 25 cycles. The shorter width starts the same extra display at dot 338 as in test 9.

HDE 0 still lasts one character, about 11 cycles. That explains why the window moves from 430–432 to 441–443. If test 9 passes, check when HSW takes effect.

| # | Store cycle from row 100 | Cycles to row 102 |
|---|---|---|
| 1 | 441, shorter HSW count | 536–537 |
| 2 | 443, original HSW count | 910 |

### 11. LATCHES 352

**Do the start and width decisions move with the 352-pixel clock?**

The program selects VCE clock 1 with HSR `$0303` and HDR `$062B`. In row 101 it temporarily reduces HDS from 3 to 1 or HDW from 43 to 41.

Here a dot lasts one CPU cycle. Removing two characters saves 16 cycles, while the normal four-character start delay separates the two decisions by 32 cycles. Fixed deadlines copied from the 256-pixel setup would miss these pairs.

| # | Field and store cycles from row 101 | Row 100 to 102 in cycles |
|---|---|---|
| 1–2 | HDS at 52 and 54 | 894, 910 |
| 3–4 | HDW at 84 and 86 | 894, 910 |

### 12. LATCHES 512

**Does a longer start delay move the width decision farther away?**

At VCE clock 2 the program uses HSR `$0B02` and HDR `$053F` for 512 pixels. It reduces HDS from 11 to 8 or HDW from 63 to 60 in row 101.

Three removed characters save 16 CPU cycles at two master clocks per dot. The normal start delay now lasts 12 characters, or 64 cycles. A failure confined to the width pair suggests the decision did not follow that longer delay.

| # | Field and store cycles from row 101 | Row 100 to 102 in cycles |
|---|---|---|
| 1–2 | HDS at 36 and 38 | 894, 910 |
| 3–4 | HDW at 100 and 102 | 894, 910 |

## When the VDC reads each vertical field

In a normal picture, the [vertical sequence](https://github.com/drhelius/turbo-tests/wiki/Vertical#setting-the-height) has four parts, each lasting one more line than its programmed value unless vertical sync cuts it short. The vertical sync register (VSR) holds the VDC’s sync count (VSW) and the delay before the picture (VDS). The display height register (VDR) sets the visible row count. The vertical end register (VCR) sets the delay after the picture.

Tests 13–16 use 263-line frames. With VSR `$1702`, row 0 appears on frame line 25. The raster request for row r comes on line `(24 + r) mod 263`. For example, the request for row 234 comes on line 258, two lines before vertical sync starts.

These tests change one field at cycle 544 or 546 from a chosen reference row and restore it 45 cycles later. Subtracting one line puts those writes at 89 and 91 of the following row, the same pair used for HDW. The results suggest the VDC reads each vertical field at the start of HDW, one line before the change appears.

### 13. VSW LIMIT

**Can a brief change to VSW postpone row 0?**

In tests 13 and 14 each trial waits for the frame timing to settle. From row 234 the ROM changes VSW from 2 to 5. This extends the VDC’s VSW count from three lines to six. The test measures when row 0 follows, leaving the duration of the external sync pulse unknown.

The program requests row 0 and reads status just before and after the normal start, then just before and after the delayed start. Each read clears the flag.

An early write moves the flag to the fourth read. A late write leaves it at the second. The expected load is in row 235. Two normal starts suggest both writes missed the load. Two delayed starts suggest the load came after the later write but before the restore.

| # | Store cycle from row 234 | Four status reads |
|---|---|---|
| 1–4 | 544, row 0 delayed three lines | `$00`, `$00`, `$00`, `$04` |
| 5–8 | 546, normal row 0 | `$00`, `$04`, `$00`, `$00` |

### 14. VDS LIMIT

**Does the VDC load the start delay separately from VSW?**

The program changes VDS from 23 to 26, extending the delay from 24 to 27 lines. It times the writes from row 237, three lines later than in test 13 because the VDC normally counts three VSW lines before loading VDS.

Four status reads surround the normal and delayed starts of row 0. If only the normal start appears, check whether the VDC read both halves of VSR at the earlier sync decision.

| # | Store cycle from row 237 | Four status reads |
|---|---|---|
| 1–4 | 544, row 0 delayed three lines | `$00`, `$00`, `$00`, `$04` |
| 5–8 | 546, normal row 0 | `$00`, `$04`, `$00`, `$00` |

### 15. VDR LIMIT

**How late can software give the next picture a different height?**

From row 261 the program briefly replaces VDR 223 with 7. If the VDC reads that value in row 262, the next picture lasts eight rows. The ROM times vertical blank.

Two lines to row 0 plus eight displayed lines give 4,550 cycles. At this width vertical blank follows the raster reference for row 8 by 299 master clocks, or 99–100 fast cycles.

With the normal height the event falls outside the measurement window, so `NONE` is expected only for the late write. If it also appears for the early write, check the VDR load and whether the short display produced a blank.

| # | Store cycle from row 261 | Cycles to blank from row 261 |
|---|---|---|
| 1 | 544, eight display rows | 4649–4650 |
| 2 | 546, 224 display rows | NONE |

### 16. VCR LIMIT

**Can the VDC start another picture before the next vertical sync from the VCE?**

The ROM programs 168 display rows and briefly shortens VCR from 80 to 4. It times the next row 0 from row 166. A short end delay lets the VDC finish its own vertical sequence before the VCE starts a new frame.

The VDC counts two remaining display rows, five VCR lines, three VSW lines and 24 VDS lines. That totals 34 lines. No new sync pulse is needed for this restart. With the original delay the extra row 0 never appears in the observation window. If both trials give `NONE`, check whether the VDC loaded the short VCR and restarted without waiting for sync.

| # | Store cycle from row 166 | Cycles to row 0 from row 166 |
|---|---|---|
| 1 | 544, five end lines | 15470 |
| 2 | 546, original end delay | NONE |

## How much of the picture fits?

These tests hold the height steady for each measurement. The first leaves room for the programmed rows. The second asks for more rows than the physical frame can hold.

### 17. HEIGHT

**Does vertical blank follow the selected number of display rows?**

The program sets VCR to 255 to prevent an early restart, selects VDR 99 or 231 and waits for the setting to settle. It measures blank from a row near the end of each picture.

The intervals should be four or twelve lines plus 99–100 cycles. A consistent error of 455 cycles suggests the row count is off by one. A failure at only one height can indicate a fixed blank line.

| # | Programmed height and reference | Cycles to blank |
|---|---|---|
| 1 | 100 rows, from row 96 | 1919–1920 |
| 2 | 232 rows, from row 220 | 5559–5560 |

### 18. TOO HIGH

**What ends the picture when the programmed height cannot fit?**

The ROM sets VCR to zero, requests 240 rows and times blank from row 220 in both frame lengths. The VDC’s VSW and VDS counts use 27 lines, leaving room for 235 or 236 rows.

With the longer frame the program also requests 301 and 512 rows. Vertical sync still ends the picture at the same point. The interrupt locates blank without establishing whether the last counted row is visible. `NONE` suggests the implementation waited for the full height or lost the blank event.

| # | Requested rows and physical frame | Cycles to blank from row 220 |
|---|---|---|
| 1 | 240 in 262 lines, 235 fit | 6924–6925 |
| 2 | 240 in 263 lines, 236 fit | 7379–7380 |
| 3–4 | 301 and 512 in 263 lines, 236 fit | 7379–7380 each |

## Interrupting rows at the picture boundaries

The last two tests use a 263-line frame and make horizontal sync cut every affected display by setting HSW to 27, HDW to 109 and HDE to 1. As in test 6, HDS 1 preserves the raster event while HDS 0 can lose it. These boundary results come from CoreGrafx hardware. They have not been established separately for every model.

### 19. CUT LAST ROWS

**Can vertical blank arrive on schedule while the raster count falls behind?**

Starting in row 221 or 215, the ROM changes the horizontal settings for the remaining rows. It reads status before blank, just after blank and 465 cycles after the second read. The last gap includes 455 cycles of delay, four to save the previous result and six for the next load.

The cycles below count from where row 224 would have interrupted in a normal picture, even when that event is missing. In the normal picture the blank request follows by 99–100 cycles.

The vertical sequence can still advance when drawing starts, even if a later raster comparison is lost. The shorter start delay moves blank earlier within its line. If only the HDS 0 trials fail, check whether vertical timing depends on the raster count.

| # | First affected row and status read cycles | Full status in order |
|---|---|---|
| 1–3 | HDS 1 from row 222, at 76, 100 and 565 | `$00`, `$20`, `$00` |
| 4–6 | HDS 0 from row 222, at 66, 90 and 555 | `$00`, `$20`, `$00` |
| 7–9 | HDS 0 from row 216, at 66, 90 and 555 | `$00`, `$20`, `$00` |

### 20. CUT FIRST ROWS

**Will the raster counter restart if it misses the event just before the picture?**

From row 240 the ROM applies the long display for 33 lines, covering nominal rows 241–262 and 0–10. It restores the normal settings and requests row 20 or 250. With HDS 1 the [counter restarts](https://github.com/drhelius/turbo-tests/wiki/Cut-lines#restarting-the-row-counter) and reaches row 20 after 23 + 20 = 43 lines.

Normally the comparison on line 23, the last line of the vertical start delay, prepares a restart. The next comparison on line 24 sets the count to zero. Row 0 appears on line 25. With HDS 0 the first comparison is lost and the old count continues.

Restoring HDS saves the final pending event, leaving 32 missed steps. Reaching 250 from 240 then takes 10 + 32 = 42 lines. A normal row 20 in check 2 would indicate an unconditional restart.

| # | Start delay and target | Cycles from row 240 |
|---|---|---|
| 1 | HDS 1, row 20 after the restart | 19565 |
| 2 | HDS 0, row 20 outside the window | NONE |
| 3 | HDS 0, row 250 on the continuing count | 19110 |
