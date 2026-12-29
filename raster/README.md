# raster.pce — When the video controller interrupts the CPU

A game can change the scroll position halfway down the screen by asking for an interrupt just before a particular row. The HuC6270 video display controller (VDC) counts rows and compares that count with its [raster compare register](https://github.com/drhelius/turbo-tests/wiki/Raster#comparison-and-request) (RCR). The HuC6260 video color encoder (VCE) supplies the dot clock and the signals that keep lines and frames in sync.

A raster match and the start of vertical blank are separate events. In the normal 256 × 224 picture, row 224 is the first row beyond the picture. Its raster interrupt comes **before** the [vertical blank interrupt](https://github.com/drhelius/turbo-tests/wiki/Raster#vertical-blank). An emulator that reports both at the end of one scanline can get the row count right and still leave a game too little time to change a register.

## How the ROM measures a row

Unless a test changes them, the ROM uses VCE clock setting 0 (four master clocks per visible dot), a 262-line frame and memory width register (MWR) `$0010`. HSR `$0202` sets the horizontal sync count and start delay.

HDR `$031F` sets the display width and end delay. The vertical settings are VSR `$1702` for vertical sync count and start delay, VDR `$00DF` for display height and VCR `$000C` for the delay after the picture.

The VDC adds 64 to the row number before comparing it with RCR. Row 0 therefore matches 64. To request row 101, the program writes 101 + 64 = 165 to RCR.

If the raster interrupt is enabled in the control register (CR), a match sets bit `$04` in status and requests an interrupt on the CPU's IRQ1 input. Vertical blank uses status bit `$20`. Reading status returns the pending flags and clears them.

The timing code asks for three raster interrupts four rows apart. For a measurement from row 100 it uses rows 92, 96 and 100. Each gap should take 1,820 fast CPU cycles. The CPU runs two-cycle no-operation instructions (`NOP`) between interrupts.

An interrupt may have to wait one cycle for a `NOP` to finish. The second handler takes an odd number of cycles, so the return address saved at the third interrupt tells the code which alignment it got. It compensates before starting the test.

Cycle 0 is the first fast CPU boundary after the reference raster request, one to three master clocks after the request near the end of the preceding scanline. A routine starting at cycle 200 that asks for the next row should report 455, even though only 255 cycles remain.

To measure an interrupt, the ROM normally runs the trial twice, entering the final `NOP` sequence one cycle later on the second run. Together the two return addresses resolve single cycles. Other trials simply read status at chosen times.

For a direct interrupt time, the earliest reportable cycle is the start of the final `NOP` sequence. A request already pending there gives that time, even if it arrived earlier. An event missed before the source was armed may have to wait for the next match or give `NONE`.

The screen shows the first failing check (`#`), the observed value (`GOT`) and the expected value (`EXP`). Ranges include both ends. `SYNC` means the code could not establish its reference. Check interrupt entry, instruction timing and the four-row interval first. `NONE` means a timed trial ran out of instructions before it caught the requested interrupt.

## Which rows can match?

The first three tests establish the line period, the range of the counter and the interval across its restart. Test 2 reads the flag directly and can still give useful results if synchronization fails.

### 1. ROW TO ROW

**Does each extra row cost exactly 455 cycles?**

At cycle 200 of row 100 the program selects row 101, 102 or 110 in separate trials. The VCE takes the same time to scan each line, so the intervals should grow in direct proportion to the row distance.

Each check synchronizes separately. If this test fails, check the line period, instruction lengths and interrupt entry before investigating `SYNC` failures in other ROMs. An error that grows with distance points to the line period. A constant offset suggests checking how the CPU takes and times an interrupt.

| # | Target from row 100 | Fast CPU cycles |
|---|---|---|
| 1 | Row 101, one line later | 455 |
| 2 | Row 102, two lines later | 910 |
| 3 | Row 110, ten lines later | 4550 |

### 2. FIRST AND LAST

**Does the row counter keep counting beyond the visible picture?**

For each RCR value the ROM enables raster interrupts, clears status and waits 240,000 cycles with CPU interrupts masked. That covers two frames. A set raster bit means the counter reached the value at least once.

Counting from 64 gives a last value of 325 in 262 lines. Setting VCE control bit 2 adds one line. If both 288 and 325 miss, the count may stop with the picture.

If 288 misses but 325 and 326 both match in the shorter frame, check whether the stored RCR target alone loses bit 8, making the targets 32, 69 and 70. Dropping bit 8 on both sides would still let 288 match row 224. A flag at 63 or 0 suggests the wrong starting count.

| # | RCR values in order | Raster bit |
|---|---|---|
| 1 | 64, the first display row | `$04` |
| 2–3 | 63 and 0, below the first row | `$00` each |
| 4 | 288, just past 224 display rows | `$04` |
| 5–6 | 325 and 326 in 262 lines | `$04`, `$00` |
| 7–8 | 326 and 327 in 263 lines | `$04`, `$00` |

### 3. FRAME LINES

**Does the extra line delay the next picture by one full line?**

From row 250 the program asks for row 10 of the next frame. There are 12 lines to row 0 in a 262-line frame, then another 10 to the target. It sets VCE control bit 2, lets the timing settle and repeats.

Identical results suggest the frame length never changed. An error of 455 cycles in both trials suggests an extra or missing count at the restart.

| # | Frame length and distance | Fast CPU cycles |
|---|---|---|
| 1 | 262 lines, 22 to the target | 10010 |
| 2 | 263 lines, 23 to the target | 10465 |

## What happens to a match?

The next two tests keep the CPU from taking interrupts so the program can inspect the full status byte. An unrelated flag can fail either test. The third lets a handler request each successive row.

### 4. FLAG AND ENABLE

**Can a program recover a match that happened while disabled?**

The program enables the match for row 101 and reads status twice after it passes. Only the first read should find the event. It then selects row 102, turns off the raster interrupt in CR and waits 455 cycles before enabling it again. By then the [enable window](https://github.com/drhelius/turbo-tests/wiki/Raster#the-enable-window) has closed.

A final `$04` suggests the VDC kept a disabled match or compared again when the program enabled the interrupt.

| # | Status read | Full byte |
|---|---|---|
| 1–2 | After row 101 matches, then immediately again | `$04`, `$00` |
| 3 | After enabling late in row 102 | `$00` |

### 5. NO REPEAT

**Can rewriting the target trigger a second match in the same row?**

The program acknowledges row 101, selects it again during that row and waits three lines. It reads status, selects row 90 and waits three more lines.

Both comparisons have already passed. A second flag for 101 suggests a comparison on the register write. A flag for 90 suggests that passing a target counts as matching it.

| # | Selected row | Full status byte |
|---|---|---|
| 1 | 101 before its comparison | `$04` |
| 2 | 101 again after the match | `$00` |
| 3 | 90 after it has passed | `$00` |

### 6. EVERY ROW

**Can the handler request 20 consecutive rows without missing or repeating one?**

The CPU runs one-byte `NOP` instructions while waiting for row 101. Each handler saves the VDC status and the return address from the stack. The first 19 handlers select the next row.

Entry 20 sets RCR to zero and returns to a five-line wait. An extra interrupt raises the count to 21. A broken chain runs out of `NOP` instructions with a low count. Check for a lost request or a late RCR update.

Only a count of 20 leads to checks 2–40. Each ordinary interrupt takes 79 cycles including entry, dispatch and return. That leaves 455 − 79 = 376 cycles for 188 two-cycle instructions. **The last 19 results count bytes between return addresses.** An unexpected gap can come from the handler timing as well as the raster interval.

| # | Recorded quantity | Expected |
|---|---|---|
| 1 | Total handler entries | `$14` (20) |
| 2–21 | Full status at each entry for rows 101–120 | `$04` each |
| 22–40 | Address differences for rows 101–102 through 119–120 | 188 each |

## Where vertical blank begins

The ROM now times two events in separate runs from the same reference row. A fixed horizontal shift can cancel when comparing two raster interrupts. The raster request follows the end of the internal display interval, while vertical blank follows its start on the next line.

At 256 pixels, count from master clock 1230 to the next sync at 1365, then another 164 clocks to blank. The gap is 299 master clocks, or 99⅔ fast CPU cycles.

### 7. BLANK LINE

**Does vertical blank follow the programmed picture height?**

From row 220 the program first requests row 224, then vertical blank. The raster interval is four lines. Blank follows another 99–100 cycles later, depending on CPU alignment at power-on. The handler should see only the blank flag.

For a 200-row picture the program reduces the display height register (VDR) from 223 to 199 and raises the end delay (VCR) from 12 to 48. That delay prevents another picture from starting before vertical sync. The ROM times blank from row 196. A failure only on check 4 suggests a blank event tied to a fixed row.

| # | Observation | Expected |
|---|---|---|
| 1 | Row 220 to row 224 | 1820 cycles |
| 2 | Row 220 to vertical blank | 1919–1920 cycles |
| 3 | Full status in the blank handler | `$20` |
| 4 | Row 196 to blank with 200 rows | 1919–1920 cycles |

### 8. BLANK, 352 PIX.

**Does the gap to blank shrink at 352 pixels?**

The program selects VCE clock 1 and sets the VDC horizontal sync and display registers (HSR and HDR) to `$0303` and `$062B` for 352 pixels. From row 220 it times row 224 and blank again.

The four lines still take 1,820 cycles. The new horizontal timing leaves 92–93 cycles between the two events. If only blank fails, compare the positions of both events within the line.

| # | Target from row 220 | Fast CPU cycles |
|---|---|---|
| 1 | Row 224 | 1820 |
| 2 | Vertical blank | 1912–1913 |

### 9. BLANK, 512 PIX.

**Does the gap grow at 512 pixels?**

With VCE clock 2 and HSR and HDR set to `$0B02` and `$053F`, the VDC displays 512 pixels. The ROM times the same two interrupts from row 220.

Blank now follows the raster interrupt by 106–107 cycles. A result of 1919–1920 would reproduce the 256-pixel spacing even though the horizontal timing changed. Check both events. The interval alone cannot tell which one moved.

| # | Target from row 220 | Fast CPU cycles |
|---|---|---|
| 1 | Row 224 | 1820 |
| 2 | Vertical blank | 1926–1927 |

### 10. BURST MODE

**Do both interrupts continue when neither layer is visible?**

The program turns off the background and sprites for 120,000 cycles, just over a frame. That covers the point where the VDC checks both layers and selects [burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots#burst-mode), freeing display time for VRAM transfers. It leaves them off while enabling each interrupt separately.

The counters still run with the normal 256-pixel timing. If the implementation stops generating raster requests when it skips drawing, even the initial alignment can fail with `SYNC`.

| # | Interval with both layers off | Fast CPU cycles |
|---|---|---|
| 1 | Row 100 to row 101 | 455 |
| 2 | Row 220 to vertical blank | 1919–1920 |

## How late can a write change the result?

The last four tests move a single store across an event, then read the relevant status bit after a 40-cycle delay. Each cycle number marks the **end** of the store. Tests 11–13 count from row 100, with row 101 due at cycle 455.

### 11. RCR DEADLINE

**When does the VDC commit to the target row?**

The program changes the low byte of RCR from 214 to 165 (row 150 to row 101), then tries the reverse direction in separate runs. Finishing at 452 can still create or prevent the match. At 453 the old target wins.

This separates the comparison from interrupt delivery. Accepting changes until the CPU takes the interrupt would reverse both results at 453. Failures confined to 452 suggest the comparison was fixed too early.

| # | Target change and store cycles | Raster bit in order |
|---|---|---|
| 1–3 | 150 to 101 at 430, 452 and 453 | `$04`, `$04`, `$00` |
| 4–6 | 101 to 150 at 430, 452 and 453 | `$00`, `$00`, `$04` |

### 12. RCR HIGH BYTE

**Does changing only the upper byte have the same deadline?**

The low byte stays at 165. A high byte of zero selects row 101, while one gives RCR = 421, beyond the last value of 325 in this frame. The ROM clears or sets this byte without rewriting the low byte.

Again, 452 is in time and 453 is late. If only this test fails, check whether a high-byte write changes the comparison immediately.

| # | High byte change and store cycles | Raster bit in order |
|---|---|---|
| 1–3 | 1 to 0 at 430, 452 and 453 | `$04`, `$04`, `$00` |
| 4–5 | 0 to 1 at 452 and 453 | `$00`, `$04` |

### 13. RASTER ENABLE

**Can the program still enable a match after it is too late to cancel it?**

The target stays at row 101. The ROM changes the raster enable bit in CR around cycle 455. In the timing model, the match remains active for one extra dot. An enable can still raise a request after it is too late to cancel one.

The exact boundary varies with clock alignment at power-on. Check 8 combines two separate readings with bitwise OR. At least one must show the match. A zero means disabling at 454 still worked and enabling at 455 already failed. If checks 6 and 7 passed, that puts both last successful writes at cycle 454. There was no extra opportunity to enable the match.

| # | Change to the enable bit | Raster bit in order |
|---|---|---|
| 1–3 | Enable at 430, 453 and 458 | `$04`, `$04`, `$00` |
| 4–5 | Disable at 452 and 456 | `$00`, `$04` |
| 6 | Enable at 454 | `$04` |
| 7 | Disable at 455 | `$04` |
| 8 | Disable at 454 OR enable at 455 | `$04` |

### 14. BLANK ENABLE

**When does a change to the blank enable bit stop affecting this frame?**

The program aligns to row 223 and adds 455 cycles, so the store times below count from row 224. Vertical blank follows that reference by 99–100 cycles.

A store ending at 98 can still allow or prevent the flag. At 100 the event has already been decided. A flag in check 3 suggests the implementation can create a missed event by enabling it late.

| # | Change to the blank enable bit | Blank bit in order |
|---|---|---|
| 1–3 | Enable at 80, 98 and 100 | `$20`, `$20`, `$00` |
| 4–5 | Disable at 98 and 100 | `$00`, `$20` |
