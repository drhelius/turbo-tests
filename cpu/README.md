# cpu

The HuC6280: the instructions that the 65C02 does not have, the length of the instructions and the cycle in which they access the bus. The tests 1 to 8 check results and do not need exact timing. Start with them. The documentation is in [The CPU and the video chips](../docs/README.md#7-the-cpu-and-the-video-chips).

The lengths are measured with the timer, so a wrong timer also breaks the tests 9 to 22. Run [timer](../timer) first. "2 + 5" in a table means an instruction of 2 cycles, which prepares the case, and one of 5. The low speed is 4 times slower, and its cycles are counted here as 4.

**1 – SWAP AND CLEAR**: `SAX`, `SAY`, `SXY` and the instructions that put 0 in a register. A is `$12`, X is `$34` and Y is `$56`.

| # | Check | Expected |
|---|---|---|
| 1–2 | `SAX`: A and X | `$34`, `$12` |
| 3–4 | `SAY`: A and Y | `$56`, `$12` |
| 5–6 | `SXY`: X and Y | `$56`, `$34` |
| 7 | `CLA`, `CLX` and `CLY`: A, X and Y joined with OR | `$00` |
| 8 | `LDA #$FF` and `CLA`: flags N and Z. `CLA` does not change them | `$80` |

**2 – T FLAG**: after `SET`, an immediately following `ORA`, `AND`, `EOR` or `ADC` uses the zero-page byte selected by X. A stays unchanged.

| # | Check | Expected |
|---|---|---|
| 1–2 | `ORA #$06` with `$41` in memory and A = `$80`: memory and A | `$47`, `$80` |
| 3–4 | `AND #$3C` with `$F3` | `$30`, `$80` |
| 5–6 | `EOR #$FF` with `$F0` | `$0F`, `$80` |
| 7–8 | `ADC #$13` with `$21` | `$34`, `$80` |
| 9–10 | Two `ORA` after one `SET`: the first one changes the memory and the second one A | `$47`, `$81` |
| 11 | `SET`, `NOP`, `ORA #$01`: the `NOP` clears the flag, so A changes | `$81` |

**3 – DECIMAL**: additions and subtractions with D set. Each case checks the result and the carry.

| # | Check | Expected |
|---|---|---|
| 1–2 | 15 + 27 | `$42`, `$00` |
| 3–4 | 99 + 01 | `$00`, `$01` |
| 5–6 | 58 + 46 + 1 | `$05`, `$01` |
| 7–8 | 42 − 15 | `$27`, `$01` |
| 9–10 | 10 − 20 | `$90`, `$00` |

**4 – BITS**

| # | Check | Expected |
|---|---|---|
| 1 | `TSB` with A = `$33` and `$F0` in memory | `$F3` |
| 2 | `TRB` with A = `$33` | `$C0` |
| 3 | `SMB3` and `RMB7` | `$48` |
| 4 | `BBS3` jumps and `BBR3` does not | `$02` |
| 5 | `TST #$3F` with `$C0` in memory: N, V and Z | `$C2` |
| 6 | `BIT` with A = `$41` and `$40` in memory: N, V and Z. V comes from the memory, and Z from the AND | `$40` |

**5 – ZERO PAGE WRAP**: the zero page is in `$2000–$20FF`. A pointer in its last byte continues in `$2000`. The byte to read is `$77`.

| # | Check | Expected |
|---|---|---|
| 1 | `LDA [$20FF]` | `$77` |
| 2 | `LDA [$20FF],Y` with Y = 0 | `$77` |
| 3 | `LDA [$2000,X]` with X = 255 | `$77` |
| 4 | `LDA $FF,X` of the zero page with X = 1 reads `$2000` | `$30` |

**6 – MAPPING**

| # | Check | Expected |
|---|---|---|
| 1 | `TMA` after `TAM` | `$07` |
| 2 | A byte of the bank 1 of the ROM through MPR3 | `$EA` |
| 3–4 | `TAM` with two bits set writes MPR3 and MPR4 | `$02` each |
| 5 | The RAM through two registers at the same time | `$5C` |

**7 – BRK AND STACK**: `BRK` with D and C set and I clear.

| # | Check | Expected |
|---|---|---|
| 1 | Number of times that the handler runs | `$01` |
| 2–3 | Address in the stack: two bytes after the `BRK`, low and high | It depends on the ROM |
| 4 | Status in the stack: B, D, I and C | `$19` |
| 5 | Status in the handler: D, I and C. I is set and D is clear | `$05` |
| 6 | Status after `RTI`: D, I and C | `$09` |

**8 – BLOCK TRANSFER**: the source is `$11 $22 $33 $44`.

| # | Check | Expected |
|---|---|---|
| 1–4 | `TII` of 4 bytes: the byte before, the first one, the last one and the byte after | `$00`, `$11`, `$44`, `$00` |
| 5–6 | `TDD` of 4 bytes: the first one and the last one | `$11`, `$44` |
| 7–8 | `TIN` of 3 bytes: the destination and the next address | `$33`, `$00` |
| 9–10 | `TIA` of 4 bytes: the two addresses of the destination | `$33`, `$44` |
| 11–12 | `TAI` of 4 bytes: the bytes 2 and 3 of the destination | `$11`, `$22` |
| 13–15 | A, X and Y after the final `TII` | `$12`, `$34`, `$56` |
| 16 | Last byte copied by that same `TII` | `$44` |

**9 – BASIC CYCLES**

| # | Check | Expected |
|---|---|---|
| 1–5 | `NOP`, `LDA #`, `INX`, `ASL A`, `CLA` | 2 each |
| 6 | `SAX` | 3 |
| 7–8 | `PHA`, `PLA` | 3, 4 |
| 9 | `TMA` | 4 |
| 10 | `PHA`, `LDA #`, `TAM` and `PLA`: 3 + 2 + 5 + 4 | 14 |
| 11 | `CSH` at high speed | 3 |

**10 – BRANCH CYCLES**

| # | Check | Expected |
|---|---|---|
| 1 | Branch not taken, 2 + 2 | 4 |
| 2 | Branch taken, 2 + 4 | 6 |
| 3–4 | `BRA`, `JMP` | 4 each |
| 5 | `JSR` and `RTS`, 7 + 7 | 14 |
| 6 | `BSR` and `RTS`, 8 + 7 | 15 |
| 7 | `JMP [address]` | 7 |
| 8–9 | `BBS` not taken, `BBR` taken | 6, 8 |
| 10 | `RTI` of 7 cycles, with 13 cycles to prepare it | 20 |
| 11 | `JMP` and a `BRA` to another page, 4 + 4. There is no extra cycle | 8 |

**11 – MEMORY CYCLES**: an index that crosses a page does not take more cycles.

| # | Check | Expected |
|---|---|---|
| 1–2 | `LDA` and `STA` of the zero page | 4 each |
| 3 | `LDA` of the zero page with X, 2 + 4 | 6 |
| 4–6 | `LDA`, `STA` and `STZ` with an absolute address | 5 each |
| 7–8 | `LDA` and `STA` with an absolute address and X, and a page crossed, 2 + 5 | 7 each |
| 9 | `LDA [zp]` | 7 |
| 10 | `LDA [zp],Y` with a page crossed, 2 + 7 | 9 |
| 11 | `LDA [zp,X]`, 2 + 7 | 9 |
| 12 | `STA [zp]` | 7 |

**12 – MODIFY CYCLES**

| # | Check | Expected |
|---|---|---|
| 1–2 | `INC` of the zero page, and with an absolute address | 6, 7 |
| 3 | `INC` with an absolute address and X, 2 + 7 | 9 |
| 4–5 | `ASL` of the zero page, `LSR` with an absolute address | 6, 7 |

**13 – BIT CYCLES**

| # | Check | Expected |
|---|---|---|
| 1 | `SMB0` | 7 |
| 2–3 | `TSB` of the zero page, and with an absolute address | 6, 7 |
| 4 | `TRB` with an absolute address | 7 |
| 5–6 | `TST` of the zero page, and with an absolute address | 7, 8 |
| 7 | `TST` with an absolute address and X, 2 + 8 | 10 |
| 8 | `BIT` with an absolute address | 5 |

**14 – T AND D CYCLES**: an instruction that uses T takes 3 cycles more, and `ADC` or `SBC` in decimal mode takes one more.

| # | Check | Expected |
|---|---|---|
| 1 | `SET` and `NOP`, 2 + 2 | 4 |
| 2 | `LDX #`, `SET` and `ADC #`, 2 + 2 + 2 + 3 | 9 |
| 3 | `LDX #`, `SET` and `ORA` with an absolute address, 2 + 2 + 5 + 3 | 12 |
| 4 | `SED`, `ADC #` and `CLD`, 2 + 2 + 1 + 2 | 7 |
| 5 | `SED`, `SBC` with an absolute address and `CLD`, 2 + 5 + 1 + 2 | 10 |

**15 – BLOCK CYCLES**: 17 cycles, and 6 for each byte.

| # | Check | Expected |
|---|---|---|
| 1 | `TII` of 1 byte | 23 |
| 2–6 | `TII`, `TDD`, `TIN`, `TIA` and `TAI` of 32 bytes | 209 each |

**16 – VIDEO CYCLES**: each access to `$0000–$07FF` takes one cycle more. The other chips do not have it.

| # | Check | Expected |
|---|---|---|
| 1 | `LDA` of the VDC status | 6 |
| 2–3 | `STA` and `LDA` of `$0406`, in the VCE | 6 each |
| 4–5 | `ST0`, `ST1` | 5 each |
| 6 | `INC $0406`: a read and a write | 9 |
| 7 | `TST` of the VDC status | 9 |
| 8–11 | `LDA` of the sound generator, the timer, the port and `$1403` | 5 each |

**17 – VIDEO BLOCKS**: the same in the block transfers.

| # | Check | Expected |
|---|---|---|
| 1 | 32 bytes from the RAM to the VCE | 241 |
| 2 | 1 byte from the VCE to the RAM | 24 |
| 3 | 32 bytes from the RAM to a register of the VDC | 241 |
| 4 | 32 bytes from the VCE to the VCE: two more for each byte | 273 |

**18 – SPEED CHANGE**: the last cycle of `CSL` and `CSH` has the new speed already.

| # | Check | Expected |
|---|---|---|
| 1 | `CSL`, `CSH`: (2 + 4) + (8 + 1) | 15 |
| 2 | `CSL`, `CSL`, `CSH` | 27 |
| 3 | Four `NOP` between them | 47 |
| 4 | `LDA` of the RAM between them | 35 |
| 5 | `LDA` of the VDC status between them: 6 slow cycles | 39 |
| 6 | `TII` of 8 bytes between them | 275 |

**19 – READ CYCLE**: the first check locates the timer request. The 32 reads of `$1403` end in cycles 999 through 1030 after starting the timer. The request first appears in cycle 1027 or 1028, depending on the power-on. Check 1 reports the count even if it is 0 or 32. Checks 2–10 use that reference to locate the read within each instruction, including any setup cycles. In these checks NONE means the sweep missed the transition.

| # | Check | Expected |
|---|---|---|
| 1 | Number of reference reads before the request | 28–29 |
| 2 | `NOP` and `LDA`, 2 + 5 | 7 |
| 3–4 | `LDX`, and `BIT` with 2 cycles before | 5, 7 |
| 5 | `LDA` with an absolute address and X, 2 + 5 | 7 |
| 6 | `LDA [zp]` | 7 |
| 7–8 | `LDA [zp],Y` and `LDA [zp,X]`, 2 + 7 | 9 each |
| 9 | `TST` reads in its cycle 7, and not in the last one | 7 |
| 10 | `AND` after `SET` reads in its cycle 5. The three extra cycles come later | 9 |

**20 – WRITE CYCLE**: the cycle of the write relative to `STZ $1403`, which writes in cycle 5. NONE means the sweep missed the acknowledgment boundary.

| # | Check | Expected |
|---|---|---|
| 1 | `STA` with an absolute address | 5 |
| 2 | `STA` with an absolute address and X, 2 + 5 | 7 |
| 3 | `STA [zp]` | 7 |
| 4–5 | `INC` and `TSB` with an absolute address | 7 each |
| 6 | `TII`, the first byte | 17 |
| 7 | `TIN`, the second byte | 23 |

**21 – BLOCK READS**: a block transfer spends 14 cycles before it reads its first byte in cycle 15, and each byte takes 6 cycles. Look at [block transfers](../docs/README.md#75-block-transfers). The source is `$1403`. A block transfer copies `$00` from there, but the real byte stays in the [I/O buffer](../docs/README.md#10-the-rest-of-the-hardware-page), and the test reads it in `$1400`. The result depends on the [position of the timer](../docs/README.md#92-the-first-period) at power-on, so both values are correct, but all the checks have the same difference in one power-on. If all the checks give NONE, look at the I/O buffer first, with [bus](../bus).

| # | Check | Expected |
|---|---|---|
| 1–5 | `TII`, `TDD`, `TIN`, `TIA` and `TAI`, the first byte | 15–16 each |
| 6 | `TII`, the second byte | 21–22 |

**22 – LENGTH 0**: a block transfer with a length of 0 copies 65536 bytes. The source goes through the complete memory and wraps around, so the last byte copied is the one before the first. `TIN` leaves it in its fixed target.

| # | Check | Expected |
|---|---|---|
| 1 | `TIN` of 1 byte, the byte in the target | `$A7` |
| 2 | `TIN` with length 0, the byte in the target. `$A7` means that the length was taken as 0 or 1 | `$3C` |
| 3 | The counter of the timer, with reload 99. The copy takes 384 units of 1024 cycles and 17 cycles more | `$0F` |
