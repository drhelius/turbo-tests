# VRAM WAITS — How long the CPU waits for video memory

The HuC6280 CPU sends video memory (VRAM) requests to the HuC6270 video display controller (VDC). The VDC also needs that memory to fetch background tiles and sprites. It can accept a CPU request now and do the work later, when the display leaves a free access time, or *slot*.

This matters even when every word ends up in the right place. Charging the whole wait to the instruction that submits a word would stop the CPU from doing useful work while the VDC is busy. The ROM times that instruction alone, adds a second access that depends on the first, then varies what happens between them.

## Reading a wait total

A fast CPU cycle lasts three master clocks. A dot is one pixel time, normally four master clocks in this 256-pixel picture. Cycle 0 is the first fast CPU boundary after the raster request for the named row. Most trials begin their code at cycle 200 of row 100 with the background on and no sprites. Blank trials use row 232, after the last visible row.

To measure a wait the ROM normally schedules another raster interrupt two lines later, 910 cycles from the first. After the accesses, the CPU runs two-cycle no-operation instructions until interrupted. Each lost cycle leaves less room for those instructions.

The ROM repeats the trial with a one-cycle shift before the instruction stream so it can resolve odd waits too. If a sequence leaves room for three fewer cycles than expected, that start contributes 3 to the total.

Each new start moves the code one CPU cycle later. In mode 0 a slot comes every two dots, or eight master clocks. Stepping by three clocks visits positions 0, 3, 6, 1, 4, 7, 2 and 5 relative to the first start.

Summing all eight waits makes the result independent of which position came first. A total of 20 means an average of 2.5 CPU cycles per start. It cannot tell you if every slot moved by the same amount.

The screen shows the first failed check under `#`, the result under `GOT` and the nearest accepted value under `EXP`. `SYNC` means the ROM could not establish the timing reference. `NONE` means the timed instruction stream ended without the expected interrupt. Resolve either before comparing totals.

For the usual 256-pixel display, the raster request is 135 master clocks before the next horizontal sync. Cycle 0 begins one to three clocks after the request. To locate fast cycle `t` from that sync, use `3 × t + alignment − 135` and subtract 1365 for each further line. The alignment can change at power-on and move a result by one CPU cycle. The ROM shows it as `ALIGNMENT` when the tests finish, with A, B and C for 1, 2 and 3 clocks.

## Choosing the CPU DELAY column

Some consoles take a little longer to [release the CPU](https://github.com/drhelius/turbo-tests/wiki/Waits#calibrated-delays) after a stall. On a PC Engine, check 1 of test 2, WRITE, selects this CPU DELAY in master clocks. On a SuperGrafx the ROM always uses 1 and checks that the write total is 23. When the tests finish, the ROM displays it as `DELAY` and stores it at `$220F`. The numbered columns in the tables below give **total wait in fast CPU cycles** for delays of 0 through 4 master clocks.

Column 4 supplies an upper limit only. These are the ROM’s acceptance limits. WORK BETWEEN, WRITE, 512 PIX. and the writes of tests 21 and 22 use reduced allowances for short waits. Adding the full delay to every access will not reproduce those columns.

| System | First WRITE total | CPU DELAY | Accepted totals in tables with delay columns |
|---|---|---|---|
| PC Engine | 20 | 0 | Column 0 only |
| PC Engine | 21–23 | 1 | Column 0 through column 2 |
| PC Engine | 24–25 | 2 | Column 1 through column 3 |
| PC Engine | 26–31 | 3 | Column 2 through column 4 |
| SuperGrafx | 23 | 1 | Column 1 only |

Use the whole interval between the indicated columns, including both ends. For example, a PC Engine with a WRITE total of 23 accepts any READ total from 31 through 36. A result of 37 shows `EXP 36`. A SuperGrafx with the same WRITE total requires exactly 33.

Other first totals fail. The ROM then uses column 0 on PC Engine or column 1 on SuperGrafx. Check WRITE before diagnosing later failures. The columns allow for variation between accesses and include calculated limits. They do not identify a console revision.

Some figures in columns 2 and 3 are calculated, as is column 4. A PC Engine that first scores 20 and then gives slightly longer waits will fail the later checks because the ROM has no way to distinguish that variation from an emulation error.

For reference timing, an emulator should show **DELAY 0 on PC Engine and DELAY 1 on SuperGrafx**. Check this value even if all the tests pass.

## Submitting a word and waiting for it

The access mode in the memory width register (MWR) controls how the VDC shares VRAM. Mode 0 leaves regular gaps for the CPU. Mode 3 leaves none while the VDC fetches the background.

The CPU selects a VDC register with `ST0`, then writes its low or high byte with `ST1` or `ST2`. A high-byte write to the VRAM write register (VWR) submits a word. A high-byte write to the read address register (MARR) asks the VDC to fetch a word in advance.

### 1. ONE WRITE

**Does submitting the first word stall the CPU?**

With no request pending, each trial selects VWR and writes only the high byte. The CPU then runs instructions that need no VRAM. Even in mode 3, where the background blocks the request for much of the row, the CPU should keep going. A nonzero total puts a wait on the submission itself.

| # | Four starts on row 100 | Total wait |
|---|---|---|
| 1 | Mode 0 | 0 |
| 2 | Mode 3 | 0 |

### 2. WRITE

**Does the next low byte have to wait for the previous word?**

The CPU writes VWR high, then immediately writes VWR low to begin another word. That second access must wait for the first word to finish. Mode 0 offers the same two-dot spacing during background fetches and vertical blank, so both sweeps use the same limits.

Check 1 selects the delay as described above. Check 2 tests it independently during blanking. A difference within the allowed interval is acceptable.

| # | Eight starts in mode 0 | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Row 100, selects CPU DELAY | 20 | 23 | 25 | 28 | 31 |
| 2 | Row 232, vertical blank | 20 | 23 | 25 | 28 | 31 |

### 3. READ

**How much longer does fetching a word take?**

Writing MARR high starts a read. The CPU immediately writes MARR low and must wait for the fetch. With the same instruction lengths and slot spacing as WRITE, a read releases the CPU one dot later. If both totals look like writes, check that extra dot and how the VDC rounds the release to a CPU cycle.

| # | Eight starts in mode 0 | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Row 100 | 31 | 33 | 36 | 39 | 41 |
| 2 | Row 232, vertical blank | 31 | 33 | 36 | 39 | 41 |

### 4. WORK BETWEEN

**Can the CPU spend part of the wait doing other work?**

On row 100 the CPU inserts one or two `NOP` instructions between the high and low VWR writes. Each takes two cycles. The VDC keeps working, so only the unspent part of each wait contributes to the sum. A start that already runs without a stall cannot contribute a negative wait.

Two `NOP` instructions should hide every wait. Totals close to WRITE suggest the request advances only while the CPU is blocked.

| # | Eight starts in mode 0 | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Two cycles of work | 5 | 7 | 8 | 10 | 12 |
| 2 | Four cycles of work | 0 | 0 | 0 | 0 | 0 |

## A faster dot clock

For the next two cases the ROM switches to 512 pixels and sets the horizontal timing registers HSR and HDR to `$0B05` and `$033F`. A dot now takes two master clocks. Four starts cover a complete two-dot slot period.

### 5. WRITE, 512 PIX.

**Can a write finish before the next access needs it?**

The CPU writes VWR high then low in mode 0 on row 100. At this dot rate most starts have no stall at all. Applying the full CPU delay to every start can make this small total too large, just as it can with the short waits in WORK BETWEEN.

| # | Four starts at 512 pixels | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | VWR write | 0 | 1 | 1 | 1 | 2 |

### 6. READ, 512 PIX.

**Does the extra time for a read shrink with the dot?**

The CPU writes MARR high then low in mode 0 on row 100. The fetch still needs one extra dot, now just two master clocks. The table allows the full column delay here. An excessive read total alongside a correct write total suggests that the extra time still uses the slower dot clock.

| # | Four starts at 512 pixels | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | MARR fetch | 2 | 3 | 5 | 6 | 7 |

## How background fetches change the available slots

Back at 256 pixels, the CPU changes the VRAM access mode in MWR. Each write trial uses VWR high then low. Each read trial uses MARR high then low. Compare both the number of starts and the total when switching modes.

### 7. MODES 1 AND 2

**Do modes 1 and 2 leave the same gaps for the CPU?**

On row 100 background fetches leave one CPU slot every eight dots in either mode. A sweep now takes 32 starts. Reads [release the CPU](https://github.com/drhelius/turbo-tests/wiki/Waits#cpu-release) two dots later than writes. With delay 0, a write total near 80 would be four repetitions of the mode 0 total, a sign that the slots still come every two dots.

| # | 32 starts during background fetches | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Mode 1 write | 208 | 219 | 229 | 240 | 251 |
| 2 | Mode 1 read | 293 | 304 | 315 | 325 | 336 |
| 3 | Mode 2 write | 208 | 219 | 229 | 240 | 251 |
| 4 | Mode 2 read | 293 | 304 | 315 | 325 | 336 |

### 8. 1 AND 2, BLANK

**Which part of that delay disappears in vertical blank?**

The CPU repeats both pairs on row 232. Without background fetches the slots return to two-dot spacing, so write totals match mode 0. Reads still cost two extra dots in these modes. A read total matching test 3 would lose one of them.

| # | Eight starts during vertical blank | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Mode 1 write | 20 | 23 | 25 | 28 | 31 |
| 2 | Mode 1 read | 41 | 44 | 47 | 49 | 52 |
| 3 | Mode 2 write | 20 | 23 | 25 | 28 | 31 |
| 4 | Mode 2 read | 41 | 44 | 47 | 49 | 52 |

### 9. MODE 3 BLANK

**How fast can mode 3 serve the CPU with no display traffic?**

On row 232, mode 3 offers a slot every four dots and takes longer to release the CPU after each slot. Sixteen starts cover the period. If both totals are too small, check the spacing and release time. If only the read fails, check its two extra dots.

| # | 16 starts during vertical blank | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Mode 3 write | 147 | 152 | 157 | 163 | 168 |
| 2 | Mode 3 read | 189 | 195 | 200 | 205 | 211 |

### 10. MODE 3 BURST

**Can a display row offer the same access as vertical blank?**

The CPU disables both layers for more than a frame so the VDC enters [burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots#burst-mode), leaving display time available for VRAM access. It repeats the mode 3 write on row 100. A total well above MODE 3 BLANK suggests the VDC still reserves time for the background.

| # | 16 starts on row 100 | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Mode 3 write in burst mode | 147 | 152 | 157 | 163 | 168 |

## Which accesses stall during a long wait?

Mode 3 gives the CPU no slots while the background is being fetched. A single start now exposes a long, easy-to-recognize stall. For individual waits in tests 11, 12, 14–16 and 21 the rightmost column applies only to a PC Engine with a nonzero CPU DELAY. The SuperGrafx always uses the standard range.

### 11. MODE 3 ROW

**Do two requests made at different times finish together?**

With the background active, the CPU tries a VWR write pair on row 100, then starts the same code 100 cycles later in a fresh trial. Both requests must wait for the same end of background fetching. The later one should wait about 100 cycles less. A similar error at both starts suggests the end of the fetches or the release time is displaced.

At cycle 200 the setup and both writes would take 35 cycles without stalls. Cycle 235 falls at clock 571–573 from sync. The [first free slot](https://github.com/drhelius/turbo-tests/wiki/Waits#waiting-through-a-mode-3-row) is at dot 308. A mode 3 write takes seven more dots, reaching the pixel edge of dot 315 at clock 1264. The CoreGrafx releases the CPU three clocks later at 1267. The remaining 694–696 clocks take 232 whole fast cycles.

| # | Start cycle | Standard wait | PC Engine with extra delay |
|---|---|---|---|
| 1 | 200 | 232–233 | 232–234 |
| 2 | 300 | 132–133 | 132–134 |

### 12. WHO WAITS

**Does a pending word block every VDC port?**

Each trial submits a VWR word in mode 3 on row 100, then tries a different access. Changing the write address (MAWR), changing the read address (MARR) or accessing VRAM data must wait. Selecting a register, reading status and writing the horizontal scroll register (BXR) can proceed immediately.

Selecting a new register takes five cycles. That explains why the address writes have five fewer cycles left to wait than a second VWR high byte.

| # | Access after the pending write | Standard wait | PC Engine with extra delay |
|---|---|---|---|
| 1–3 | MAWR low, MAWR high, MARR low | 227–228 each | 227–229 each |
| 4 | VWR high | 232–233 | 232–234 |
| 5–6 | Data port low, then high in separate trials | 231–232 each | 231–233 each |
| 7 | Read VDC status | 0 | 0 |
| 8 | Select BXR | 0 | 0 |
| 9 | Select BXR and write both bytes | 0 | 0 |

### 13. PORT READS

**Does the selected register matter when reading the data port?**

With register 2 selected, reading the high byte of the VRAM data port requests the next word. An immediate low-byte read has to wait. Both reads use `LDA`, so their instruction timing differs from the MARR writes in READ. Repeating the reads with BXR selected should cost no wait.

Finally the CPU writes MARR in mode 3 and reads the low data byte while MARR is still selected. Even a long pending fetch must leave this read free. The ROM measures stalls only. It cannot tell which byte came back or whether the BXR trial started a fetch.

| # | Access sequence on row 100 | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | Register 2, eight mode 0 starts | 20 | 23 | 25 | 28 | 31 |
| 2 | BXR, eight mode 0 starts | 0 | 0 | 0 | 0 | 0 |
| 3 | MARR, one mode 3 start | 0 | 0 | 0 | 0 | 0 |

## When hidden graphics still cost time

Mode 3 makes the first free slot after background and sprite fetches easy to locate. Each case measures the wait on the low byte after a VWR high-byte write on row 100.

### 14. SPRITE TIME

**How much does adding four sprites delay the CPU?**

The ROM stacks 16 × 16 sprites at screen x = 32 (sprite table X = 64) across the test row. It times a write with eight entries and repeats with twelve. Each additional 16-pixel cell reserves four dots after the background. Eight cells take 128 clocks.

The write now crosses sync. Five idle dots and the extra clock at sync add a [21-clock pause](https://github.com/drhelius/turbo-tests/wiki/Horizontal#active-dots). That moves the release by 149 clocks, about 50 CPU cycles. Going from eight to twelve adds just 64 clocks, about 21 CPU cycles. A wrong difference points to the time charged per cell.

| # | Sprites on the row | Standard wait | PC Engine with extra delay |
|---|---|---|---|
| 1 | 8 | 281–282 | 281–283 |
| 2 | 12 | 303–304 | 303–305 |

### 15. HIDDEN SPRITES

**Does hiding a sprite free its memory time?**

The first trial keeps eight sprites on the row but disables sprite display in the control register (CR). The second enables it but places all eight entirely left of the picture. The background stays on. Both waits should match eight sprites in test 14. A result near 232 cycles suggests that visibility incorrectly determines the memory time.

| # | Why the sprites are hidden | Standard wait | PC Engine with extra delay |
|---|---|---|---|
| 1 | Sprite display disabled | 281–282 | 281–283 |
| 2 | Horizontal position outside the picture | 281–282 | 281–283 |

### 16. HIDDEN LAYERS

**Can a game enter burst mode halfway through a picture?**

The picture begins with the background on. The CPU clears both layer bits in CR on row 98 and measures the write two rows later. The VDC has already reserved the background time for this frame. A short wait would mean the reservation changed immediately. This measurement says nothing about which pixels were shown.

| # | Mode 3 write | Standard wait | PC Engine with extra delay |
|---|---|---|---|
| 1 | Row 100 after hiding both layers | 232–233 | 232–234 |

## What the busy bit reveals

Reading status lets the CPU inspect a pending request without waiting for it. The next cases use bit 6 (`$40` for busy, `$00` for clear) to tell a long mode 3 wait from a short one. Test 20 measures when that bit clears.

### 17. MODE CHANGE

**Does changing MWR affect the current picture?**

The CPU changes mode 0 to mode 3 on row 98. On row 100 it submits a VWR word and delays 100 cycles before reading status. It repeats the probe in the next picture. The first request should finish quickly.

A busy result there would mean the mode changed during the picture. The second probe should still be busy. The two samples show which frame uses the change, leaving the exact deadline open.

| # | Row 100 probe | Busy bit |
|---|---|---|
| 1 | Same picture as the change | `$00` |
| 2 | Next picture | `$40` |

### 18. MODE LIMIT

**When does the next picture take its access mode?**

The CPU changes MWR in either direction near the start of vertical blank. The low-byte write ends 95 or 103 cycles from the raster reference for row 224. The model puts the deadline at the vertical blank interrupt, clock 164 from sync. Depending on alignment, the last write in time ends at cycle 98 or 99. The two trials bracket the deadline without establishing its exact cycle.

The probe writes a word on row 100 of the next picture and delays 40 cycles. Only mode 3 should still be busy. The earlier change should take effect in both directions and the later one should leave the old mode in use.

| # | Change to MWR | Busy bit for writes at 95, then 103 |
|---|---|---|
| 1–2 | Mode 0 to mode 3 | `$40`, `$00` |
| 3–4 | Mode 3 to mode 0 | `$00`, `$40` |

### 19. BURST LIMIT

**When does the VDC decide to reserve time for the display?**

Row 236 is in vertical blank, 26 lines before row 0 of the next 262-line frame. In mode 3 the CPU changes the layer enables at cycle 84 or 92 from the raster reference for row 236. It always restores the background 2,000 cycles later. If the VDC waited until the picture began to decide, every trial would now behave alike.

The model puts the deadline at clock 132 from sync. Cycle 88 ends at clock 130–132, and cycle 89 is late. If writes arrive one clock later than the interrupt alignment predicts, the last usable cycle can be 87.

After a write on row 100 and a 40-cycle delay, a clear bit shows that the VDC chose burst mode. The early changes should determine that choice. Enabling just sprites in time should reserve display time too.

| # | Layer change in CR | Busy bit |
|---|---|---|
| 1 | Background on to both off at 84 | `$00` |
| 2 | Background on to both off at 92 | `$40` |
| 3 | Both off to background on at 84 | `$40` |
| 4 | Both off to background on at 92 | `$00` |
| 5 | Both off to sprites alone at 84 | `$40` |

### 20. BUSY TIME

**How often is a request still busy after a short delay?**

Each check tries eight consecutive starts in mode 0 on row 100. The CPU submits a write through VWR or a fetch through MARR, waits the indicated number of cycles and executes `LDA` on status. The result counts busy samples out of eight. For example, check 2 expects two starts still busy and six already clear.

A read needs an extra dot, so the bit stays set longer. In the [busy flag model](https://github.com/drhelius/turbo-tests/wiki/Waits#the-busy-flag), the bit clears at the end of the memory access, before a waiting CPU can continue. Status is sampled four master clocks before the end of the read. If the wait totals pass but these counts fail, check the flag timing independently of CPU DELAY.

| # | Request | Cycles before the status instruction | Busy samples out of 8 |
|---|---|---|---|
| 1–3 | VWR high, write | 0, 2, 3 | 8, 2, 0 |
| 4–6 | MARR high, fetch | 2, 3, 4 | 6, 3, 0 |

## Modes 1 and 2 with a faster dot clock

The last two cases repeat tests 7 and 8 at 512 pixels, with the horizontal timing of tests 5 and 6. Games often pair this resolution with an MWR value of `$1A`, which selects mode 2 for the CPU. Its two low bits are the CPU access mode and the next two are the sprite access mode. The ROM uses `$11`, where the two fields differ, and `$1A`, where they match. No sprites are shown.

### 21. 1 AND 2, 512

**Do the CPU slots stay eight dots apart when the dot gets shorter?**

On row 100 background fetches still leave one slot every eight dots, now 16 master clocks. A sweep takes 16 starts. With delay 0, a write total of 0 suggests that the CPU still gets the slots of mode 0. If the write total is correct but the read total is about 10 cycles too low, check whether the read takes one extra dot instead of two.

In tests 21 and 22, a CoreGrafx and a PC Engine Duo gave the totals in column 0. A SuperGrafx gave the totals in column 1. The individual waits in test 21 also fell within the expected ranges. The columns for longer delays are calculated.

| # | Starts during background fetches | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | `$11` write, 16 starts | 30 | 35 | 39 | 43 | 48 |
| 2 | `$11` read, 16 starts | 51 | 56 | 61 | 67 | 72 |
| 3 | `$1A` write, 16 starts | 30 | 35 | 39 | 43 | 48 |
| 4 | `$1A` read, 16 starts | 51 | 56 | 61 | 67 | 72 |

A complete sweep gives the same total wherever the slots are in the line. The last two checks look at their position with two trials of the write pair that start one cycle apart. At this dot clock the raster request comes 93 master clocks before sync. The first trial makes its request at clock 622–624 from sync, in time for the slot deadline at clock 624. The second makes it at 625–627 and has to wait for the deadline at 640.

| # | `$1A` write, one start | Standard wait | PC Engine with extra delay |
|---|---|---|---|
| 5 | Start at cycle 208 | 0 | 0–1 |
| 6 | Start at cycle 209 | 4–5 | 4–6 |

If the totals pass but either of these checks fails, check the position of the slots relative to the raster interrupt.

### 22. 512, BLANK

**Do the slots return to two-dot spacing in vertical blank?**

The CPU repeats the pairs on row 232 with four starts. Writes match test 5. Reads take one dot more than in test 6, just as they do at 256 pixels.

| # | Four starts during vertical blank | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|---|
| 1 | `$11` write | 0 | 1 | 1 | 1 | 2 |
| 2 | `$11` read | 5 | 6 | 7 | 9 | 10 |
| 3 | `$1A` write | 0 | 1 | 1 | 1 | 2 |
| 4 | `$1A` read | 5 | 6 | 7 | 9 | 10 |

## Why the delay can vary

These are examples from individual systems. The same CoreGrafx II gave different totals with different equipment attached.

| System or setup | WRITE total | CPU DELAY |
|---|---:|---:|
| Two CoreGrafx units and a Duo | 20 | 0 |
| A SuperGrafx, a white PC Engine and a Shuttle | 23 | 1 |
| A CoreGrafx II with a different flash card | 25 | 2 |
| The same CoreGrafx II and card with an expansion port adapter attached | 28 | 3 |

The VDC signals a wait by holding the CPU’s ready input (RDY) low. On one CoreGrafx the voltage fell quickly and rose slowly through a resistor. Adding capacitance with oscilloscope probes slowed the rise. The CPU had to wait longer for the voltage to reach a high level. The busy flag counts in test 20 stayed the same.

| Probes on RDY | Rise time constant | WRITE total | CPU DELAY |
|---|---:|---:|---:|
| None | Unmeasured | 20 | 0 |
| One | 175 ns | 23 | 1 |
| Two | 250 ns | 28 | 3 |

Assuming a 4.7 kΩ resistor, the 75 ns increase corresponds to about 16 pF per probe. With one probe, READ gave 33 and then 34, and the first check of MODES 1 AND 2 gave 219 and then 226. The cause of the delay on the other systems is unknown.
