# vram

Unless specified, use a 256-pixel display without sprites. Row trials start at cycle 200 from the raster interrupt for row 100. Blank trials use row 232. The operation that submits a request can finish before the VDC does. The next dependent access exposes the stall.

### Reading a total

[The wait routine](../shared/waits.asm) subtracts each timed result from the corresponding no-wait interval and sums the differences in fast CPU cycles.

Each start moves by one fast cycle. At four master clocks per dot in mode 0, eight starts spaced three master clocks apart cover all eight positions of the slot pattern.

A total of 20 means 2.5 cycles per start on average. Shifting every slot by the same amount can leave that total unchanged. Compare BUSY TIME separately to distinguish the busy interval from the CPU release point.

### How WRITE sets CPU DELAY

The first WRITE total selects a delay column. Tables give totals in CPU cycles for delays of 0 / 1 / 2 / 3 / 4 master clocks. Column 4 supplies an upper bound only. Some limits are calculated. They do not establish which console revision has a given delay.

| System | First WRITE total | Delay | Accepted totals in subsequent CHECK_DELAY rows |
|---|---:|---:|---|
| PC Engine | 20 | 0 | Column 0 only |
| PC Engine | 21–23 | 1 | Column 0 through 2 |
| PC Engine | 24–25 | 2 | Column 1 through 3 |
| PC Engine | 26–31 | 3 | Column 2 through 4 |
| SuperGrafx | 23 | 1 | Column 1 only |

Other totals fail. The fallback is column 0 on PC Engine and column 1 on SuperGrafx. Single waits that use CHECK_WAIT allow one extra cycle at the upper end when the PC Engine selects a nonzero delay. The ROM stores the selected delay at `$220F`.

Short waits need special care. For a start with no initial stall, tests 4 and 5 allow less delay than the constant-offset calculation. Test 6 uses the full column delay. Adding the same fixed offset to every start can therefore miss a limit even after calibration.

For example, after a first WRITE total of 23 on PC Engine, READ accepts 31 through 36 inclusive. A total of 37 displays EXP 36. On SuperGrafx the same WRITE total leaves READ fixed at 33.

## 1. ONE WRITE

Each trial completes one word in VWR while no VRAM request is pending. The test adds the CPU waits from four starts in row 100, each one CPU cycle later, first in mode 0 and then in mode 3.

Both totals must be zero because the instruction that submits a request does not wait for it, even when mode 3 has no free slot. A nonzero total means the CPU stalls on submission instead of on the next VRAM access.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts in mode 0 | 0 |
| 2 | Total of 4 starts in mode 3, in which the request itself needs a long time | 0 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_one`](vram.asm#L86)

## 2. WRITE

`ST2` commits a VWR word. The following `ST1` writes the next low byte and waits for that word to finish. Sum eight starts in mode 0, first on row 100 and then in blanking. The CPU gets a slot every two dots in both regions.

Check 1 selects the delay column on PC Engine. Check 2 uses the resulting limits. Two passing totals can differ within those limits.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 8 starts in a row | 20 / 23 / 25 / 28 / 31 |
| 2 | Total of 8 starts in the blank. In this mode it is the same | 20 / 23 / 25 / 28 / 31 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_write`](vram.asm#L144)

## 3. READ

Write MARR high with `ST2`, then change MARR low with `ST1`. The latter waits for the prefetch. Repeat the two eight-start sweeps from WRITE.

A read releases the CPU one dot later than a write in the same slot. If WRITE passes but both READ totals miss by a similar amount, check that extra dot and the rounding to a CPU cycle.

| # | Check | Expected |
|---|---|---|
| 1–2 | Total of 8 starts, in a row and in the blank | 31 / 33 / 36 / 39 / 41 each |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_read`](vram.asm#L217)

## 4. WORK BETWEEN

This test repeats row 100 access pair from WRITE with one or two `NOP` instructions between the accesses. The VDC keeps processing the request during those 2 or 4 cycles, so the remaining wait gets shorter.

All eight starts in this sweep should run without a wait when four cycles separate the accesses. Totals close to WRITE suggest that the request advances only while the CPU is stalled. A very short wait may not include the complete CPU delay.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 8 starts with 2 cycles between them | 5 / 7 / 8 / 10 / 12 |
| 2 | Total of 8 starts with 4 cycles between them | 0 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_gap`](vram.asm#L226)

## 5. WRITE, 512 PIX.

Tests 5 and 6 use HSR `$0B05` and HDR `$033F`. This test repeats WRITE on row 100 in mode 0 at 512 pixels. A dot lasts two master clocks, so the two-dot slot period is four clocks and four starts cover all its positions.

The request finishes before the second access needs to wait in most positions. A high total suggests that slot spacing or latency still uses the 256-pixel dot length.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts | 0 / 1 / 1 / 1 / 2 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_write_512`](vram.asm#L250)

## 6. READ, 512 PIX.

This test runs the MARR access pair from READ in row 100 at 512 pixels in mode 0. Four starts cover the four-clock slot period.

The extra dot of a read now lasts only two master clocks, so its cost is smaller than at 256 pixels but still visible. If WRITE, 512 PIX. passes and this total is wrong, check whether the read delay scales with the dot clock.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts | 2 / 3 / 5 / 6 / 7 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_read_512`](vram.asm#L257)

## 7. MODES 1 AND 2

In modes 1 and 2, the CPU gets one slot every eight dots while the VDC reads the background. The test measures the WRITE and READ access pairs in row 100 and adds 32 starts, one for each master clock of the slot period at 256 pixels.

Both modes must give the same totals. With delay 0, a write total near 80 instead of 208 suggests that the CPU still gets a slot every two dots.

| # | Check | Expected |
|---|---|---|
| 1 | Write in mode 1 | 208 / 219 / 229 / 240 / 251 |
| 2 | Read in mode 1 | 293 / 304 / 315 / 325 / 336 |
| 3 | Write in mode 2 | 208 / 219 / 229 / 240 / 251 |
| 4 | Read in mode 2 | 293 / 304 / 315 / 325 / 336 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_mode1`](vram.asm#L272)

## 8. 1 AND 2, BLANK

This test repeats the mode 1 and mode 2 access pairs on line 232, in vertical blank. With no background reads, slots return to one every two dots and eight starts cover the period. Write totals match mode 0.

Read totals are higher because the CPU continues two dots after the write release point instead of one. High write totals suggest that the eight-dot slot spacing remains active during blank.

| # | Check | Expected |
|---|---|---|
| 1–2 | Mode 1, total of 8 starts, write and read | 20 / 23 / 25 / 28 / 31, 41 / 44 / 47 / 49 / 52 |
| 3–4 | Mode 2, the same | 20 / 23 / 25 / 28 / 31, 41 / 44 / 47 / 49 / 52 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_mode1_blank`](vram.asm#L286)

## 9. MODE 3 BLANK

This test measures the WRITE and READ access pairs in mode 3 on line 232, in vertical blank. The CPU gets one slot every four dots when the VDC is not reading the background or sprites.

Sixteen starts cover the 16-clock period at 256 pixels. If both totals are wrong, check slot spacing and the longer mode 3 release latency. If only the read is wrong, check its two extra dots.

| # | Check | Expected |
|---|---|---|
| 1–2 | Total of 16 starts, write and read | 147 / 152 / 157 / 163 / 168, 189 / 195 / 200 / 205 / 211 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_mode3_blank`](vram.asm#L300)

## 10. MODE 3 BURST

The test disables the background and sprites for more than a complete frame, then measures the mode 3 WRITE access pair in row 100 from 16 starts.

In burst mode the VDC reserves no time for either layer, so the total must match MODE 3 BLANK. A much larger total means the display row still blocks CPU access as if the background were active.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 16 starts of a write in a row | 147 / 152 / 157 / 163 / 168 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_mode3_burst`](vram.asm#L309)

## 11. MODE 3 ROW

A mode 3 write in row 100 waits until the VDC finishes reading the background. Starting 100 cycles later must shorten the wait by 100 cycles because both requests finish at the same point in the line.

An equal error in both checks points to the end of the background reads or the release latency. The ranges cover both consoles and all power-on alignments. With an unusual `CPU DELAY`, the ROM accepts one extra cycle for each nonzero single wait here and in tests 12, 14, 15 and 16.

| # | Check | Expected |
|---|---|---|
| 1 | Wait of a write | 232–233 |
| 2 | The same 100 cycles later | 132–133 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_mode3`](vram.asm#L321)

## 12. WHO WAITS

Each trial leaves a VWR write pending in row 100 in mode 3, then makes one kind of access. Writes to MAWR, MARR and VWR and reads of the data port must wait for the pending word.

Their waits differ slightly because each access reaches the port at a different time, but all are released by the same request. A status read, a register selection and both bytes of BXR must not wait. A stall there means that a port unrelated to VRAM was blocked.

| # | Check | Expected |
|---|---|---|
| 1–3 | MAWR low, MAWR high and MARR low | 227–228 each |
| 4 | Data, high byte | 232–233 |
| 5–6 | Reads of the data, low and high | 231–232 each |
| 7–9 | A read of the status, a write of the register number, and both bytes of BXR. They do not use the VRAM | 0 each |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_who`](vram.asm#L341)

## 13. PORT READS

With VWR selected, reading the high data byte requests the next word and the following low-byte read must wait for it. The first total adds eight mode 0 starts. The same reads with BXR selected must not stall. This check alone cannot show whether a request was made.

The last check requests a read through MARR in mode 3, then reads the data port with MARR still selected. That access must not wait even though the request is pending. The test does not check the byte it returns.

| # | Check | Expected |
|---|---|---|
| 1 | Read of the high byte and then of the low byte, total of 8 starts | 20 / 23 / 25 / 28 / 31 |
| 2 | Same reads with BXR selected, eight starts | 0 |
| 3 | A read of the data after MARR, while the register 1 is selected, in mode 3 | 0 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_ports`](vram.asm#L400)

## 14. SPRITE TIME

The test stacks 8 and then 12 sprites of 16 × 16 pixels at SAT X = 64 (screen x = 32) across row 100 and measures one mode 3 write. Sprite reads follow the background and take four dots for each 16-pixel cell, so they extend the wait beyond MODE 3 ROW.

The four extra sprites must delay the CPU by about 21 more cycles. If MODE 3 ROW passes but the difference between these checks is wrong, look at the time reserved for each cell.

| # | Check | Expected |
|---|---|---|
| 1 | 8 sprites in the row | 281–282 |
| 2 | 12 sprites | 303–304 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_sprites`](vram.asm#L431)

## 15. HIDDEN SPRITES

The test repeats the wait for eight sprites when none can be seen. The first check disables the sprite layer in CR while the background stays on. The second enables the layer but puts every sprite completely past the left edge.

Both waits must match the first check of SPRITE TIME. A result near 232 cycles means the emulator removes sprite time based on visibility instead of on the entries selected for the row.

| # | Check | Expected |
|---|---|---|
| 1 | 8 sprites, with the sprites disabled in CR | 281–282 |
| 2 | 8 sprites entirely off the left edge with the sprite layer enabled | 281–282 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_hidden`](vram.asm#L449)

## 16. HIDDEN LAYERS

The picture starts with the background enabled. In row 98 the CPU clears both layer bits in CR, and in row 100 it measures a mode 3 write. The wait must match the first check of MODE 3 ROW because the VDC has already reserved background time for the frame.

A much shorter wait means CR frees that time immediately. This test measures VRAM access only and cannot tell whether the pixels disappeared.

| # | Check | Expected |
|---|---|---|
| 1 | Wait of a write two rows later | 232–233 |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_layers`](vram.asm#L493)

## 17. MODE CHANGE

The CPU changes MWR from mode 0 to mode 3 in row 98. It then writes a word in row 100 of the same picture and reads status bit 6 after a delay of 100 cycles. The write must be finished because mode 0 is still active.

Repeating the write in the next picture must leave the bit set because mode 3 now blocks it. If the first check returns `$40`, the emulator applies MWR during the picture. The test does not locate the exact time of the change.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 6 of the status, read after a delay of 100 cycles following a write in the same picture. The write has finished, as in mode 0 | `$00` |
| 2 | The same in the next picture. The write waits, as in mode 3 | `$40` |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_change`](vram.asm#L506)

## 18. MODE LIMIT

Change VM at cycles 95 and 103 from the raster interrupt for row 224. In the 256-pixel model the last write in time ends at cycle 98 or 99. The two trials bracket the change without selecting one of those cycles.

A write in row 100 of the next picture shows the active mode. Status bit 6 is still set after a delay of 40 cycles in mode 3 and clear in mode 0. A failure at only one cycle points to an early or late MWR latch.

| # | Check | Expected |
|---|---|---|
| 1–2 | From the mode 0 to the mode 3, at 95 and 103 | `$40`, `$00` |
| 3–4 | From the mode 3 to the mode 0, at 95 and 103 | `$00`, `$40` |

[Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [`test_mode_limit`](vram.asm#L561)

## 19. BURST LIMIT

The VDC samples the layer enables once per frame to select burst mode. Change CR at cycle 84 or 92 from the raster interrupt for row 236. At 256 pixels, the modeled deadline is master clock 132. Cycle 88 ends at 130–132 in the usual alignment range. A one-clock delay on writes can move the last usable cycle back to 87.

It enables the background again long before the picture. A mode 3 write in row 100 then shows the choice. Status bit 6 stays set in a normal frame and is clear in burst mode. Enabling only sprites before the limit must also select a normal frame.

| # | Check | Expected |
|---|---|---|
| 1 | Layers disabled at 84. The complete frame is in burst mode, although the background is enabled again before the picture | `$00` |
| 2 | Layers disabled at 92, too late | `$40` |
| 3 | Background enabled at 84, a normal frame | `$40` |
| 4 | Background enabled at 92, too late. The frame is in burst mode | `$00` |
| 5 | Only the sprites enabled at 84, and that is enough for a normal frame | `$40` |

[VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [`test_burst_limit`](vram.asm#L594)

## 20. BUSY TIME

Each check submits a mode 0 request in row 100 from eight consecutive CPU cycles, reads the VDC status after a fixed gap, and counts how often bit 6 is still set. Gaps of 0, 2 and 3 cycles follow a VWR write.

Gaps of 2, 3 and 4 follow a read requested through MARR, which finishes one dot later. The counts do not depend on `CPU DELAY` because the flag clears before the CPU can continue. If the wait totals pass but these counts fail, check when the flag clears.

| # | Check | Expected |
|---|---|---|
| 1–3 | A write, and 0, 2 or 3 cycles between it and the `LDA` of the status | 8, 2, 0 |
| 4–6 | A read, with the high byte of MARR, and 2, 3 or 4 cycles. A read takes one dot more | 6, 3, 0 |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_busy`](vram.asm#L634)
