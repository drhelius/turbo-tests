# interrupts.pce — When the HuC6280 enters a handler

An [interrupt request](https://github.com/drhelius/turbo-tests/wiki/Interrupts#mask-and-request-registers) can be pending for several instructions. It can also disappear before the handler gets to inspect it. Checking the request only after every instruction has finished updating all its registers can put an interrupt on the wrong side of a load, a store or a change to the interrupt mask.

The ROM uses the timer and the video display controller (VDC) as separate sources. A **handler** is the routine the CPU runs when it accepts a request. It records the address and status the CPU saves on entry.

If the code runs `INX` three times starting with X at zero and the handler saves X equal to 1, exactly one increment finished before entry. The saved return address can identify an equally precise boundary even when the code has no room for an increment.

## Reading the results

The CPU uses its interrupt disable flag (I) to block maskable requests. `CLI` clears I and `SEI` sets it. Each set bit in `$1402` also masks an individual source. In the request register `$1403`, `$04` identifies the timer and `$02` identifies the VDC input, called IRQ1. The other external input, IRQ2, stays masked throughout.

Read `#` as the first failed comparison in that test, `GOT` as its observation and `EXP` as its target. Hexadecimal bytes begin with `$`. Most decimal values are **counts of trials**, even when they match an instruction's cycle count. `SYNC` indicates a timing or interrupt guard failed.

Check basic CPU and timer operation first. Tests 2, 3, 5 and 6 also require a working vertical blank signal from the VDC at the end of the picture. Tests 19, 20 and 22 depend on scanline timing.

The CPU checks whether to enter a handler near the end of an instruction. Call that moment the **decision**. The status it saves on entry may already include a change that came too late for the decision.

## What happens on entry?

The two sources use different [acknowledgments](https://github.com/drhelius/turbo-tests/wiki/Interrupts#clearing-a-request). Writing `$1403` clears a timer request. Reading VDC status at `$0000` returns the pending event flags and clears them.

For a stable timer request the ROM lets a period expire with I set, then stops the timer without clearing its request. For a stable video request it enables the vertical blank interrupt, reads status to clear old flags and waits longer than a frame. These requests let the code choose when to allow entry.

### 1. ENTRY

**Does the stack preserve the state the interrupted program needs?**

With the timer pending, the ROM sets decimal mode (D) and carry (C), then executes `CLI` and `NOP`. The CPU still uses the old I flag for the decision at `CLI`. The `NOP` runs, so the return address should point to the following `SEI`.

Its address depends on the build. `EXP` shows the low or high byte for this ROM. The saved status should have D and C set, I clear and the software break bit (B) clear.

The handler captures its own status before changing it. Entry should set I and clear D for the handler. If only check 5 fails, inspect how `RTI` restores the original flags.

| # | Saved or live state | Expected |
|---|---|---|
| 1–2 | Return address at the next `SEI`, low then high | `LOW(.next)`, `HIGH(.next)` in `test_entry` |
| 3 | Stacked status masked to B, D, I and C | `$09` |
| 4 | Status in the handler, D and I. I is set and D is clear | `$04` |
| 5 | Status after `RTI`, D and C | `$09` |

### 2. ENTRY CYCLES

**How much time does the CPU spend entering the handler?**

A pending vertical blank interrupt occurs once inside a timed sequence. Its handler masks the source to prevent another entry. A separate timer interrupt then stops a stream of two-cycle `NOP` instructions. The farther the CPU gets through that stream, the shorter the sequence was.

The ROM compares two runs with the sequence against two empty runs. A missing or unusable return address in the stream gives `NONE`. Changing the delay before the stream by one cycle in each pair resolves odd lengths.

The CPU uses `RTI` to restore the saved status and return address. After removing the measurement overhead, the main code accounts for 25 cycles, the indirect jump to the handler for 7, and its body and `RTI` for 14. The remaining 8 cycles are entry itself. A total of 25 suggests no video interrupt occurred.

| # | Timed sequence | Fast cycles |
|---|---|---|
| 1 | The complete code with one interrupt, 46 + 8 cycles | 54 |

### 3. PRIORITY

**Which handler runs first with two requests already pending?**

The program prepares both sources before `CLI`. Each handler records its own source and clears its request. Timer priority should put `$04` in the first slot and leave the VDC request for the second.

Two entries in reverse order isolate a priority error. Extra entries suggest a request stayed active after its handler returned.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Number of interrupts | `$02` |
| 2–3 | Source codes in entry order, timer then VDC | `$04`, `$02` |

### 4. MASK

**Does masking a source preserve its request?**

The ROM masks all three sources with `$07` at `$1402`, clears I and runs two `NOP` instructions. The timer handler should stay idle even though the request remains visible.

The timer is stopped. Enabling it in the mask must deliver the existing request once, and the handler's write to `$1403` should clear the bit. A missing bit in check 2 warrants checking request generation as well as masking.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Interrupts while the source is disabled | `$00` |
| 2 | Timer bit of `$1403` while masked | `$04` |
| 3 | Interrupts after the program enables the source | `$01` |
| 4 | Timer bit after the handler acknowledges it | `$00` |

### 5. VDC REQUEST

**Which operation clears a pending video request?**

With vertical blank pending, the ROM writes the timer acknowledge port `$1403`, then disables future vertical blank interrupts in the VDC control register (CR). It checks the video request after each operation. Neither should remove a request already raised.

Reading VDC status at `$0000` returns bit 5 for vertical blank and clears the flag. The request should disappear too. Clearing it on the earlier port write confuses the two sources.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Bit 1 of `$1403` after vertical blank | `$02` |
| 2 | After a write to `$1403` | `$02` |
| 3 | After a write to CR that disables the vertical blank interrupt | `$02` |
| 4 | Bit 5 of the VDC status | `$20` |
| 5 | Bit 1 of `$1403` after that read | `$00` |
| 6 | Bit 5 in a second status read | `$00` |

### 6. LEVEL

**Will an uncleared video request interrupt again immediately?**

Starting with X at zero, the program executes `CLI` and three increments. The VDC handler records X on every entry and waits until entry three to read status. A continuously asserted input should bring the CPU straight back into the handler on each of the first two returns.

One entry suggests the CPU waited for a new transition. Three entries with X at 3 suggest another increment ran after each `RTI`.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Handler entries | `$03` |
| 2 | X saved on the final entry | `$01` |

## Enabling interrupts with a request already pending

Tests 7–11 keep a timer request pending. Each changes the instruction that lets the CPU accept it. Compare the saved state with the number of instructions that actually ran after the change.

### 7. AFTER CLI

**Can the instruction following `CLI` block an interrupt?**

The first run puts three increments after `CLI`. The old I flag still applies to the decision at `CLI`, leaving room for one `INX`. A saved zero alone could mean immediate entry or no entry.

The second run puts `SEI` in that one available slot. It sets I in time for the stacked status, yet the timer should still enter before any increment. The separate entry count catches a canceled interrupt.

| # | Observation | Expected byte |
|---|---|---|
| 1 | X after `CLI` followed by increments | `$01` |
| 2–3 | Entry count and saved X with `CLI`, `SEI` | `$01`, `$00` |
| 4 | Stacked I in the second run | `$04` |

### 8. AFTER PLP

**Does pulling the status register delay a change to I?**

The ROM pushes zero and uses `PLP` to clear I with the timer pending. One instruction still runs, first an `INX` and then, in a separate run, a `SEI`.

The third run reverses the order. `CLI` allows a `PLP` that sets I. The handler should still run once, with X at zero and the restored I bit set on the stack. A missing entry points to applying the pulled flag too soon.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Saved X after `PLP` clears I | `$01` |
| 2–3 | Entry count and X after `PLP`, `SEI` | `$01`, `$00` |
| 4–5 | Entry count and X after `CLI`, `PLP` setting I | `$01`, `$00` |
| 6 | Stacked I in the third run | `$04` |

### 9. AFTER RTI

**Can the CPU interrupt before it executes the return target?**

The ROM builds a stack frame pointing at the first of three increments, with I clear in the saved status. It executes `RTI` while the timer is pending. The restored I flag already applies to this decision.

One entry with X at zero confirms the immediate handoff. X at 1 suggests `RTI` acquired the same delay as `PLP`.

| # | Observation | Expected byte |
|---|---|---|
| 1–2 | Entry count and X at entry | `$01`, `$00` |

### 10. AFTER $1402

**How soon does enabling a source in the mask take effect?**

The timer is pending but masked. After `CLI` and a `NOP` have cleared the CPU restriction, `STA $1402` enables the timer. The decision at the store still uses the previous mask, so one increment should run.

A saved X of zero in the first run can mean immediate entry or no entry. A repeat puts `SEI` directly after the store. A zero entry count here suggests `SEI` prevented an interrupt already due.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Saved X with increments after the write | `$01` |
| 2–3 | Entry count and saved X with `SEI` after the write | `$01`, `$00` |

### 11. BRK FIRST

**Can a pending timer interrupt get ahead of the software break handler?**

The instruction after `CLI` is `BRK`. Unlike `CLI`, `BRK` uses its new I flag immediately. It starts its own handler with I set. After two `NOP` instructions that handler records how many timer entries have occurred. A 1 here exposes early timer service, though it cannot locate the exact point of entry.

Returning from the break restores I clear. The timer should enter before the first increment. Together, the counts check the ordering on both sides of the break.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Timer interrupts observed by the `BRK` handler. `$FF` means the handler did not record a count | `$00` |
| 2 | Final timer entry count | `$01` |
| 3 | X saved by the timer handler | `$00` |

## Measuring the time available for a request

Tests 12–18 and 21 repeat a short sequence at **64 consecutive start times**. In each trial a write starts the timer at reload 0. Measured from the end of that write, the sequence begins 972 through 1035 fast cycles later. The first request comes just after cycle 1024. Moving the sequence one cycle at a time puts the same request before, during or after the instruction being measured.

The handler records the return address. A trial counts only when that address points immediately past the **last instruction in the sequence**. For `LDA` followed by `NOP`, an interrupt between them adds nothing to the count. One immediately after `NOP` adds one.

The number of matching starts measures the distance between two consecutive decisions in fast CPU cycles. For example, an ordinary two-cycle `NOP` normally catches two starts. If the preceding instruction decides one cycle early, the interval grows to three.

Moving an [interrupt decision](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing#the-normal-decision) earlier can take a chance away from one instruction and give it to the next. The counts measure how many starts work, so an equal shift of every decision could pass unnoticed.

### 12. DECISION

**Do ordinary instructions accept requests throughout their duration?**

Each trial measures a single instruction, using RAM for memory operands. If successive decisions occur at the same point in their final cycles, the number of matching return addresses equals the instruction length.

A miss confined to `INC` or `TST` suggests checking that instruction's duration and decision point. A mismatch across the table calls for checking the common timer and delay code.

| # | Final instruction | Matching starts |
|---|---|---|
| 1–2 | `NOP`, `SAX` | 2, 3 |
| 3–4 | `LDA` and `STA` with an absolute address | 5 each |
| 5–6 | `INC` and `TST` with an absolute address | 7, 8 |

### 13. VIDEO DECISION

**Does the extra video cycle come before or after the decision?**

A final access to the VDC or video color encoder (VCE) adds one cycle. The ROM first counts entries after the video instruction and then repeats with a trailing `NOP`. A six-cycle status load admits five starts because its decision comes before the extra cycle.

That leaves three starts for the two-cycle `NOP`. A pair of 6 and 2 places the decision too late. A pair of 5 and 2 suggests the extra cycle vanished altogether.

| # | Final instruction | Matching starts |
|---|---|---|
| 1–2 | VDC status load and the following `NOP` | 5, 3 |
| 3 | `STA` to the VCE palette address port | 5 |
| 4–5 | `ST1` and the following `NOP` | 4, 3 |

### 14. BLOCK DECISION

**Can a request interrupt a block copy between bytes?**

The ROM moves one or four bytes with `TII`. A request during the copy waits for its end, so the count spans all 17 fixed cycles plus 6 per RAM byte.

A one-byte copy to VCE address `$0406` also includes the video cycle before the decision. A count of 23 followed by 3 for the next `NOP` would put that extra cycle on the wrong side of the decision. A pair of 23 and 2 suggests the extra cycle is missing.

| # | Final instruction | Matching starts |
|---|---|---|
| 1–2 | `TII` of 1 and 4 bytes within RAM | 23, 41 |
| 3–4 | One-byte `TII` to the VCE and the following `NOP` | 24, 2 |

### 15. SLOW DECISION

**How wide is the decision interval at low CPU speed?**

Each sequence switches speed with `CSL` and runs a `NOP` before the measured instruction. Both decisions around that instruction now occur at low speed. The starts still advance in fast cycles.

Each slow cycle spans four starts, giving eight for a two-cycle `NOP` and twenty for a five-cycle RAM load. Counts of 2 and 5 would suggest the switch left the timing unchanged.

| # | Final instruction | Matching starts |
|---|---|---|
| 1–2 | `NOP`, and `LDA` with an absolute address | 8, 20 |

## Changing a mask or clearing a request during an instruction

These trials move the request across the very instruction that might block it. Counting entries after that instruction and after a following `NOP` separates a change that acts immediately from one that acts a decision later.

### 16. SEI RACE

**Can the handler see I set even when `SEI` failed to prevent entry?**

With interrupts enabled, two starts place a request in time for the decision at `SEI`. The CPU still uses the old I flag for that decision. By the time it saves status, `SEI` has set I.

A zero count in check 1 suggests the CPU applied the new I flag to the decision at `SEI`. The ROM begins with `$04` and ANDs it with **every matching saved status**. A clear I in either match makes check 2 fail. Check 1 independently requires two matches. A separate sweep ending in `NOP` must give none because the new flag now blocks entry.

| # | Observation | Expected |
|---|---|---|
| 1 | Entries immediately after `SEI` | 2 |
| 2 | Stacked I bit, AND across both placements | `$04` |
| 3 | Entries immediately after the following `NOP` | 0 |

### 17. MASK RACE

**Can a mask write cancel an interrupt due at the end of the store?**

The program loads `$07` and writes it to `$1402`. All five positions in the store's usual interval should still give entry. A zero count suggests the new mask applied to the store's own decision.

The second sweep adds a `NOP`. Any entry immediately after it suggests the new mask took effect too late.

| # | Observation | Matching starts |
|---|---|---|
| 1 | Entries immediately after `STA $1402` | 5 |
| 2 | Entries immediately after the following `NOP` | 0 |

### 18. ACK RACE

**Can acknowledging a timer request prevent entry during the same store?**

The ROM writes zero to `$1403` while the timer request moves through `STZ`. Clearing the source itself can prevent entry. At high speed only one of the usual five starts should still enter immediately after the store.

The timing model keeps a request visible to the CPU for three master clocks from its arrival, even if a write has cleared the bit. One fast CPU cycle is three clocks, so only one start fits that interval.

For example, in [timer alignment 1](https://github.com/drhelius/turbo-tests/wiki/Timer-edges#three-power-on-alignments) the request arrives at master clock 3081 from the end of the start write.

For a fast store ending at cycle 1028 the CPU decides one master clock before the end, at `1028 × 3 − 1 = 3083`. It can still accept that request. Holding it for only two clocks would give zero matches there. Counting entries cannot tell us whether the flag was still set inside the handler.

The second sweep switches the CPU to low speed with `CSL` and executes a `NOP` before the store. The slow store spans twenty fast cycles. The same model predicts one match, and the test accepts zero through two. Five fast matches would suggest the acknowledge never influences that decision.

| # | Observation | Matching starts |
|---|---|---|
| 1 | Entries immediately after `STZ $1403` | 1 |
| 2 | Entries immediately after slow `STZ $1403` | 0–2 |

## Display timing and waits

For tests 19, 20 and 22, the ROM uses the VDC's raster interrupt, a request tied to a chosen display row. Cycle 0 is the first fast CPU boundary after that row's raster request, one to three master clocks later. An instruction already in progress can delay entry.

Rows here are 455 fast cycles apart. The ROM uses three interrupts four rows apart to align each run. A failed alignment can produce `SYNC`. Test 21 returns to the timer sweep to isolate video port timing.

### 19. STATUS RACE

**Can reading status clear the flag yet leave the interrupt due?**

The ROM schedules 32 starts at cycles 329–360 of row 100. After 94 cycles of setup, `LDA $0000` begins at 423–454, sweeping the read across the request for row 101. The handler saves the return address and reads VDC status itself. It preserves A so the ROM can compare both reads of the raster flag, bit 2 of VDC status.

Five starts should enter immediately after the load. In all five the load sees the raster flag and the handler finds it clear. A low first count suggests the status read canceled the interrupt. A low second count alone points to which read saw the flag or whether the first read cleared it.

| # | Observation | Matching starts |
|---|---|---|
| 1 | Entries immediately after the read | 5 |
| 2 | Among those entries, raster flag seen only by the load | 5 |

### 20. VRAM WAIT

**Does a long video memory wait reopen the interrupt decision?**

At cycle 199 of row 98 the ROM starts a sequence with the memory width register set to `$0013` for [video RAM (VRAM) access mode 3](https://github.com/drhelius/turbo-tests/wiki/Waits#waiting-through-a-mode-3-row). In this mode the VDC cannot serve the CPU’s word request while it fetches the background.

The ROM starts the timer, waits 440 `NOP` instructions and uses `ST2` to submit a word write. The following `ST1` needs the same port while that write is still pending. It normally stalls for more than 200 cycles. The ROM counts increments before entry. It does not measure the length of the stall.

The timer request falls inside that wait, after the decision for `ST1`. The next `INX` runs before entry. X at zero suggests another decision during or after the stall. X at 4 can indicate too little waiting. The saved value stays at `$FF` if the handler never runs. Check MODE 3 ROW in `vram.pce` to isolate the wait itself.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Timer handler entries | `$01` |
| 2 | X saved by the handler | `$01` |

### 21. TWO ACCESSES

**Which extra cycle matters when the instruction touches video twice?**

The 64 timer starts now cover three nine-cycle instructions at unused VCE address `$0406`. `INC` and `TSB` read and then write. The read's extra cycle comes before the decision, while the extra cycle of the final write comes after it.

`TST` reads once and still has work left after its read. Its decision includes all nine cycles. If `INC` also gives 9, check whether the final write delayed the decision. The following `NOP` should gain one start only after `INC`.

| # | Final instruction | Matching starts |
|---|---|---|
| 1 | `INC $0406` | 8 |
| 2 | `NOP` after `INC` | 3 |
| 3 | `TSB $0406` | 8 |
| 4 | `TST #1,$0406` | 9 |
| 5 | `NOP` after `TST` | 2 |

### 22. SLOW STATUS

**Does a slow status read clear the request in time to prevent entry?**

The ROM repeats the 32 starts at 329–360 of row 100 and inserts `CSL` before the load. The switch takes six fast cycles, so the slow load begins at 429–460. At low speed more time separates the status read from the interrupt decision.

For a load ending at master clock `z`, the [status read](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing#vdc-status-reads) includes requests through `z − 19` and the CPU decides at `z − 16`.

That leaves three clocks, `z − 18` through `z − 16`, where the read misses the flag but the handler still gets it. Each start moves the load by three master clocks, so exactly one start should enter immediately after it. Many matches suggest the read failed to remove the request soon enough.

| # | Observation | Matching starts |
|---|---|---|
| 1 | Entries immediately after the slow load | 1 |
| 2 | Among those entries, raster flag seen only by the handler | 1 |
