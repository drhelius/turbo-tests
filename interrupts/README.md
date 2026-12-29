# interrupts

Run [timer](../timer) first. Tests 2, 3, 5 and 6 need vertical blank. STATUS RACE, VRAM WAIT and SLOW STATUS use raster timing. IRQ2 stays masked.

Tests 1–11 check saved state, entry order, counts and timing. From DECISION onward, the sweeps count placements that produce each outcome. VRAM WAIT uses one placement. An aggregate can establish a window's width without locating its first cycle.

## 1. ENTRY

A stopped timer leaves its request pending while the program runs `SED`, `SEC`, `CLI` and `NOP`. The interrupt must follow `NOP`, so the stack holds the address of the next `SEI` and a status with D and C set and I and B clear.

The handler copies its own status, which must have I set and D clear. A failure only in check 5 means D or C was not restored after `RTI`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Return address at the next `SEI`, low then high | `LOW(.next)`, `HIGH(.next)` in `test_entry` |
| 3 | Status in the stack: B, D, I and C. B is clear | `$09` |
| 4 | Status in the handler: D and I. I is set and D is clear | `$04` |
| 5 | Status after `RTI`: D and C | `$09` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_entry`](interrupts.asm#L93)

## 2. ENTRY CYCLES

A pending vertical blank request enters the handler once inside a timed block at high speed. The timer interrupts a stream of `NOP`s after the block, and a reference run without the block removes the overhead.

The program, `JMP (abs)`, handler and `RTI` use 46 cycles, which leaves 8 for the entry. A result of 25 means the interrupt never came. Check the instruction lengths before changing the entry time after any other error.

| # | Check | Expected |
|---|---|---|
| 1 | The complete code with one interrupt, 46 + 8 cycles | 54 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_cycles`](interrupts.asm#L127)

## 3. PRIORITY

The timer and vertical blank requests are both pending before `CLI`. Each handler records its source and acknowledges its own request, so the order must be `$04` for the timer and then `$02` for the VDC.

Two interrupts in the opposite order mean the priority is reversed. A count above `$02` means a request survived its acknowledge.

| # | Check | Expected |
|---|---|---|
| 1 | Number of interrupts | `$02` |
| 2–3 | The first one is the timer, and the second one the VDC | `$04`, `$02` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_priority`](interrupts.asm#L157)

## 4. MASK

The timer request is pending while `$1402` holds `$07`. With I clear, two `NOP`s must run without an interrupt, and bit 2 of `$1403` must still read as set.

Enabling the timer must then deliver that same request once, and the write to `$1403` in the handler must clear the bit. A clear bit in check 2 can mean the timer never made a request, or the mask hid or discarded it.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts while the source is disabled | `$00` |
| 2 | Timer bit of `$1403` while masked | `$04` |
| 3 | Interrupts after the program enables the source | `$01` |
| 4 | Timer bit after the handler acknowledges it | `$00` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_mask`](interrupts.asm#L198)

## 5. VDC REQUEST

The program waits for a vertical blank with I set, then tries to remove its request in three ways. A write to `$1403` and a write to CR that disables the vertical blank interrupt must both leave bit 1 of `$1403` set.

A read of the VDC status must return bit 5 and clear both the flag and the request. A failure in check 2 means the `$1403` write acknowledges the VDC as if it were the timer.

| # | Check | Expected |
|---|---|---|
| 1 | Bit 1 of `$1403` after vertical blank | `$02` |
| 2 | After a write to `$1403` | `$02` |
| 3 | After a write to CR that disables the vertical blank interrupt | `$02` |
| 4 | Bit 5 of the VDC status | `$20` |
| 5 | Bit 1 of `$1403` after that read | `$00` |
| 6 | Bit 5 in a second status read | `$00` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_vdc`](interrupts.asm#L224)

## 6. LEVEL

The handler ignores the VDC status on its first two entries and reads it on the third. The request stays active, so all three entries must happen after the first `INX`, with no program instruction between an `RTI` and the next entry.

A count of `$01` suggests an edge-triggered input. A count of `$03` with X at `$03` means one instruction ran after each `RTI`.

| # | Check | Expected |
|---|---|---|
| 1 | Number of interrupts | `$03` |
| 2 | Instructions of the program that ran before the last one | `$01` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_level`](interrupts.asm#L251)

## 7. AFTER CLI

A timer request is pending before `CLI`. In the first run, exactly one `INX` must execute before the handler. In the second run, `SEI` follows `CLI` and must take that single place, so the interrupt still comes with X at 0 and I set in the stacked status.

If check 1 reads `$00`, the interrupt came directly after `CLI` or never came. If check 2 reads `$00`, `SEI` cancels it.

| # | Check | Expected |
|---|---|---|
| 1 | `INX` that ran before the interrupt | `$01` |
| 2–3 | `CLI`, `SEI`, `INX`: there is one interrupt, after the `SEI` and before the `INX` | `$01`, `$00` |
| 4 | Flag I in the stack in that case | `$04` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_cli`](interrupts.asm#L284)

## 8. AFTER PLP

`PLP` changes I in three runs with a timer request pending. A `PLP` that clears I must let one `INX` run, or one `SEI` if that comes next.

In the third run, `CLI` precedes a `PLP` that sets I, and the interrupt must still follow that `PLP` with I set in the stacked status. A count of `$00` in check 4 means the new I flag blocked the interrupt too early.

| # | Check | Expected |
|---|---|---|
| 1 | `INX` that ran before the interrupt | `$01` |
| 2–3 | `PLP`, `SEI`, `INX`: interrupts, and `INX` before it | `$01`, `$00` |
| 4–5 | `CLI`, and a `PLP` that sets I: interrupts, and `INX` before it | `$01`, `$00` |
| 6 | Flag I in the stack in that case. `PLP` has already set it | `$04` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_plp`](interrupts.asm#L308)

## 9. AFTER RTI

The program builds a stack frame with I clear and executes `RTI` with a timer request pending. The interrupt must come before the first `INX` at the return address, unlike the delay after `CLI` or `PLP`.

X at `$01` means `RTI` uses the old I flag for its decision. The count separates a correct X of 0 from an interrupt that never came.

| # | Check | Expected |
|---|---|---|
| 1–2 | Interrupts, and `INX` before it | `$01`, `$00` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_rti`](interrupts.asm#L347)

## 10. AFTER $1402

The timer request is pending and masked, and I is already clear. `STA $1402` then enables the source. One `INX` must run before the handler, and in the second run a `SEI` must take that place without canceling the interrupt.

`$00` in check 1 means the interrupt came directly after `STA` or never came. `$00` in check 2 means `SEI` stopped the interrupt.

| # | Check | Expected |
|---|---|---|
| 1 | `INX` that ran before the interrupt | `$01` |
| 2–3 | The same with `SEI` after the write: interrupts, and `INX` before it | `$01`, `$00` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_after_mask`](interrupts.asm#L368)

## 11. BRK FIRST

`BRK` is the single instruction that runs after `CLI` with a timer request pending. It sets I, so its handler must start and finish before the timer handler.

The `BRK` handler records the timer count after two `NOP`s, and its `RTI` must then admit the timer interrupt before the first `INX`. `$01` in check 1 means the timer interrupted before that sample, either after `CLI` or after `BRK`.

| # | Check | Expected |
|---|---|---|
| 1 | Timer interrupts observed by the `BRK` handler. `$FF` means the handler did not record a count | `$00` |
| 2 | Interrupts at the end | `$01` |
| 3 | `INX` that ran before the interrupt | `$00` |

[Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [`test_brk`](interrupts.asm#L399)

## 12. DECISION

The ROM starts the timer at high speed with reload 0. An indirect jump places the instruction sequence at 64 consecutive starts, from cycle 972 through 1035 after the start write. A trial counts only if the return address on the stack points just past the instruction under test.

The count is the distance between the previous decision and this one, so it equals the instruction length when both decisions are equally far from the end. An error in one count points to that instruction's length or decision cycle. An error in all of them points to the timer or the common rule.

| # | Check | Expected |
|---|---|---|
| 1–2 | `NOP`, `SAX` | 2, 3 |
| 3–4 | `LDA` and `STA` with an absolute address | 5 each |
| 5–6 | `INC` and `TST` with an absolute address | 7, 8 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_decision`](interrupts.asm#L556)

## 13. VIDEO DECISION

The 64-start sweep now uses instructions that access the VDC or VCE in their last nominal cycle. The CPU decides before the extra cycle of that access, so `LDA` and `STA` count 5 and `ST1` counts 4.

The following `NOP` inherits the extra cycle and counts 3. Counts of 6 and 2 for `LDA` and `NOP` put the extra cycle before the decision. Counts of 5 and 2 suggest that the extra cycle is missing.

| # | Check | Expected |
|---|---|---|
| 1–2 | `LDA` of the VDC status, and the `NOP` after it | 5, 3 |
| 3 | `STA` in the VCE | 5 |
| 4–5 | `ST1`, and the `NOP` after it | 4, 3 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_video`](interrupts.asm#L578)

## 14. BLOCK DECISION

`TII` runs from RAM to RAM with 1 and 4 bytes, and from RAM to `$0406` with 1 byte. The interrupt must wait for the end of the transfer, so the counts are the complete lengths of 23, 41 and 24 cycles.

The extra VCE cycle belongs to the transfer, and the following `NOP` keeps its count of 2. A 23 in check 3 suggests the extra cycle is missing or comes after the decision. In the latter case check 4 also gives 3.

| # | Check | Expected |
|---|---|---|
| 1–2 | `TII` of 1 and 4 bytes in the RAM | 23, 41 |
| 3–4 | `TII` of 1 byte to the VCE, and the `NOP` after it | 24, 2 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_block`](interrupts.asm#L601)

## 15. SLOW DECISION

The program executes `CSL` and one `NOP`, then sweeps a second `NOP` or an `LDA` at low speed. The starts still move by one high-speed cycle, so each low-speed cycle covers 4 of them and the counts are 8 and 20.

Counts of 2 and 5 mean the instruction still runs at high speed. Other values point to the decision moment or the speed ratio.

| # | Check | Expected |
|---|---|---|
| 1–2 | `NOP`, and `LDA` with an absolute address | 8, 20 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_slow`](interrupts.asm#L618)

## 16. SEI RACE

Move the timer request across `SEI`. Two placements should still enter the handler immediately after the instruction. Check 2 inspects the stacked I flag saved from the last of those placements. It must already be set.

No start may interrupt after the following `NOP`. A 0 in check 1 means the new I flag acts on the decision of `SEI` itself. A nonzero value in check 3 means it acts one instruction late.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after `SEI` | 2 |
| 2 | Flag I in the stack: it is set, although there was an interrupt | `$04` |
| 3 | Starts that give it one instruction later | 0 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_sei`](interrupts.asm#L632)

## 17. MASK RACE

`STA $1402` disables the timer while its request moves across the instruction. The write happens in the last cycle, but the decision still uses the old mask, so all 5 starts must reach the handler.

The `NOP` after it must give 0. A 0 in check 1 means the new mask cancels a request that arrived during the `STA`. A nonzero value in check 2 means the mask takes effect too late.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after `STA $1402` | 5 |
| 2 | Starts that give it one instruction later | 0 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_mask_race`](interrupts.asm#L646)

## 18. ACK RACE

Sweep a timer request across `STZ $1403`. Acknowledgment can prevent entry after this instruction even when the request arrived during it. A count of 5 means the fast write never affects its own interrupt decision.

The three-clock hold model gives one immediate entry at each speed. In alignment 1, a two-clock hold expires just before the fast decision and gives zero hits. The second check allows a wider interval at low speed.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after `STZ $1403` | 1 |
| 2 | Starts that enter immediately after the slow `STZ`. The ROM accepts the full range shown | 0–2 |

[Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [`test_ack_race`](interrupts.asm#L660)

## 19. STATUS RACE

Move the start of `LDA $0000` from cycle 423 through 454 relative to the raster interrupt for row 100. This sweeps the high-speed read across row 101 request. The interrupt must follow the read in 5 starts, the same count as in VIDEO DECISION.

In all of them the read must return the raster flag and the handler must find it clear. A low value in check 1 suggests that the status read cancels the interrupt. A low value only in check 2 means the first read missed the flag or did not clear it.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after the read | 5 |
| 2 | Of those five, how many reads saw the raster flag and left it clear in the handler | 5 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_status_race`](interrupts.asm#L692)

## 20. VRAM WAIT

Start the sequence at cycle 199 on row 98 with MWR `$0013`. VRAM access mode 3 makes `ST1` wait more than 200 cycles after `ST2` starts a word write. The timer starts before 440 `NOP`s, which place its request inside that wait.

The CPU has already made the decision for `ST1`, so one `INX` must run before the handler. X at `$00` suggests a decision after the wait. X at `$04` can mean a short or missing wait, and `$FF` means the handler never ran.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts | `$01` |
| 2 | Number of `INX` before the handler. `$00` suggests a decision after the wait. `$04` can mean a short or missing wait | `$01` |

[CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [`test_wait`](interrupts.asm#L798)

## 21. TWO ACCESSES

`INC`, `TSB` and `TST` take 9 cycles at `$0406`, but their decisions differ. `INC` and `TSB` write in their last nominal cycle, so one extra cycle falls after the decision and they count 8.

`TST` reads one cycle earlier and counts all 9. The `NOP` after `INC` must count 3, and the one after `TST` must count 2. A 9 for `INC` means the emulator puts every extra cycle before the decision.

| # | Check | Expected |
|---|---|---|
| 1 | `INC $0406` | 8 |
| 2 | `NOP` after it. It has the cycle that `INC` left | 3 |
| 3 | `TSB $0406` | 8 |
| 4 | `TST #1,$0406` | 9 |
| 5 | `NOP` after it | 2 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_two`](interrupts.asm#L841)

## 22. SLOW STATUS

This is the STATUS RACE sweep with `CSL` before the status read. At low speed the read is far enough from the decision to cancel nearly every interrupt that arrives during the instruction.

Exactly one start must enter the handler immediately after the read. In that case the read misses the flag and the handler finds it. A large count in check 1 means the read does not cancel the request in time.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after the read. A large number means that the read does not stop the interrupt | 1 |
| 2 | How many of them found the raster flag in the handler, and not in the read | 1 |

[When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [`test_slow_status`](interrupts.asm#L712)
