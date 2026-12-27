# vram

How long the CPU waits when it uses the VRAM. The VDC reads the background and the sprites from the same memory, and the CPU can use only the free slots. A request of the CPU waits for the next free slot, and the *next* access to the VRAM ports waits until that request has finished. The documentation is in [CPU access to the VRAM](../docs/huc6270.md#9-cpu-access-to-the-vram).

**How to read the numbers.** The slots are at fixed dots of the line, but the position of the CPU cycles between the dots changes in each power-on. So one single wait can have two or three values. To avoid it, a test makes the same access in several starts, each one a cycle later than the one before, and **adds all the waits**. In mode 0 at 256 pixels, the slots repeat every 8 master clocks. Eight starts spaced 3 clocks apart cover every position once. For example, a total of 20 in 8 starts means 2.5 cycles for each access. A different total points to the slot spacing, access latency or CPU release time. Moving the entire slot pattern can leave the total unchanged.

**The CPU delay.** After a wait, some consoles let the CPU continue some master clocks later, so their totals are higher. The busy flag of the VDC does not change with the delay in the measurements of the test 20. The test 2 estimates this delay from its first total. The ROM shows it below the list as `CPU DELAY`, and uses it to choose the limits of the other tests. In the tables, the five values are the ones of the delays 0 / 1 / 2 / 3 / 4. The last one is calculated, and it is only the upper limit of the delay 3. With the usual delay, which is 0 in a PC Engine and 1 in a SuperGrafx, the other tests expect exactly the totals of that column. With another delay, the totals of one console can be between two columns, so the ROM accepts all the totals from the column before to the column after it.

| CPU delay | WRITE | Seen in |
|---|---:|---|
| 0 | 20 | Two CoreGrafx and a Duo |
| 1 | 23 | SuperGrafx, one white PC Engine and one Shuttle |
| 2 | 25 | CoreGrafx II with another flash card |
| 3 | 28 | The same CoreGrafx II and card, with an adapter in the expansion port too |

The VDC stops the CPU with the line RDY. In a CoreGrafx, the voltage of this line falls quickly, but at the end of the wait it rises slowly through a resistor, and the CPU continues when it is high enough. More capacitance on the line makes it slower. This is the same console with one and two oscilloscope probes on RDY, of about 16 pF each one if the resistor has 4.7 kΩ:

| On RDY | Time constant of the rise | WRITE | CPU delay |
|---|---:|---:|---:|
| Nothing | Not measured | 20 | 0 |
| One probe | 175 ns | 23 | 1 |
| Two probes | 250 ns | 28 | 3 |

The totals can be between two columns, and they can change between runs. With one probe, READ gave 33 and then 34, and the first check of MODES 1 AND 2 gave 219 and then 226. The cause of the delay in the other consoles has not been measured.

**An emulator should give 0 in a PC Engine and 1 in a SuperGrafx.** The ROM also accepts 1, 2 and 3 in a PC Engine, so look at the number and not only at the total of passed tests. In a PC Engine the ROM shows 0 for the total 20 of WRITE, 1 for 21 to 23, 2 for 24 and 25, and 3 for 26 to 31. Any other total fails, and the ROM then uses the usual delay of the console. A console between the delays 0 and 1 could give 20 in WRITE and higher totals in other tests. The ROM can not distinguish it from an error of an emulator, so these tests fail.

Not all the values of the delays 2 and 3 have been read in a console. Some of them are calculated.

The picture has 256 pixels, and no sprites unless the test says it. "Row" is the row 100, from the cycle 200 after its raster interrupt, where the VDC reads the background. "Blank" is a line of the vertical blank.

**1 – ONE WRITE**: one write alone does not make the CPU wait, because nothing else was pending.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts in the mode 0 | 0 |
| 2 | Total of 4 starts in the mode 3, in which the request itself needs a long time | 0 |

**2 – WRITE**: `ST2` writes a word and `ST1` comes just after it, in the VRAM mode 0.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 8 starts in a row | 20 / 23 / 25 / 28 / 31 |
| 2 | Total of 8 starts in the blank. In this mode it is the same | 20 / 23 / 25 / 28 / 31 |

**3 – READ**: `ST2` writes the high byte of MARR, which asks for a read, and `ST1` comes just after it.

| # | Check | Expected |
|---|---|---|
| 1–2 | Total of 8 starts, in a row and in the blank | 31 / 33 / 36 / 39 / 41 each |

**4 – WORK BETWEEN**: the test 2 with other instructions between both accesses. The VDC works during that time, so the wait is shorter. A very short wait does not always have the complete delay.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 8 starts with 2 cycles between them | 5 / 7 / 8 / 10 / 12 |
| 2 | Total of 8 starts with 4 cycles between them | 0 |

**5 – WRITE, 512 PIX.** and the next test use a picture of 512 pixels. The dots have 2 clocks, so the slots come sooner.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts | 0 / 1 / 1 / 1 / 2 |

**6 – READ, 512 PIX.**

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts | 2 / 3 / 5 / 6 / 7 |

**7 – MODES 1 AND 2**: with these modes of MWR the CPU has only one slot every 8 dots while the VDC reads the background, so the totals need 32 starts.

| # | Check | Expected |
|---|---|---|
| 1 | Write in the mode 1 | 208 / 219 / 229 / 240 / 251 |
| 2 | Read in the mode 1 | 293 / 304 / 315 / 325 / 336 |
| 3 | Write in the mode 2 | 208 / 219 / 229 / 240 / 251 |
| 4 | Read in the mode 2 | 293 / 304 / 315 / 325 / 336 |

**8 – 1 AND 2, BLANK**: outside the background the slots are the ones of the mode 0, but a read is a little longer.

| # | Check | Expected |
|---|---|---|
| 1–2 | Mode 1, total of 8 starts, write and read | 20 / 23 / 25 / 28 / 31, 41 / 44 / 47 / 49 / 52 |
| 3–4 | Mode 2, the same | 20 / 23 / 25 / 28 / 31, 41 / 44 / 47 / 49 / 52 |

**9 – MODE 3 BLANK**: this mode has one slot every 4 dots, and only when the VDC does not read the background or the sprites.

| # | Check | Expected |
|---|---|---|
| 1–2 | Total of 16 starts, write and read | 147 / 152 / 157 / 163 / 168, 189 / 195 / 200 / 205 / 211 |

**10 – MODE 3 BURST**: if the background and the sprites are disabled in the complete frame, the rows are like the blank.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 16 starts of a write in a row | 147 / 152 / 157 / 163 / 168 |

**11 – MODE 3 ROW**: in a row, a write waits until the VDC finishes the background. Single waits use a range for both consoles and all power-on alignments. If the delay is not the usual one, the single waits that are not 0 can be one cycle longer, here and in the tests 12, 14, 15 and 16. Test 13 also uses totals.

| # | Check | Expected |
|---|---|---|
| 1 | Wait of a write | 232–233 |
| 2 | The same 100 cycles later | 132–133 |

**12 – WHO WAITS**: with a write pending in the mode 3, which accesses wait for it. All the waits end in the same moment, so an access that comes some cycles later waits less.

| # | Check | Expected |
|---|---|---|
| 1–3 | MAWR low, MAWR high and MARR low | 227–228 each |
| 4 | Data, high byte | 232–233 |
| 5–6 | Reads of the data, low and high | 231–232 each |
| 7–9 | A read of the status, a write of the register number, and both bytes of BXR. They do not use the VRAM | 0 each |

**13 – PORT READS**: a read of the high byte of the data asks for the next word.

| # | Check | Expected |
|---|---|---|
| 1 | Read of the high byte and then of the low byte, total of 8 starts | 20 / 23 / 25 / 28 / 31 |
| 2 | The same with BXR selected. There is no request | 0 |
| 3 | A read of the data after MARR, while the register 1 is selected, in the mode 3 | 0 |

**14 – SPRITE TIME**: the VDC reads the sprites of the next row just after the background, 4 dots for each one of 16 pixels. In the mode 3 the CPU waits also for them.

| # | Check | Expected |
|---|---|---|
| 1 | 8 sprites in the row | 281–282 |
| 2 | 12 sprites | 303–304 |

**15 – HIDDEN SPRITES**: the sprites that nobody sees take the same time.

| # | Check | Expected |
|---|---|---|
| 1 | 8 sprites, with the sprites disabled in CR | 281–282 |
| 2 | 8 sprites entirely off the left edge with the sprite layer enabled | 281–282 |

**16 – HIDDEN LAYERS**: turning off both layers during the picture should leave the same wait as MODE 3 ROW, check 1. This measures the time reserved for the background. It cannot tell whether the pixels disappeared.

| # | Check | Expected |
|---|---|---|
| 1 | Wait of a write two rows later | 232–233 |

**17 – MODE CHANGE**: the VDC uses a new mode of MWR from the next vertical blank. The CPU writes mode 3 in row 98 while mode 0 is active. The two samples show which mode is active in row 100 of this frame and the next. They do not locate the exact time of the change.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 6 of the status, read after a delay of 100 cycles following a write in the same picture. The write has finished, as in the mode 0 | `$00` |
| 2 | The same in the next picture. The write waits, as in the mode 3 | `$40` |

**18 – MODE LIMIT**: the last moment to write the VM field of MWR for the next frame is the [vertical blank interrupt](../docs/README.md#133-deadlines). The cycles are the ends of the writes from the raster interrupt of the row 224, and the limit is between 98 and 100. A write in a row of the next picture tells the mode, as in the test 17: it is still pending after 40 cycles in the mode 3.

| # | Check | Expected |
|---|---|---|
| 1–2 | From the mode 0 to the mode 3, at 95 and 103 | `$40`, `$00` |
| 3–4 | From the mode 3 to the mode 0, at 95 and 103 | `$00`, `$40` |

**19 – BURST LIMIT**: the VDC decides if a frame is in [burst mode](../docs/huc6270.md#65-burst-mode) in the line before VDS, 26 lines before the picture. The cycles are from the raster interrupt of the row 236, and the limit is between 88 and 89. The test changes the layers only for some lines, long before the picture. In the mode 3, a write in a row waits (`$40`) in a normal frame, and it does not (`$00`) in burst mode.

| # | Check | Expected |
|---|---|---|
| 1 | Layers disabled at 84. The complete frame is in burst mode, although the background is enabled again before the picture | `$00` |
| 2 | Layers disabled at 92, too late | `$40` |
| 3 | Background enabled at 84, a normal frame | `$40` |
| 4 | Background enabled at 92, too late. The frame is in burst mode | `$00` |
| 5 | Only the sprites enabled at 84, and that is enough for a normal frame | `$40` |

**20 – BUSY TIME**: the busy flag goes off when the VDC [finishes the access](../docs/huc6270.md#94-how-long-the-cpu-waits). The program reads the status some cycles after the request, from 8 starts. The checks count how many of the reads still find the flag. The numbers are the same with all the delays.

| # | Check | Expected |
|---|---|---|
| 1–3 | A write, and 0, 2 or 3 cycles between it and the `LDA` of the status | 8, 2, 0 |
| 4–6 | A read, with the high byte of MARR, and 2, 3 or 4 cycles. A read takes one dot more | 6, 3, 0 |
