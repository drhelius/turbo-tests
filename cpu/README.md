# cpu

The cartridge runs all 22 tests in order. Resolve failures in 1–8 first. Tests 9–22 depend on the [timer](../timer). If instruction results pass but several lengths miss by the same amount, check that reference before changing the CPU timings.

Lengths use fast CPU cycles. A slow cycle counts as four. Sums give cycles in execution order, including any setup instructions. The timer-based [length routines](../shared/length.asm) measure elapsed time. Tests 19–21 instead move an access across a request boundary.

## 1. SWAP AND CLEAR

`SAX`, `SAY` and `SXY` exchange two registers without using memory. A, X and Y start with three different values, so a copy instead of an exchange leaves one of the two results wrong.

`CLA`, `CLX` and `CLY` then clear all three registers. The last check runs `CLA` after `LDA #$FF` and reads the status. N must stay set and Z clear, so `$02` means that `CLA` updates the flags as `LDA #0` does.

| # | Check | Expected |
|---|---|---|
| 1–2 | `SAX`: A and X | `$34`, `$12` |
| 3–4 | `SAY`: A and Y | `$56`, `$12` |
| 5–6 | `SXY`: X and Y | `$56`, `$34` |
| 7 | `CLA`, `CLX` and `CLY`: A, X and Y joined with OR | `$00` |
| 8 | `LDA #$FF` and `CLA`: flags N and Z. `CLA` does not change them | `$80` |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_swap`](cpu.asm#L46)

## 2. T FLAG

After `SET`, an immediately following `ORA`, `AND`, `EOR` or `ADC` uses the zero-page byte selected by X in place of A. Each case checks that the result goes to memory and that A keeps `$80`.

The last checks run a second `ORA`, or a `NOP` before the `ORA`, and both must work on A again. A wrong value only there means that T lasts longer than one instruction.

| # | Check | Expected |
|---|---|---|
| 1–2 | `ORA #$06` with `$41` in memory and A = `$80`: memory and A | `$47`, `$80` |
| 3–4 | `AND #$3C` with `$F3` | `$30`, `$80` |
| 5–6 | `EOR #$FF` with `$F0` | `$0F`, `$80` |
| 7–8 | `ADC #$13` with `$21` | `$34`, `$80` |
| 9–10 | Two `ORA` after one `SET`: the first one changes the memory and the second one A | `$47`, `$81` |
| 11 | `SET`, `NOP`, `ORA #$01`: the `NOP` clears the flag, so A changes | `$81` |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_t`](cpu.asm#L107)

## 3. DECIMAL

With D set, `ADC` and `SBC` work on packed BCD digits. The cases cover a carry between digits, a carry out of 99, a carry in and a borrow, and each one checks the result and C.

`$3C` in check 1 is the plain binary sum. A correct digit result with a wrong carry breaks numbers longer than two digits, such as scores.

| # | Check | Expected |
|---|---|---|
| 1–2 | 15 + 27 | `$42`, `$00` |
| 3–4 | 99 + 01 | `$00`, `$01` |
| 5–6 | 58 + 46 + 1 | `$05`, `$01` |
| 7–8 | 42 − 15 | `$27`, `$01` |
| 9–10 | 10 − 20 | `$90`, `$00` |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_decimal`](cpu.asm#L146)

## 4. BITS

These checks cover instructions that change or test single bits in memory. `TSB` and `TRB` set or clear the bits selected by A, and `SMB3` and `RMB7` change one bit each.

The branch check returns 3 if `BBS3` fails to jump and 0 if `BBR3` jumps by mistake. `TST` and `BIT` take N and V from bits 7 and 6 of memory and Z from the AND, so flags taken from the AND result give a wrong status in check 5.

| # | Check | Expected |
|---|---|---|
| 1 | `TSB` with A = `$33` and `$F0` in memory | `$F3` |
| 2 | `TRB` with A = `$33` | `$C0` |
| 3 | `SMB3` and `RMB7` | `$48` |
| 4 | `BBS3` jumps and `BBR3` does not | `$02` |
| 5 | `TST #$3F` with `$C0` in memory: N, V and Z | `$C2` |
| 6 | `BIT` with A = `$41` and `$40` in memory: N, V and Z. V comes from the memory, and Z from the AND | `$40` |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_bits`](cpu.asm#L154)

## 5. ZERO PAGE WRAP

Zero-page pointers and indexed addresses wrap inside `$2000–$20FF`. The test puts the low byte of a pointer at `$20FF` and its high byte at `$2000`, then reads `$77` through three indirect modes.

The last check reads `<$FF,X` with X = 1 and must get the byte at `$2000`. If the high byte of the pointer comes from `$2100`, the first three reads go to another address.

| # | Check | Expected |
|---|---|---|
| 1 | `LDA [$20FF]` | `$77` |
| 2 | `LDA [$20FF],Y` with Y = 0 | `$77` |
| 3 | `LDA [$2000,X]` with X = 255 | `$77` |
| 4 | `LDA <$FF,X` of the zero page with X = 1 reads `$2000` | `$30` |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_wrap`](cpu.asm#L198)

## 6. MAPPING

The program uses `TAM` to load the mapping registers and `TMA` to read them back. It maps ROM bank 1 at MPR3, reads through that window and emits `$53 $18` to write MPR3 and MPR4 together.

The last check writes RAM through `$3020` and reads the same byte through `$7020`. If checks 3 and 4 differ, `TAM` updates only one of the selected registers.

| # | Check | Expected |
|---|---|---|
| 1 | `TMA` after `TAM` | `$07` |
| 2 | A byte of the bank 1 of the ROM through MPR3 | `$EA` |
| 3–4 | `TAM` with two bits set writes MPR3 and MPR4 | `$02` each |
| 5 | The RAM through two registers at the same time | `$5C` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_mapping`](cpu.asm#L235)

## 7. BRK AND STACK

`BRK` pushes the address two bytes after its opcode and the status with B set, then sets I and clears D. The test runs it with D and C set and I clear.

The handler saves the stacked bytes and its own status, and `RTI` restores the original flags. An address one too low makes `RTI` return to the padding byte. A `$0D` in check 5 means that `BRK` left D set.

| # | Check | Expected |
|---|---|---|
| 1 | Number of times that the handler runs | `$01` |
| 2–3 | Return address after the padding byte, low then high | `LOW(.after + 1)`, `HIGH(.after + 1)` in `test_brk` |
| 4 | Status in the stack: B, D, I and C | `$19` |
| 5 | Status in the handler: D, I and C. I is set and D is clear | `$05` |
| 6 | Status after `RTI`: D, I and C | `$09` |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_brk`](cpu.asm#L265)

## 8. BLOCK TRANSFER

Each block transfer moves its source and destination in a different way. `TII` goes up and `TDD` goes down on both sides, `TIN` keeps the destination fixed, and `TIA` and `TAI` alternate one side between two addresses.

The source is `$11 $22 $33 $44`, so each byte shows which address was used. The last checks run another `TII` and verify that A, X and Y survive. An emulator that uses them as counters must restore them.

| # | Check | Expected |
|---|---|---|
| 1–4 | `TII` of 4 bytes: the byte before, the first one, the last one and the byte after | `$00`, `$11`, `$44`, `$00` |
| 5–6 | `TDD` of 4 bytes, lowest and highest destination addresses | `$11`, `$44` |
| 7–8 | `TIN` of 3 bytes: the destination and the next address | `$33`, `$00` |
| 9–10 | `TIA` of 4 bytes: the two addresses of the destination | `$33`, `$44` |
| 11–12 | `TAI` of 4 bytes: the third and fourth bytes of the destination | `$11`, `$22` |
| 13–15 | A, X and Y after the final `TII` | `$12`, `$34`, `$56` |
| 16 | Last byte copied by that same `TII` | `$44` |

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_block`](cpu.asm#L317)

## 9. BASIC CYCLES

These are the base lengths that the later timing tests build on. The timer measures each instruction against an empty reference, and two runs one cycle apart resolve odd lengths.

`TAM` is measured with the instructions that save and restore A, so check 10 is a sum. `CSH` runs with the CPU already at high speed and must take 3 cycles. If every check has the same error, look at the timer or the interrupt before the instructions.

| # | Check | Expected |
|---|---|---|
| 1–5 | `NOP`, `LDA #`, `INX`, `ASL A`, `CLA` | 2 each |
| 6 | `SAX` | 3 |
| 7–8 | `PHA`, `PLA` | 3, 4 |
| 9 | `TMA` | 4 |
| 10 | `PHA`, `LDA #`, `TAM` and `PLA`: 3 + 2 + 5 + 4 | 14 |
| 11 | `CSH` at high speed | 3 |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_basic`](cpu.asm#L369)

## 10. BRANCH CYCLES

A taken branch costs 2 cycles more than one not taken, also with `BBR` and `BBS`. The test also measures jumps, calls with their `RTS`, and `RTI` with the pushes that prepare it.

The last check jumps to a `BRA` whose target is in another page, and the total must stay at 8 cycles. A 9 there suggests a page-crossing penalty that this CPU does not have.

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

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_branch`](cpu.asm#L408)

## 11. MEMORY CYCLES

Loads and stores have a fixed length for each addressing mode, and an index that crosses a page adds nothing. `LDA` and `STA` with X, and `LDA [zp],Y`, use an index of 255 to go from `$3001` to `$3100`.

All the accesses go to RAM, so no video cycle is added. A result one cycle too long only in checks 7, 8 or 10 suggests a page-crossing penalty.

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

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_memory`](cpu.asm#L470)

## 12. MODIFY CYCLES

`INC`, `ASL` and `LSR` take 6 cycles in the zero page and 7 with an absolute address. The test uses `INC`, `ASL` and `LSR` on RAM, and one `INC` with X.

The index adds no cycle, so check 3 is 7 cycles plus the 2 of `CLX`. If only that check is one too long, the indexed form has an extra cycle.

| # | Check | Expected |
|---|---|---|
| 1–2 | `INC` of the zero page, and with an absolute address | 6, 7 |
| 3 | `INC` with an absolute address and X, 2 + 7 | 9 |
| 4–5 | `ASL` of the zero page, `LSR` with an absolute address | 6, 7 |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_modify`](cpu.asm#L522)

## 13. BIT CYCLES

`SMB` takes 7 cycles in the zero page, one more than `TSB`. `TST` carries an immediate mask, so it takes 7 cycles in the zero page and 8 with an absolute address, against 5 for `BIT`.

The operands are in RAM, which adds no video cycles. An error in the polling loops of a game can come from here, because many of them wait on a flag with `TST` or `BIT`.

| # | Check | Expected |
|---|---|---|
| 1 | `SMB0` | 7 |
| 2–3 | `TSB` of the zero page, and with an absolute address | 6, 7 |
| 4 | `TRB` with an absolute address | 7 |
| 5–6 | `TST` of the zero page, and with an absolute address | 7, 8 |
| 7 | `TST` with an absolute address and X, 2 + 8 | 10 |
| 8 | `BIT` with an absolute address | 5 |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_bit_cycles`](cpu.asm#L541)

## 14. T AND D CYCLES

`SET` takes 2 cycles, and an `ORA`, `AND`, `EOR` or `ADC` that uses T takes 3 more. In check 1, `NOP` consumes T in its usual two cycles without the three-cycle surcharge. `ADC` and `SBC` take one more cycle in decimal mode.

If check 1 passes and checks 2 and 3 are 3 cycles short, the T operation is missing its three extra cycles. If checks 4 and 5 are one short, the decimal cycle is missing.

| # | Check | Expected |
|---|---|---|
| 1 | `SET` and `NOP`, 2 + 2 | 4 |
| 2 | `LDX #`, `SET` and `ADC #`, 2 + 2 + 2 + 3 | 9 |
| 3 | `LDX #`, `SET` and `ORA` with an absolute address, 2 + 2 + 5 + 3 | 12 |
| 4 | `SED`, `ADC #` and `CLD`, 2 + 2 + 1 + 2 | 7 |
| 5 | `SED`, `SBC` with an absolute address and `CLD`, 2 + 5 + 1 + 2 | 10 |

[HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [`test_prefix`](cpu.asm#L569)

## 15. BLOCK CYCLES

A block transfer takes 17 cycles plus 6 for each byte when both sides are in RAM. The test measures `TII` with 1 byte, then all five instructions with 32 bytes.

Checks 1 and 2 separate the two costs. If both are wrong by the same amount, the fixed part is wrong. If the error grows with the length, look at the cost of each byte.

| # | Check | Expected |
|---|---|---|
| 1 | `TII` of 1 byte | 23 |
| 2–6 | `TII`, `TDD`, `TIN`, `TIA` and `TAI` of 32 bytes | 209 each |

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_block_cycles`](cpu.asm#L596)

## 16. VIDEO CYCLES

Each access to `$0000–$07FF`, the VDC and the VCE, takes one extra cycle. `INC $0406` reads and writes, so it takes two more, while `TST` reads once and takes one more. `ST0` and `ST1` take 5 cycles in total.

The last checks read the sound generator, the timer, the port and `$1403`, which add nothing. If those four take 6 cycles, the extra cycle is applied to the whole hardware page.

| # | Check | Expected |
|---|---|---|
| 1 | `LDA` of the VDC status | 6 |
| 2–3 | `STA` and `LDA` of `$0406`, in the VCE | 6 each |
| 4–5 | `ST0`, `ST1` | 5 each |
| 6 | `INC $0406`: a read and a write | 9 |
| 7 | `TST` of the VDC status | 9 |
| 8–11 | `LDA` of the sound generator, the timer, the port and `$1403` | 5 each |

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_video`](cpu.asm#L618)

## 17. VIDEO BLOCKS

Block transfers pay the same extra cycle for each video access. With the VDC or the VCE on one side, each byte takes 7 cycles, and with the VCE on both sides it takes 8.

The transfers go to an unused VCE address or to a VDC scroll register, so no VRAM wait is involved. A 241 in check 4 means that the extra cycle was counted once per byte and not once per access.

| # | Check | Expected |
|---|---|---|
| 1 | 32 bytes from the RAM to the VCE | 241 |
| 2 | 1 byte from the VCE to the RAM | 24 |
| 3 | 32 bytes from the RAM to a register of the VDC | 241 |
| 4 | 32 bytes from the VCE to the VCE, two more for each byte | 273 |

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_video_blocks`](cpu.asm#L655)

## 18. SPEED CHANGE

Time a high-to-low-to-high speed change, then insert instructions between the two changes. In fast-cycle units the model gives `CSL` a cost of 2 + 4 and `CSH` a cost of 8 + 1. Each final cycle runs at the new speed.

If every case has the same offset, check the 15-cycle baseline. If only the longer sequences drift, check the factor of four between speeds.

| # | Check | Expected |
|---|---|---|
| 1 | `CSL`, `CSH`: (2 + 4) + (8 + 1) | 15 |
| 2 | `CSL`, `CSL`, `CSH` | 27 |
| 3 | Four `NOP` between them | 47 |
| 4 | `LDA` of the RAM between them | 35 |
| 5 | `LDA` of the VDC status between them: 6 slow cycles | 39 |
| 6 | `TII` of 8 bytes between them | 275 |

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_speed`](cpu.asm#L673)

## 19. READ CYCLE

The timer request marks one exact cycle, and 32 starts move each instruction across it one cycle at a time. The reference `LDA $1403` ends in cycles 999 through 1030, and the request first appears in cycle 1027 or 1028, depending on the power-on.

Check 1 reports how many of those reads came before it, even if the count is 0 or 32. Checks 2 to 10 use that count to locate the read in each instruction, including setup cycles. NONE means that the sweep missed the transition.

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

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_read`](cpu.asm#L799)

## 20. WRITE CYCLE

The test moves a write to `$1403` across the timer request, one cycle per start. A write that comes too early leaves the request pending, and a later one clears it. The result is relative to `STZ $1403`, which writes in cycle 5.

`INC` and `TSB` write in their last cycle, two after an absolute store. A 5 in checks 4 or 5 means that the write happens in the cycle of the read. NONE means that the sweep missed the acknowledge boundary.

| # | Check | Expected |
|---|---|---|
| 1 | `STA` with an absolute address | 5 |
| 2 | `STA` with an absolute address and X, 2 + 5 | 7 |
| 3 | `STA [zp]` | 7 |
| 4–5 | `INC` and `TSB` with an absolute address | 7 each |
| 6 | `TII`, the first byte | 17 |
| 7 | `TIN`, the second byte | 23 |

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_write`](cpu.asm#L866)

## 21. BLOCK READS

A block transfer spends 14 cycles before it reads its first byte in cycle 15, and each byte takes 6. Checks 1–5 read `$1403`. Check 6 reads `$1402` and then `$1403`. The copy gets `$00`, so the test finds the real byte in the I/O buffer at `$1400`.

A single alignment should shift all six results together. The ROM checks each range independently, so it also accepts mixed offsets. If every result is NONE, verify the [I/O buffer](../bus/README.md#7-block-read-io) first.

| # | Check | Expected |
|---|---|---|
| 1–5 | `TII`, `TDD`, `TIN`, `TIA` and `TAI`, the first byte | 15–16 each |
| 6 | `TII`, the second byte | 21–22 |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_block_reads`](cpu.asm#L918)

## 22. LENGTH 0

A length of 0 copies 65536 bytes. The source goes through the whole address space and wraps, so the last byte copied is the one before the first, and `TIN` leaves it in its fixed target.

RAM replaces the hardware page during the copy, so the reads do not touch any register. The timer runs with reload 99 and checks the elapsed time in whole units.

The expected duration is 384 units of 1024 cycles plus 17 cycles. With a modulus of 100 units the counter misses errors of 100 units and can miss smaller cycle errors. `$A7` in check 2 means that the length was taken as 0 or 1.

| # | Check | Expected |
|---|---|---|
| 1 | `TIN` of 1 byte, the byte in the target | `$A7` |
| 2 | `TIN` with length 0, the byte in the target. `$A7` means that the length was taken as 0 or 1 | `$3C` |
| 3 | The counter of the timer, with reload 99. The copy takes 384 units of 1024 cycles and 17 cycles more | `$0F` |

[CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) · [`test_length_zero`](cpu.asm#L943)
