# interrupts

How the HuC6280 takes an interrupt: what it saves, how long it needs, and which instruction is the last one before the handler. Tests 1–11 focus on instruction order. ENTRY CYCLES also measures the time to enter the handler. The second half, from DECISION, finds the exact cycle in which each instruction decides. The documentation is in [Interrupts](../docs/README.md#8-interrupts).

Most tests use the timer, so run [timer](../timer) first. Tests 2, 3, 5 and 6 use the vertical blank. STATUS RACE, VRAM WAIT and SLOW STATUS use raster interrupts for timing. IRQ2 stays masked.

**1 – ENTRY**: the state that the CPU saves when it goes to the handler, with D and C set.

| # | Check | Expected |
|---|---|---|
| 1–2 | Address in the stack, low and high: the next instruction | It depends on the ROM |
| 3 | Status in the stack: B, D, I and C. B is clear | `$09` |
| 4 | Status in the handler: D and I. I is set and D is clear | `$04` |
| 5 | Status after `RTI`: D and C | `$09` |

**2 – ENTRY CYCLES**: the CPU needs 8 cycles to go to the handler.

| # | Check | Expected |
|---|---|---|
| 1 | The complete code with one interrupt, 46 + 8 cycles | 54 |

**3 – PRIORITY**: the timer and the VDC have a request when the program enables the interrupts.

| # | Check | Expected |
|---|---|---|
| 1 | Number of interrupts | `$02` |
| 2–3 | The first one is the timer, and the second one the VDC | `$04`, `$02` |

**4 – MASK**: a source disabled in `$1402` does not interrupt, but its request waits.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts while the source is disabled | `$00` |
| 2 | Timer bit of `$1403` while masked | `$04` |
| 3 | Interrupts after the program enables the source | `$01` |
| 4 | Timer bit after the handler acknowledges it | `$00` |

**5 – VDC REQUEST**: only a read of the VDC status clears a request of the VDC.

| # | Check | Expected |
|---|---|---|
| 1 | The request in `$1403` after a vertical blank | `$02` |
| 2 | After a write to `$1403` | `$02` |
| 3 | After a write to CR that disables the vertical blank | `$02` |
| 4 | The VDC status | `$20` |
| 5 | The request after that read | `$00` |
| 6 | A second read of the status | `$00` |

**6 – LEVEL**: if the handler does not read the status, the interrupt comes again after its `RTI`, before any other instruction. This handler reads it the third time.

| # | Check | Expected |
|---|---|---|
| 1 | Number of interrupts | `$03` |
| 2 | Instructions of the program that ran before the last one | `$01` |

**7 – AFTER CLI**: with a request pending, exactly one more instruction runs after `CLI`.

| # | Check | Expected |
|---|---|---|
| 1 | `INX` that ran before the interrupt | `$01` |
| 2–3 | `CLI`, `SEI`, `INX`: there is one interrupt, after the `SEI` and before the `INX` | `$01`, `$00` |
| 4 | Flag I in the stack in that case | `$04` |

**8 – AFTER PLP**: the same when `PLP` clears I. After `CLI`, a `PLP` that sets I is still the only instruction that runs before the interrupt.

| # | Check | Expected |
|---|---|---|
| 1 | `INX` that ran before the interrupt | `$01` |
| 2–3 | `PLP`, `SEI`, `INX`: interrupts, and `INX` before it | `$01`, `$00` |
| 4–5 | `CLI`, and a `PLP` that sets I: interrupts, and `INX` before it | `$01`, `$00` |
| 6 | Flag I in the stack in that case. `PLP` has already set it | `$04` |

**9 – AFTER RTI**: an `RTI` that clears I is different. No instruction runs before the interrupt.

| # | Check | Expected |
|---|---|---|
| 1–2 | Interrupts, and `INX` before it | `$01`, `$00` |

**10 – AFTER $1402**: a write to `$1402` that enables a pending request also lets one more instruction run.

| # | Check | Expected |
|---|---|---|
| 1 | `INX` that ran before the interrupt | `$01` |
| 2–3 | The same with `SEI` after the write: interrupts, and `INX` before it | `$01`, `$00` |

**11 – BRK FIRST**: `CLI` and `BRK` with a request pending. `BRK` sets I, and the request waits until its handler ends.

| # | Check | Expected |
|---|---|---|
| 1 | Timer interrupts observed by the `BRK` handler. `$FF` means the handler did not record a count | `$00` |
| 2 | Interrupts at the end | `$01` |
| 3 | `INX` that ran before the interrupt | `$00` |

**12 – DECISION**: the CPU decides near the end of each instruction. The test starts one instruction 64 times, one cycle later each time, around a timer request. It counts how many starts give the interrupt just after that instruction. If the decision is always at the same distance from the end, the count is the length of the instruction.

| # | Check | Expected |
|---|---|---|
| 1–2 | `NOP`, `SAX` | 2, 3 |
| 3–4 | `LDA` and `STA` with an absolute address | 5 each |
| 5–6 | `INC` and `TST` with an absolute address | 7, 8 |

**13 – VIDEO DECISION**: the extra cycle of an access to the video chips comes after the decision, if the access is in the last cycle of the instruction. So the requests that arrive in that cycle go to the next instruction.

| # | Check | Expected |
|---|---|---|
| 1–2 | `LDA` of the VDC status, and the `NOP` after it | 5, 3 |
| 3 | `STA` in the VCE | 5 |
| 4–5 | `ST1`, and the `NOP` after it | 4, 3 |

**14 – BLOCK DECISION**: a block transfer takes no interrupt until its end. Its extra cycles come before the decision.

| # | Check | Expected |
|---|---|---|
| 1–2 | `TII` of 1 and 4 bytes in the RAM | 23, 41 |
| 3–4 | `TII` of 1 byte to the VCE, and the `NOP` after it | 24, 2 |

**15 – SLOW DECISION**: the same at low speed, where each cycle counts 4.

| # | Check | Expected |
|---|---|---|
| 1–2 | `NOP`, and `LDA` with an absolute address | 8, 20 |

**16 – SEI RACE**: `SEI` does not stop a request that comes before its own decision.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after `SEI` | 2 |
| 2 | Flag I in the stack: it is set, although there was an interrupt | `$04` |
| 3 | Starts that give it one instruction later | 0 |

**17 – MASK RACE**: the same with a write to `$1402` that disables the source.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after `STA $1402` | 5 |
| 2 | Starts that give it one instruction later | 0 |

**18 – ACK RACE**: a write to `$1403` clears the request in the last cycle of `STZ`, before the decision. A request that arrives in the final cycle can still reach the handler, even if the request bit has already cleared.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after `STZ $1403` | 1 |
| 2 | The same at low speed. The value depends on the power-on | 0–2 |

**19 – STATUS RACE**: the raster interrupt arrives while the CPU reads the VDC status. The read gets the flag and clears it, but the interrupt can come too, and then the handler finds an empty status.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after the read | 5 |
| 2 | Of those five, how many reads saw the raster flag and left it clear in the handler | 5 |

**20 – VRAM WAIT**: in VRAM mode 3, `ST2` starts a word write and the following `ST1` waits more than 200 cycles for it to finish. The timer request comes during this wait. The CPU has already decided whether to take an interrupt after `ST1`, so one `INX` runs before the handler. Check MODE 3 ROW in [vram](../vram) if the wait is wrong.

| # | Check | Expected |
|---|---|---|
| 1 | Interrupts | `$01` |
| 2 | Number of `INX` before the handler. `$00` suggests a decision after the wait. `$04` can mean a short or missing wait | `$01` |

**21 – TWO ACCESSES**: `INC`, `TSB` and `TST` take 9 cycles with an address of the video chips, but the CPU does not [decide](../docs/README.md#83-the-moment-of-the-decision) in the same cycle in all of them. Only the extra cycle of an access in the last cycle comes after the decision. `INC` and `TSB` write in their last cycle, and `TST` reads one cycle before its end. The numbers are counts of 64 starts, as in the test 12.

| # | Check | Expected |
|---|---|---|
| 1 | `INC $0406` | 8 |
| 2 | `NOP` after it. It has the cycle that `INC` left | 3 |
| 3 | `TSB $0406` | 8 |
| 4 | `TST #1,$0406` | 9 |
| 5 | `NOP` after it | 2 |

**22 – SLOW STATUS**: the test 19 with the read at low speed. The read is now far from the end of the instruction, and it normally [stops the interrupt](../docs/README.md#85-several-requests-and-requests-that-disappear). In only one of the 32 starts the request comes in the 3 clocks between the read and the decision.

| # | Check | Expected |
|---|---|---|
| 1 | Starts that give the interrupt just after the read. A large number means that the read does not stop the interrupt | 1 |
| 2 | How many of them found the raster flag in the handler, and not in the read | 1 |
