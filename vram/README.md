# vram

How long the CPU waits when it uses the VRAM. The VDC reads the background and the sprites from the same memory, and the CPU can use only the free slots. A request of the CPU waits for the next free slot, and the *next* access to the VRAM ports waits until that request has finished. The documentation is in [CPU access to the VRAM](../docs/huc6270.md#9-cpu-access-to-the-vram).

**How to read the numbers.** The slots are at fixed dots of the line, but the position of the CPU cycles between the dots changes in each power-on. So one single wait can have two or three values. To avoid it, a test makes the same access in several starts, each one a cycle later than the one before, and **adds all the waits**. In mode 0 at 256 pixels, the slots repeat every 8 master clocks. Eight starts spaced 3 clocks apart cover every position once. For example, a total of 20 in 8 starts means 2.5 cycles for each access. A different total points to the slot spacing, access latency or CPU release time. Moving the entire slot pattern can leave the total unchanged.

In a SuperGrafx the VDC releases the CPU one clock later, so some totals are a little higher. The tables have both values, PC Engine / SuperGrafx.

The picture has 256 pixels, and no sprites unless the test says it. "Row" is the row 100, from the cycle 200 after its raster interrupt, where the VDC reads the background. "Blank" is a line of the vertical blank.

**1 – ONE WRITE**: one write alone does not make the CPU wait, because nothing else was pending.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts in the mode 0 | 0 |
| 2 | Total of 4 starts in the mode 3, in which the request itself needs a long time | 0 |

**2 – WRITE**: `ST2` writes a word and `ST1` comes just after it, in the VRAM mode 0.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 8 starts in a row | 20 / 23 |
| 2 | Total of 8 starts in the blank. In this mode it is the same | 20 / 23 |

**3 – READ**: `ST2` writes the high byte of MARR, which asks for a read, and `ST1` comes just after it.

| # | Check | Expected |
|---|---|---|
| 1–2 | Total of 8 starts, in a row and in the blank | 31 / 33 each |

**4 – WORK BETWEEN**: the test 2 with other instructions between both accesses. The wait gets shorter by the same time.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 8 starts with 2 cycles between them | 5 / 7 |
| 2 | Total of 8 starts with 4 cycles between them | 0 |

**5 – WRITE, 512 PIX.** and the next test use a picture of 512 pixels. The dots have 2 clocks, so the slots come sooner.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts | 0 / 1 |

**6 – READ, 512 PIX.**

| # | Check | Expected |
|---|---|---|
| 1 | Total of 4 starts | 2 / 3 |

**7 – MODES 1 AND 2**: with these modes of MWR the CPU has only one slot every 8 dots while the VDC reads the background, so the totals need 32 starts.

| # | Check | Expected |
|---|---|---|
| 1 | Write in the mode 1 | 208 / 219 |
| 2 | Read in the mode 1 | 293 / 304 |
| 3 | Write in the mode 2 | 208 / 219 |

**8 – MODE 1 BLANK**: outside the background the slots are the ones of the mode 0, but a read is a little longer.

| # | Check | Expected |
|---|---|---|
| 1–2 | Total of 8 starts, write and read | 20 / 23, 41 / 44 |

**9 – MODE 3 BLANK**: this mode has one slot every 4 dots, and only when the VDC does not read the background or the sprites.

| # | Check | Expected |
|---|---|---|
| 1–2 | Total of 16 starts, write and read | 147 / 152, 189 / 195 |

**10 – MODE 3 BURST**: if the background and the sprites are disabled in the complete frame, the rows are like the blank.

| # | Check | Expected |
|---|---|---|
| 1 | Total of 16 starts of a write in a row | 147 / 152 |

**11 – MODE 3 ROW**: in a row, a write waits until the VDC finishes the background. Single waits use a range for both consoles and all power-on alignments. Test 13 also uses totals.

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
| 1 | Read of the high byte and then of the low byte, total of 8 starts | 20 / 23 |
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
