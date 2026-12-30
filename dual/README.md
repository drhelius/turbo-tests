# dual.sgx — Two video controllers on one interrupt line

The SuperGrafx has two video display controllers (VDCs), A and B. They follow the same sync signals and can both interrupt the CPU through the [IRQ1 line](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx#interrupts-and-status). Each chip still has its own video memory (VRAM), display counters and pending requests. Treating the two controllers as a single device can lose an interrupt or stall the CPU while the chip it wants is free.

For example, if both chips request an interrupt on row 101, reading A's status acknowledges A. B still has a request, so the CPU must still see IRQ1. Test 5 checks the line directly, test 7 lets the CPU handle the requests and test 17 reverses the read order.

Run in SuperGrafx mode and look for `TWO VDCS`. The message `THIS ROM NEEDS A SUPERGRAFX` means the RAM bank check failed. A result line shows `PASS`, `SYNC` or the first failed comparison with its observed and expected values. For a range, the expected value is the nearer endpoint. Values beginning with `$` are hexadecimal. Times use fast CPU cycles.

To compare several observations after a failure, trace the program’s reads in a debugger. Reading a status port yourself clears its flags.

If the first few checks fail, verify port selection with `vpc.sgx`. For a common timing error, check the single-controller results in `raster.pce` and `vram.pce` first.

## Keeping the two sets of registers separate

A VRAM write takes two data bytes. The controller holds the low byte until the high byte arrives, writes the word, then advances the address. These tests change the other chip's state between operations to expose any shared storage.

### 1. OWN REGISTERS

**Can A finish a partially written word after B receives a different low byte?**

A starts at word address `$2000` and B at `$2100`. The ROM gives A the low byte `$11` and B the low byte `$22` before supplying either high byte. It completes A first, then B. A result of `$A122` in A suggests that B overwrote A's pending byte.

The ROM next selects the horizontal scroll register on B and sends another word to A without reselecting its VRAM data register. If only the last read fails, check A's register selection and the address advance on both the write and read paths.

| # | Word read | Expected value |
|---|---|---|
| 1 | A at `$2000` | `$A111` |
| 2 | B at `$2100` | `$B222` |
| 3 | Next word from A at `$2001` | `$A333` |

### 2. OWN INCREMENT

**Can B advance by 32 words while A advances by one?**

The ROM sets B's address step to 32 and writes four words starting at `$2000`. It explicitly reads offsets 32 and 96, where the second and fourth words should land. With B's setting still active, it writes two words to A from the same base. A missing second word at offset 1 suggests B's step also affected A.

| # | Address relative to `$2000` | Expected word |
|---|---|---|
| 1–2 | B at offsets 32 and 96 | `$5501`, `$5503` |
| 3 | A at offset 1 | `$4401` |

## Timing and acknowledging interrupts

The video priority controller (VPC) chooses which pixels reach the screen. Each half of a priority byte is a [four-bit rule](https://github.com/drhelius/turbo-tests/wiki/Priority#priority-rules). Bit 0 enables A and bit 1 enables B. Fill both priority bytes with `$11` for A alone, `$22` for B alone or `$33` for both with A in front wherever A is opaque.

The default is `$11`, so the first timing tests measure B even though the screen shows A. Tests 3 and 9 establish the results to compare with B visible in test 15. Tests 14, 15 and 18 change the priority and restore it afterward.

The standard setup uses a 256 × 224 picture with four master clocks per dot on both controllers. The horizontal timing registers are HSR `$0202` and HDR `$031F`. Bits 0–1 of the memory width register (MWR) select VRAM access mode 0.

A raster interrupt marks a programmed display row. Rows start at 0. Cycle 0 is the first fast CPU boundary at which the CPU can take A's raster request for the reference row, near the end of the preceding line. Each line lasts 455 cycles. The test code normally starts at cycle 200, but the reported interrupt times include those 200 cycles.

The ROM synchronizes with three raster requests from A four lines apart. It times the next interrupt by counting how many two-cycle `NOP` instructions run before it, repeating with a one-cycle shift. `SYNC` means the reference timing failed. `NONE` means the timed run did not capture an interrupt in the counting sequence. Check A's raster timing first if many tests fail together.

A's status port is `$0000` and B's is `$0010`. In timed runs the handler reads A first and the cleanup code reads B slightly later. The recorded statuses come from the second run. They identify pending events at the reads, without proving that two flags rose in the same cycle.

### 3. RASTER OF B

**Does B reach the next row at the time predicted by A?**

With identical display settings, the ROM synchronizes to A's row 100 and arms B for row 101. Only B should report the raster flag, bit 2. A second run goes from A's row 187 to B's row 190, a gap of three lines.

A similar offset in both intervals suggests a difference in phase or interrupt delivery. A growing error suggests checking line length. The two measurements also start on different rows, so they cannot isolate the cause by themselves.

| # | Measurement | Expected result |
|---|---|---|
| 1 | A row 100 to B row 101 | 455 cycles |
| 2–3 | Status of A and B after the one-line interval | `$00`, `$04` |
| 4 | A row 187 to B row 190 | 1365 cycles |

### 4. BLANK OF B

**Does B signal the end of its picture at the right point in the line?**

Both controllers display 224 rows. From A's row 220 the ROM enables only B's vertical blank interrupt. The first blank row is 224, four lines later. Its nominal raster reference is master clock 1230 of the preceding line, 135 clocks before sync. The ROM uses that position for the calculation without enabling another raster interrupt.

The [vertical blank request](https://github.com/drhelius/turbo-tests/wiki/Raster#vertical-blank) comes 164 clocks after sync. The gap is `135 + 164 = 299` clocks, or 99⅔ fast cycles. Depending on alignment the ROM sees four lines of 455 cycles plus 99 or 100. Only B should set status bit 5.

If the raster intervals pass but this time is wrong, check B's display height and the point where it raises the blank request. A flag in A also warrants checking which chip received the enable write.

| # | Measurement | Expected result |
|---|---|---|
| 1 | A row 220 to B's vertical blank | 1919–1920 cycles |
| 2–3 | Status of A and B | `$00`, `$20` |

### 5. ONE STATUS

**Does B keep IRQ1 active after the CPU acknowledges A?**

Both chips request a raster interrupt on row 101. The CPU keeps interrupt handling disabled so the requests remain pending. The ROM reads A, samples bit 1 of the CPU request register at `$1403`, then repeats for B. IRQ1 should clear only after the second status read.

If check 2 is zero but B still reports `$04`, look at how the two requests drive IRQ1. If B's flag is missing too, check whether acknowledging A cleared both statuses. The last check reads both again to catch a flag that stayed set.

| # | Read in order | Expected value |
|---|---|---|
| 1 | A's status | `$04` |
| 2 | `$1403 & $02` while B is pending | `$02` |
| 3 | B's status | `$04` |
| 4 | `$1403 & $02` after both reads | `$00` |
| 5 | Second status reads combined with bitwise OR | `$00` |

### 6. TWO REQUESTS

**Does a raster request appear only in the controller that generated it?**

The ROM arms just A for row 101, waits past the target and reads A then B. It repeats with only B armed. This separates a duplicated flag from one routed to the wrong chip. If the results are reversed, check both the writes that arm the raster event and the status port addresses.

| # | Enabled source | Expected status of A, then B |
|---|---|---|
| 1–2 | A alone | `$04`, `$00` |
| 3–4 | B alone | `$00`, `$04` |

### 7. SECOND ENTRY

**Will the CPU enter the handler again for a request left pending?**

Both controllers request row 101. With interrupts enabled, the first handler counts each entry and reads only A on its first visit. Returning leaves B holding IRQ1 active, so the handler must run again to read B. A second run reads both chips on the first visit.

One entry in both runs suggests a lost request or a CPU that needs a fresh transition on IRQ1. An unexpected extra entry makes the handler mask interrupts to avoid an endless loop. The count includes that entry.

| # | Handler behavior | Expected entries |
|---|---|---|
| 1 | Read A on the first entry and B on the second | `$02` |
| 2 | Read both on the first entry | `$01` |

### 8. OTHER HEIGHT

**Can B enter vertical blank 24 lines before A?**

The ROM shortens B to 200 rows and increases its post-display count (`VCR`) to `$30` so B has time to wait for frame sync without restarting its picture. A keeps 224 rows. Both runs use A as the reference, starting four rows before the chosen controller's blank. The 24-line difference in picture height should therefore disappear from the measured intervals.

If B follows A's height, its interrupt is about 24 lines late. If A follows B's height, A's blank may already have passed when its interrupt is enabled at row 220. In that case expect `NONE` if synchronization succeeded.

| # | Measurement | Expected result |
|---|---|---|
| 1–2 | A row 196 to B's blank, then B's status | 1919–1920 cycles, `$20` |
| 3–4 | A row 220 to A's blank, then A's status | 1919–1920 cycles, `$20` |

## Measuring CPU waits for video memory

Writing the high byte of the VRAM data register (`VWR`) requests a word write. Writing the high byte of the read address (`MARR`) requests a word fetch. The instruction that starts the request can finish while the chip is busy. A following low-byte write to the same register must wait if the request is still pending.

Each sequence programs A for an interrupt two rows ahead. The CPU can take that interrupt at cycle 910. A stall leaves less time for the counting loop.

Each `NOP` takes two cycles. Shifting the start of the counting loop by one cycle means one run catches the even boundaries and the other catches the odd ones. Each extra wait cycle removes one `NOP` from the combined count.

For the first write in test 9 the sequence starts at cycle 200 and takes 49 cycles without waits, including the two data writes. The handoff to the counting loop takes 18 more.

The expected total across the two runs is `910 − 200 − 49 − 18 = 643` instructions. A count of 640 means the CPU waited three cycles for that start. Test 9 adds the waits from eight starts, each measured with its own pair of runs.

A [slot](https://github.com/drhelius/turbo-tests/wiki/Slots#how-the-line-is-shared) is an opportunity for the VDC to accept a CPU request. Mode 0 offers one every eight master clocks in this setup. Moving the start by one CPU cycle shifts it by three clocks, so eight starts visit all eight positions between slots. Mode 3 in blanking needs sixteen starts for its sixteen-clock spacing. This makes the total reproducible even when a single wait varies by a cycle.

Eight starts cover cycles 200–207, sixteen cover 200–215. One start means cycle 200 alone. The tests use row 100 during display or row 232 in vertical blank.

When the tests finish, the ROM measures eight writes on VDC A to find the CPU release delay. It shows the result in master clocks under the list as `DELAY`. The expected waits in this guide use a delay of 1, whatever the measurement gives.

### 9. WAITS OF B

**Does a read request hold B's port longer than a write request?**

In VRAM access mode 0, B can service the CPU at frequent intervals even while reading the background. The ROM follows each high-byte write with a low-byte write. A read needs more time to return its data, so its eight waits add up to more than the eight write waits. The write total should stay the same in blank.

A write total of 20 instead of 23 suggests the CoreGrafx timing. The SuperGrafx releases the CPU one master clock later, enough to cost a cycle at some starts. Zero throughout suggests that B lets the second access proceed too early. For a small discrepancy, check when B can start the request and when it releases the CPU. Equal totals can hide differences at individual starts.

| # | Request in B, eight starts each | Total wait cycles |
|---|---|---|
| 1 | Word write on row 100 | 23 |
| 2 | Word fetch on row 100 | 33 |
| 3 | Word write on row 232 | 23 |

### 10. MODE 3 IN B

**Can background reads block B for most of a line while A remains available?**

In VRAM mode 3, B has no CPU access slots while fetching the background. The first sequence starts at cycle 200. Its dependent low-byte instruction (`ST1`) starts at 238 and must wait until the fetches end. In blank, B can use regular slots again. A stays in mode 0 throughout.

A short first wait suggests that B is still using mode 0 or has no background fetches. A large final total suggests that B's mode also affected A. Check 1 is a single wait, while checks 2 and 3 are sums.

| # | Word write | Expected wait cycles |
|---|---|---|
| 1 | B on row 100, one start | 224–225 |
| 2 | B on row 232, sixteen starts | 152 |
| 3 | A on row 100, eight starts | 23 |

### 11. NO SHARED WAIT

**Can the CPU write to one controller while the other is busy?**

The ROM starts a word write in A during a mode 3 background fetch, then writes the low data byte in B, which uses mode 0. It swaps the modes and repeats in reverse. Neither sequence should take extra time because the second access uses the other chip's port.

A separate run starts a write in B and delays 40 cycles before sampling bit 6, the [busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits#two-vdcs). This confirms that B can remain busy while A is free. If B is already idle, a zero wait in that direction is inconclusive. The same limitation applies to A in check 1. This test never samples A’s busy flag during that trial.

| # | Observation on row 100 | Expected result |
|---|---|---|
| 1 | Access B after starting a write in A, one start | 0 extra cycles |
| 2 | Access A after starting a write in B, one start | 0 extra cycles |
| 3–4 | Busy bits of A and B with B's request pending | `$00`, `$40` |

### 12. BURST IN B

**Can B use the otherwise occupied memory slots when only A is drawing?**

Both chips use mode 3. The ROM disables both layers in B before the frame, so B enters **burst mode** for that frame. B can now use memory as it would during blank. A continues fetching its background. At cycle 200 of row 100 the ROM starts the sequence that writes a word to A and then B. After a 40-cycle delay it samples both busy flags.

A received its request first but should still be busy. If both flags are set, check B's entry into burst mode. If neither is set, check whether A really blocked the write during its background fetch.

| # | Busy bit after the delay | Expected value |
|---|---|---|
| 1–2 | A displaying, B in burst mode | `$40`, `$00` |

## Running both controllers at once

The next tests make both chips do useful work at the same time. Hiding a picture through the VPC should leave its controller running.

### 13. TWO COPIES

**Does a copy in B delay a copy in A?**

Starting at cycle 200 of A's row 223, the ROM requests a 128-word copy from `$2000` to `$2400` inside A's VRAM. It repeats with a second copy in B, requested slightly later. Both requests are in time for the same vertical blank, when each controller can start using its own memory.

From row 223 the wait for blanking is one line plus the 99–100 cycles from test 4, about 555 cycles. In mode 0 each word takes 16 master clocks. The data takes `128 × 16 = 2048` master clocks, about 683 fast CPU cycles, before accounting for completion and sync.

In the [word timing model](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA#word-timing) the first word starts at clock 150 of the first blank line. Add 2048 clocks for the data, 16 to finish and 21 for the pause at sync. From the row 223 raster request, that gives `(135 + 1365 + 150 + 2048 + 16 + 21) ÷ 3 = 1245` fast cycles. The completion interrupt should arrive then in every run.

The ROM changes which chip can signal completion. A delay only with two copies suggests shared bandwidth. When both can interrupt, the time is for the first request and the two statuses are sampled afterward. The separate runs isolate each chip's time. The ROM does not read back the copied data.

| # | Copies and enabled completion interrupts | Expected result |
|---|---|---|
| 1 | A copies alone, completion time | 1245 cycles |
| 2–3 | Both copy, only A signals. Time and A's status | 1245 cycles, `$10` |
| 4 | Both copy, only B signals. Completion time | 1245 cycles |
| 5–6 | Status of A and B in that B-only interrupt run | `$00`, `$10` |
| 7–9 | Both signal. First interrupt time, then status of A and B | 1245 cycles, `$10`, `$10` |

### 14. OWN SPRITES

**Can two sprites from different chips trigger a collision?**

The ROM writes `$33` to both priority bytes so both chips contribute to the picture. Each starts with solid sprite 0 at (100, 100). A collision requires an opaque pixel of sprite 0 and another sprite on the same controller.

The ROM adds sprite 1 at that position on B, then on A. After each change it lets the sprite tables load, clears old flags and samples bit 0 of each status after the sprites have been drawn.

Finally it moves B's sprite 0 and A's sprite 1 offscreen. The remaining pair overlaps on the screen but belongs to different controllers. A hit now suggests that the implementation compared sprites across chips or kept an old sprite or flag.

| # | Sprites at (100, 100) | Collision bits of A, then B |
|---|---|---|
| 1–2 | Sprite 0 on each chip | `$00`, `$00` |
| 3–4 | Sprite 0 on A, both sprites on B | `$00`, `$01` |
| 5–6 | Both sprites on each chip | `$01`, `$01` |
| 7–8 | Only sprite 0 on A and sprite 1 on B | `$00`, `$00` |

### 15. HIDDEN VDCS

**Do the controllers keep their timing when the VPC hides their output?**

The ROM clears both priority bytes, hiding both pictures. It measures B's next raster interrupt, B's mode 0 write waits and A's vertical blank. It then writes `$22` to both bytes to show B alone and repeats the first two measurements. The controllers' own display settings stay the same.

Compare checks 1 and 4, then 2 and 5. Differences suggest that choosing the output also changes display or memory timing. Compare check 3 with test 8, check 3. Both time A’s vertical blank from row 220. In test 8 A is visible, while here it is hidden. All five checks depend on A's raster interrupts even with A hidden.

| # | Measurement | Expected cycles |
|---|---|---|
| 1 | Both hidden, A row 100 to B row 101 | 455 |
| 2 | Both hidden, B's total write wait over eight starts on row 100 | 23 |
| 3 | Both hidden, A row 220 to A's blank | 1919–1920 |
| 4 | Only B visible, A row 100 to B row 101 | 455 |
| 5 | Only B visible, B's total write wait over eight starts on row 100 | 23 |

### 16. VPC NO WAIT

**Can the CPU access the priority controller while both VRAM ports are busy?**

Both chips use mode 3. At cycle 200 of row 100 the ROM begins a sequence that requests a write in each chip and then accesses two VPC ports or reads and rewrites one port. The timing already includes the ordinary video access cycle. Any extra delay suggests that a pending VRAM operation also stalled access to the VPC.

A separate run repeats the two reads and checks both busy bits. If either is clear, the zero waits alone cannot establish that the VPC remained accessible under the intended conditions.

| # | Sequence or flag | Expected result |
|---|---|---|
| 1 | Read the first priority byte and the video instruction selector, one start | 0 extra cycles |
| 2 | Read and rewrite the first priority byte, one start | 0 extra cycles |
| 3 | Read and rewrite window 1's low byte, one start | 0 extra cycles |
| 4–5 | Busy bits of A and B after repeating the reads in check 1 | `$40` each |

## Reversing the read order and checking collisions

The last two tests reverse the order of the status reads and compare collisions in A and B at the same pixel.

### 17. B FIRST

**Does A keep IRQ1 active when the CPU acknowledges B first?**

Both controllers request row 101 with CPU interrupt handling disabled. This time the ROM reads B's status before A's and samples IRQ1 after each read. A must hold the line active until its own status is read.

If test 5 passes but IRQ1 drops early here, check whether the line depends only on B's request. If A's flag also disappears, check whether reading B cleared A.

| # | Read in order | Expected value |
|---|---|---|
| 1 | B's status | `$04` |
| 2 | `$1403 & $02` while A is pending | `$02` |
| 3 | A's status | `$04` |
| 4 | `$1403 & $02` after both reads | `$00` |

### 18. COLLISION OF B

**Does B detect the same first-pixel collision as A, even with both pictures hidden?**

Each chip gets two sprites whose only opaque pixel overlaps at x = 0 on row 100. The ROM enables collision interrupts in one chip at a time. From A's row 99 raster reference, the row 100 raster reference comes 455 cycles later.

From the request for row 100 there are 135 clocks to sync and 264 more to the first pixel. The gap is `(135 + 264) ÷ 3 = 133` fast cycles. This places the collision at cycle 588.

A difference only in B suggests checking B's horizontal position and collision timing. If only the last run misses its interrupt, look for collision detection tied to visible output. That run checks time alone.

| # | Enabled collision source and VPC output | Expected result |
|---|---|---|
| 1–2 | A with only A visible, time and A's status | 588 cycles, `$01` |
| 3–4 | B with only B visible, time and B's status | 588 cycles, `$01` |
| 5 | B with both pictures hidden, time only | 588 cycles |
