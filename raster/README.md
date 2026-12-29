# raster

Cycle 0 is the fast CPU cycle in which the CPU takes the raster interrupt for the named row. The [timing routine](../shared/run.asm) aligns to that boundary, 1–3 master clocks after the VDC request.

A line takes 455 cycles. Row 0 compares against RCR = 64. If ROW TO ROW fails, check the line period, interrupt entry and instruction lengths before tracing SYNC failures elsewhere.

The [shared video setup](../shared/video.asm#L12) uses MWR `$0010`, VSR `$1702`, VDR `$00DF`, VCR `$000C`, dot clock 0 and a 262-line frame. Unless a case changes them, HSR and HDR are `$0202` and `$031F`.

## 1. ROW TO ROW

The program starts at cycle 200 of row 100 and requests the raster interrupt of row 101, 102 or 110. The intervals must be 455, 910 and 4550 cycles, so an error that grows with the distance shows a wrong line length.

The same error in all three points to the interrupt entry or the measurement. SYNC means the run failed to establish the four-line reference of 1820 cycles. Each check synchronizes separately.

| # | Check | Expected |
|---|---|---|
| 1 | Row 101 | 455 |
| 2 | Row 102 | 910 |
| 3 | Row 110 | 4550 |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_step`](raster.asm#L31)

## 2. FIRST AND LAST

Each check writes one RCR value, clears the status, and reads bit 2 after 240,000 cycles, slightly more than two frames. Row 0 has the value 64, and the count continues below a 224-row picture to 325 in a 262-line frame or 326 in a 263-line frame.

A miss at both 288 and 325 suggests that counting stops with the picture. If bit 8 is ignored, 288 aliases 32 and misses, but 325 aliases 69 and still matches. In a 262-line frame, 326 then aliases 70 and gives a false match. A flag at 63 or 0 means the counter has the wrong origin.

| # | Check | Expected |
|---|---|---|
| 1 | 64, row 0 | `$04` |
| 2–3 | 63 and 0 | `$00` each |
| 4 | 288, the line after a picture of 224 rows | `$04` |
| 5–6 | 325 and 326, with a frame of 262 lines | `$04`, `$00` |
| 7–8 | 326 and 327, with a frame of 263 lines | `$04`, `$00` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_range`](raster.asm#L65)

## 3. FRAME LINES

The program measures from the raster interrupt of row 250 to row 10 of the next frame, so the interval crosses the restart of the row counter.

It must be 22 lines or 10010 cycles with VCE control bit 2 clear, and 23 lines or 10465 cycles with it set. An error of 455 means one line too many or too few. The same result in both checks means bit 2 does not change the frame length.

| # | Check | Expected |
|---|---|---|
| 1 | Frame of 262 lines, 22 lines | 10010 |
| 2 | Frame of 263 lines, 23 lines | 10465 |

[Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [`test_frame`](raster.asm#L79)

## 4. FLAG AND ENABLE

With CPU interrupts disabled, the program reads the status twice after the event of row 101. The first read must give `$04` and the second `$00`.

It then lets row 102 start with the raster interrupt disabled in CR, enables it later in that row, and must read `$00`. `$04` in check 3 means the VDC kept the match while disabled or compared again after the enable.

These checks compare the whole status byte. An unrelated flag can also cause a failure.

| # | Check | Expected |
|---|---|---|
| 1–2 | After the interrupt, and in a second read | `$04`, `$00` |
| 3 | A row that passes while the interrupt is disabled in CR. The program enables it later in the same row, but it has been lost | `$00` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_flag`](raster.asm#L96)

## 5. NO REPEAT

After the event of row 101, the program writes the same value to RCR during that row and waits three lines. It then selects row 90, which has already passed, and waits three more.

Both later status reads must give `$00`. `$04` in check 2 means the write caused a second match in the same row. `$04` in check 3 means a passed row can still match in this frame.

These checks compare the whole status byte. An unrelated flag can also cause a failure.

| # | Check | Expected |
|---|---|---|
| 1 | The interrupt of row 101 | `$04` |
| 2 | RCR written again with row 101 during that row | `$00` |
| 3 | RCR with a row that has already passed | `$00` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_repeat`](raster.asm#L124)

## 6. EVERY ROW

The handler reads VDC status on every entry. The first 19 entries set RCR for the next row. Entry 20 writes 0 to end the chain. The count must be `$14`, or 20 interrupts.

A low count can indicate a lost request or a late RCR update. A high count suggests an extra entry. The count alone cannot show whether the interrupts were evenly spaced or had the right status.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts in 20 rows | `$14` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_every`](raster.asm#L150)

## 7. BLANK LINE

The program starts in row 220 of a 224-row picture and times the raster and vertical blank interrupts in separate runs. Row 224 must come after 1820 cycles, and the vertical blank 99 or 100 cycles later with a status of `$20`.

A 200-row picture timed from row 196 must give the same vertical blank interval. If only check 4 fails, the vertical blank does not follow the height set in VDR.

Check 3 compares the whole status byte. An unrelated flag can also cause a failure.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of row 224 | 1820 |
| 2 | Vertical blank interrupt, 99 or 100 cycles later | 1919–1920 |
| 3 | The status in its handler | `$20` |
| 4 | Vertical blank with a picture of 200 rows, from row 196 | 1919–1920 |

[Display timing tables](https://github.com/drhelius/turbo-tests/wiki/Timing-tables) · [`test_blank`](raster.asm#L198)

## 8. BLANK, 352 PIX.

The VCE selects its 352-pixel clock, with HSR at `$0303` and HDR at `$062B`. Row 224 must still come 1820 cycles after row 220, because the line length does not change.

Check 2 measures the interval from the reference raster event to vertical blank. At 352 pixels the last 92–93 cycles replace the 99–100 at 256 pixels. A fixed horizontal shift of the raster event cancels in check 1. If only check 2 fails, check both edges.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of row 224 | 1820 |
| 2 | Vertical blank interrupt, 92 or 93 cycles later | 1912–1913 |

[Display timing tables](https://github.com/drhelius/turbo-tests/wiki/Timing-tables) · [`test_blank_352`](raster.asm#L213)

## 9. BLANK, 512 PIX.

The VCE selects its 512-pixel clock, with HSR at `$0B02` and HDR at `$053F`. The raster interrupt of row 224 must stay 1820 cycles after row 220, and the vertical blank must follow 106 or 107 cycles later.

A result of 1919–1920 matches the 256-pixel interval. Compare both the raster and blank edges at this width. The difference alone cannot identify which one moved.

| # | Check | Expected |
|---|---|---|
| 1 | Raster interrupt of row 224 | 1820 |
| 2 | Vertical blank interrupt, 106 or 107 cycles later | 1926–1927 |

[Display timing tables](https://github.com/drhelius/turbo-tests/wiki/Timing-tables) · [`test_blank_512`](raster.asm#L225)

## 10. BURST MODE

The program clears the background and sprite bits of CR and waits 120,000 cycles, so the VDC enters burst mode. Later writes enable only the raster or the vertical blank interrupt.

The next row must still come after 455 cycles, and the vertical blank 1919 or 1920 cycles after row 220. If disabling the display stops line events, synchronization itself fails with SYNC. NONE means the run synchronized but the target interrupt never arrived.

| # | Check | Expected |
|---|---|---|
| 1 | From a row to the next one | 455 |
| 2 | Vertical blank interrupt, from row 220 | 1919–1920 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_burst`](raster.asm#L238)

## 11. RCR DEADLINE

The program changes the low byte of RCR near the raster interrupt of row 101, which comes at cycle 455. Each position is the cycle in which `STA` ends. Changing the match from row 150 to 101 catches the request at cycle 455 if the write ends at 430 or 452. A write ending at 453 misses it.

The opposite change must prevent it at 430 and 452 but not at 453. If only the 453 checks fail, the emulator accepts the write too late. If only the 452 checks fail, it closes too early.

| # | Check | Expected |
|---|---|---|
| 1–3 | From another row to the next one, at cycles 430, 452 and 453. A late write misses the interrupt | `$04`, `$04`, `$00` |
| 4–6 | From the next row to another one. A late write cannot stop the interrupt | `$00`, `$00`, `$04` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_rcr`](raster.asm#L289)

## 12. RCR HIGH BYTE

The low byte of RCR already selects row 101, and only the high byte changes. The value 1 selects a row beyond the end of the frame, and 0 selects row 101.

Clearing the byte with a write ending at 430 or 452 allows the match at 455. Ending at 453 is too late. Setting it at 452 prevents the match, but setting it at 453 cannot. Different limits from RCR DEADLINE suggest that the two bytes are applied at different times.

| # | Check | Expected |
|---|---|---|
| 1–3 | From another row to the next one, at cycles 430, 452 and 453 | `$04`, `$04`, `$00` |
| 4–5 | From the next row to another one, in the cycles 452 and 453 | `$00`, `$04` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_rcr_high`](raster.asm#L326)

## 13. RASTER ENABLE

The program enables or disables the raster interrupt in CR around cycle 455, with a 256-pixel picture. A write that ends at 454 can still enable it, but one that ends at 455 is too late to disable it.

The enable has the later limit because the comparison stays active for one more dot. Check 8 joins a disable at 454 and an enable at 455 with OR. If only this check fails, both writes share the limit of 454.

| # | Check | Expected |
|---|---|---|
| 1–3 | The write enables the interrupt in the cycles 430, 453 and 458 | `$04`, `$04`, `$00` |
| 4–5 | The write disables it in the cycles 452 and 456 | `$00`, `$04` |
| 6 | The write enables it in the cycle 454, still in time in all the power-ons | `$04` |
| 7 | The write disables it in the cycle 455, already too late | `$04` |
| 8 | Two runs joined with OR: the write disables it in 454, and enables it in 455. In every power-on at least one of them gives the flag | `$04` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_enable`](raster.asm#L367)

## 14. BLANK ENABLE

The program enables or disables the vertical blank interrupt near its event, 99 or 100 cycles after the raster interrupt of row 224. An enable that ends at 80 or 98 must set bit 5 of the status, and one at 100 must miss it.

A disable at 98 must prevent the flag, and one at 100 must not. `$20` in check 3 means a late enable still creates the event of that frame.

| # | Check | Expected |
|---|---|---|
| 1–3 | The write enables the interrupt in the cycles 80, 98 and 100 | `$20`, `$20`, `$00` |
| 4–5 | The write disables it in the cycles 98 and 100 | `$00`, `$20` |

[Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [`test_blank_enable`](raster.asm#L410)
