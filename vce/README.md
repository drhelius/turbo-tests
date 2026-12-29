# vce.pce — Palette access and video timing on the HuC6260

The HuC6270 video display controller (VDC) supplies a color number for each picture dot. The HuC6260 video color encoder (VCE) looks up that number in a [512-entry palette](https://github.com/drhelius/turbo-tests/wiki/Palette#from-index-to-color) and produces the video output. It also supplies the clock that advances the VDC from dot to dot and the sync signals that set the length of lines and frames.

Getting the colors right is only part of emulating this chip. A game can replace just one byte of a color, change the speed of the dots partway through a line or change the length of a frame already in progress. The ROM reads the palette back to check the data path and uses VDC interrupts to measure the timing effects.

On a failure, `#` identifies the first failed check in the named test. Compare `GOT` with `EXP` using that row of the table. Values beginning with `$` are hexadecimal. Timings are in fast CPU cycles, with three master clocks per cycle. Ranges include both ends.

## How the palette ports work

The CPU selects an entry through `$0402` and `$0403` and accesses its color through `$0404` and `$0405`, low byte first in a normal transfer. Both address and color have nine bits. The ROM masks the high color byte with `$01`. Bits 1–7 read high on the CoreGrafx and can vary with earlier bus activity on the SuperGrafx.

Reading or writing the high color byte advances the address to the next entry. Accessing the low color byte leaves the address alone.

The first six tests and test 15 need no raster timing. They compare stored values. They cannot tell you when a new color becomes visible on the screen.

### 1. COLORS

**Do all nine bits survive a write and read?**

The ROM writes four colors starting at entry `$1C0`, selects that entry again and reads four pairs of bytes. The high bit alternates so a missing ninth bit is easy to spot.

For example, `$0011` in place of `$0111` loses just that bit. Correct colors in a different order suggest an address problem.

| # | Palette entries in order | Expected colors |
|---|---|---|
| 1–4 | `$1C0` through `$1C3` | `$0111`, `$0022`, `$0133`, `$0044` |

### 2. NEXT COLOR

**Which byte moves the palette address?**

Using the four colors above, the CPU reads the low byte three times, reads the high byte once and samples the next low byte. Two more high reads skip to the fourth color. A low read should never advance the address.

The ROM restores the pattern and writes low bytes `$55` and `$66`, then high bytes `$00` and `$01`. The first pair of low writes hits the same entry. Each high write advances, so the final high bit belongs to the second color.

A third low read of `$33` suggests that each low read advanced the address. A result of `$0166` on check 4 suggests that both high writes reached the first entry. Check the increment after the first high write.

| # | Access or readback | Expected |
|---|---|---|
| 1 | Third low read | `$11` |
| 2 | Low read after one high read | `$22` |
| 3 | Full color after two more high reads | `$0044` |
| 4–6 | First three colors after the four writes | `$0066`, `$0122`, `$0133` |

### 3. LAST COLOR

**Does the address wrap from the last entry to zero?**

Starting at `$1FF`, the ROM writes three colors and reads them back from the same starting point. The nine-bit address should wrap after the first high byte.

Reads and writes could both continue into the same incorrect storage. The ROM therefore selects zero directly and checks that the last two colors really landed at `$000` and `$001`. If only checks 4 and 5 fail, inspect the address mask at the wrap.

| # | Starting address | Expected colors |
|---|---|---|
| 1–3 | `$1FF`, crossing the end | `$0077`, `$012A`, `$0088` |
| 4–5 | `$000`, explicitly selected | `$012A`, `$0088` |

### 4. ADDRESS BYTES

**Does each half of the address take effect as soon as it is written?**

Starting in the upper half of the palette (`$100–$1FF`), the CPU selects entries by changing just the low address byte. It even switches from `$1C1` to `$1C3` after reading only the low byte of a color.

It then puts `$0055` at `$0C0`, restores the low address byte to `$C0` and writes `$FF` to the high address port. Only bit 0 selects the upper half. Reading `$0055` would mean the lower entry was still selected.

| # | Selected entry and access | Expected |
|---|---|---|
| 1 | `$1C2`, full color | `$0133` |
| 2 | `$1C1`, low byte only | `$22` |
| 3 | `$1C3`, full color after switching mid-read | `$0044` |
| 4 | `$1C0`, high address byte set to `$FF` | `$0111` |

### 5. HALF A COLOR

**Can software change either part of a color independently?**

The program writes low byte `$99` into `$0111` and high byte `$01` into `$0022`. After each single write it selects the same entry again and reads both bytes.

Each entry should keep its untouched bits. An unchanged first color suggests the implementation waits for a high byte. A second color of `$0199` suggests it reused the previous low byte.

| # | Partial write | Expected color |
|---|---|---|
| 1 | Low byte only at `$1C0` | `$0199` |
| 2 | High byte only at `$1C1` | `$0122` |

### 6. BLOCK COPY

**Can block transfers write and read back all 512 colors?**

The CPU prepares 512 distinct colors in RAM. Entry n holds `n XOR $005A`. Its `TIA` instruction copies 1,024 bytes to alternating low and high data ports. After resetting the palette address to zero, `TAI` reads those alternating ports back into another buffer.

The program finds differing bits with exclusive OR, masks the unused high bits and combines all differences with OR. Bits 1–7 report differences in the low color byte. Result bit 0 can mean a difference in either bit 0 or bit 8 of a color. The result cannot locate the entry. If individual accesses work, check the port alternation and transfer length.

| # | Comparison | Expected |
|---|---|---|
| 1 | Combined differences across all 512 colors | `$00` |

## Measuring lines and frames through the VDC

The VCE control register at `$0400` selects a dot clock with bits 0–1 and a [frame length](https://github.com/drhelius/turbo-tests/wiki/Vertical#selecting-262-or-263-lines) with bit 2. To time a change, the ROM asks the VDC for a raster interrupt when its row counter reaches a chosen value. The first display row is row 0, programmed as 64 in the raster compare register.

Before each test the program selects clock 0 and a 262-line frame. It sets the memory width register (MWR) to `$0010` and the vertical registers to VSR `$1702` for vertical sync count and start delay, VDR `$00DF` for display height and VCR `$000C` for the delay after the picture. The horizontal sync and display registers (HSR and HDR) depend on the starting width. A temporary speed change leaves them alone.

| Width | Dot clock (DCC) | Master clocks per dot during display | HSR | HDR |
|---:|---|---:|---|---|
| 256 | 0 | 4 | `$0202` | `$031F` |
| 352 | 1 | 3 | `$0303` | `$062B` |
| 512 | 2, also 3 in test 7 | 2 | `$0B02` | `$053F` |

Three interrupts four rows apart establish the reference. Cycle 0 is the first CPU boundary after the last of those raster requests, one to three master clocks later, near the end of the preceding scanline. The CPU saves a return address when it takes the target interrupt. That address tells the program how many two-cycle no-operation instructions (`NOP`) it completed.

A second run starts that sequence one cycle later to resolve odd times. `SYNC` means the reference failed. Check the raster timing first. `NONE` means the target did not interrupt the sequence in time.

For a direct interrupt time, the earliest reportable cycle is the start of the final `NOP` sequence. A request already pending there gives that time, even if it arrived earlier. An event missed before the source was armed may have to wait for the next match or give `NONE`.

### 7. LINE LENGTH

**Does changing the dot clock change the time between rows?**

The program times row 100 to row 101 at each clock setting. It pairs each speed with a suitable picture width. A line still takes 1,365 master clocks, or 455 CPU cycles, even though it holds more dots at higher speeds. At settings 0 and 2 the extra master clock falls inside [one long dot near sync](https://github.com/drhelius/turbo-tests/wiki/Dot-clock#the-long-dot-near-sync).

Settings 2 and 3 both give two master clocks per dot. Setting 2 stretches one dot in horizontal blank to absorb the extra clock in `1365 = 682 × 2 + 1`. Setting 3 skips this correction.

The dots shift by one clock between successive lines, so the ROM allows one CPU cycle either way for the raster interrupt. If just one setting fails, check its divider and the VDC restart at sync.

| # | VCE setting and picture width | Fast CPU cycles |
|---|---|---|
| 1–3 | 0 at 256 pixels, 1 at 352, 2 at 512 | 455 each |
| 4 | 3 at 512 pixels | 454–456 |

### 8. 262 AND 263

**Does bit 2 add exactly one scanline?**

The ROM holds bit 2 steady while timing row 220 to row 10 of the next frame. In a 262-line frame, 42 lines remain to row 0. Another 10 give 52 × 455 = 23,660 cycles.

Setting the bit adds 455 cycles. Identical results suggest the frame length never changed. A smaller timing error warrants checking the raster measurement first.

| # | Bit 2 and distance | Fast CPU cycles |
|---|---|---|
| 1 | Clear, 52 lines | 23660 |
| 2 | Set, 53 lines | 24115 |

### 9. 264 LINES

**Can clearing the long-frame bit make the current frame longer?**

Frame line 0 begins three lines after the start of vertical sync. With these vertical settings, picture row 0 appears on frame line 25. Row 230 therefore belongs to line 255, and its raster request comes near the end of line 254.

The measurements fit a first sample of bit 2 at master clock 28 of line 255. A zero selects 262 lines. A one leaves a second decision at clock 28 of line 256, when a one gives 263 lines and a zero gives 264.

Tests 9–11 measure from row 220 to the next row 10. The ROM adds `10 × 455` cycles to time its writes from where row 230 would interrupt. In this test it changes the bit 300 cycles after that reference, between the two decisions. A result of 24115 on check 1 would mean the initial one settled the length too early.

| # | Bit 2 change and resulting frame | Fast CPU cycles |
|---|---|---|
| 1 | 1 to 0, 264 lines | 24570 |
| 2 | Leave it clear for the following measurement, 262 lines | 23660 |
| 3 | 0 to 1 after the first decision, 262 lines | 23660 |

### 10. NEVER 265

**Can a second change stretch the frame another line?**

The program starts with bit 2 set and clears it at cycle 300 from row 230 to produce a 264-line frame. It sets it again at 700 or 1100, after the second decision.

The two samples tested in 264 LINES fall one scanline apart. A third sample at the same clock on the next line would be two lines, or 910 cycles, after the first. That would put it near cycle 965, between the writes at 700 and 1100.

The model has no third sample, so neither write should move the next row 10. Measuring 25025 cycles from row 220 would imply that the VCE accepted another extension to 265 lines.

| # | Cycle of the second change | Fast CPU cycles |
|---|---|---|
| 1–2 | 700 and 1100 | 24570 each |

### 11. FRAME DEADLINE

**When can a control write still change the frame length?**

In separate trials the program finishes a store 53 or 57 cycles after the reference for row 230 or row 231. These times bracket the decision even when the CPU and video clocks align differently at power-on. Cycles 508 and 512 below are 455 + 53 and 455 + 57 from row 230.

In the [timing model](https://github.com/drhelius/turbo-tests/wiki/Vertical#the-write-limit), the frame length bit takes effect five master clocks before the store ends. A store ending at clock 32 reaches the control register at 27. One ending at 33 reaches it at 28, too late for the sample.

The raster request comes 135 master clocks before sync. Counting from the first CPU boundary after it leaves `135 + 32 − (1 to 3)` clocks, enough for 54 or 55 fast cycles depending on alignment. If the late store behaves like the early one, check for a sample taken too late. The reverse points to an early sample.

Clearing just after the first decision allows a 264-line frame. Clearing after the second leaves 263. Reversing the change tests whether a short frame is already final. All results measure row 220 to the next row 10.

| # | Bit 2 change, store cycles and frame lengths | Fast CPU cycles |
|---|---|---|
| 1–2 | 1 to 0 at 53 and 57, giving 262 and 264 lines | 23660, 24570 |
| 3–4 | 1 to 0 at 508 and 512, giving 264 and 263 lines | 24570, 24115 |
| 5–6 | 0 to 1 at 53 and 57, giving 263 and 262 lines | 24115, 23660 |

## Changing the speed within one row

Tests 12–14 time row 100 to row 101. They keep the display width fixed and change only the [time per dot](https://github.com/drhelius/turbo-tests/wiki/Dot-clock#effect-on-vdc-events). The first control write ends at cycle 230 and the second restores the original speed at 278.

In those 48 CPU cycles the VCE has 144 master clocks to produce dots. The VDC counts the dots it receives, so a change can move the next raster interrupt even though the physical line length stays fixed.

### 12. SAME CLOCK

**Does writing the current clock setting disturb the timing?**

Both stores select clock 0, the 256-pixel setting. This gives a reference for the speed changes that follow.

The CoreGrafx gave 455 cycles. The ROM uses this value for machines it identifies as PC Engine. On the SuperGrafx even an unchanged control write can [restart the dot counter](https://github.com/drhelius/turbo-tests/wiki/Dot-clock#supergrafx) partway through a dot. The ROM accepts a one-cycle difference in either direction. This tolerance does not imply that a restart can delay a dot.

| # | Console | Fast CPU cycles |
|---|---|---|
| 1 | PC Engine / SuperGrafx | 455 / 454–456 |

### 13. FASTER DOTS

**How much earlier does the next row interrupt arrive after a burst of faster dots?**

In 144 master clocks, setting 0 gives 36 dots, setting 1 gives 48 and settings 2 and 3 give 72. Checks 1–3 start with a 256-pixel display and check 4 with 352 pixels. The program switches briefly to each faster setting and times the next interrupt.

For example, switching from 0 to 1 gains 12 dots. After returning to setting 0 those dots would take 48 master clocks, or 16 CPU cycles. The expected interval is therefore about 439 cycles. A result near 455 suggests the change waited until the next line or the raster request used a fixed clock. If just one case fails, check that divider.

| # | Original and temporary clock settings | Fast CPU cycles |
|---|---|---|
| 1 | 0 to 1, gaining 12 dots, 16 cycles earlier | 438–440 |
| 2–3 | 0 to 2 and 0 to 3, gaining 36 dots, 48 cycles earlier | 406–408 each |
| 4 | 1 to 2, gaining 24 dots, 24 cycles earlier | 430–432 |

### 14. SLOWER DOTS

**Does the VDC finish counting the missing dots at the restored speed?**

The ROM starts at clock 2 with a 512-pixel display, then selects clock 0 or 1 for 48 cycles. The slower rate leaves 36 or 24 more dots to count when the original speed resumes.

At two master clocks per dot those deficits delay the interrupt by 24 or 16 CPU cycles. A larger delay may mean the calculation used the slower rate after the second write. If test 13 passes, check the partial dots at both changes.

| # | Temporary reduction in speed | Fast CPU cycles |
|---|---|---|
| 1 | 2 to 0, losing 36 dots | 478–480 |
| 2 | 2 to 1, losing 24 dots | 470–472 |

## Writes that are easy to combine by mistake

The last two tests separate actions that can look redundant in an emulator. One splits the two bytes of a color across palette entries. The other repeats an identical control write often enough to measure a small timing change.

### 15. SPLIT COLOR

**Can the low and high bytes go to different entries?**

The CPU writes low byte `$AA` to `$1C0`, changes the address to `$1C1` and writes high byte `$01`. It reads the next color before returning to inspect the two destinations.

Each write affects the entry selected at that moment. If `$1C0` still holds `$0111` and `$1C1` holds `$01AA`, the first low byte waited for the later high write.

| # | Readback | Expected color |
|---|---|---|
| 1 | `$1C2`, selected by the high-byte increment | `$0133` |
| 2 | `$1C0`, only the low byte changed | `$01AA` |
| 3 | `$1C1`, only the high byte changed | `$0122` |

### 16. SAME WRITES

**Do repeated writes of the same value shift successive dots?**

Starting at cycle 226 of row 100, the CPU finishes a write of clock 0 every 14 cycles. It times row 101 with two, five and eight writes. Only check 1 reports the actual interval. The next two subtract the new interval from the two-write result.

At this speed 14 cycles span 10½ dots. The results on the tested SuperGrafx fit a dot restarting on a write partway through it. After the first restart each further write saves half a dot. Three more writes save 1½ dots, or two CPU cycles. On a SuperGrafx a zero difference suggests identical writes were skipped. On a PC Engine zero is the expected difference.

| # | Measurement | PC Engine / SuperGrafx in cycles |
|---|---|---|
| 1 | Two writes, interval from row 100 | 455 / 454–455 |
| 2 | Five writes, cycles gained over two | 0 / 2 |
| 3 | Eight writes, cycles gained over two | 0 / 4 |
