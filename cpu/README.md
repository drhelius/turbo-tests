# cpu.pce — HuC6280 instruction results, lengths and bus timing

An instruction can produce the right result and still read a device too late. For example, an eight-cycle `TST` [reads its operand in cycle 7](https://github.com/drhelius/turbo-tests/wiki/Access#where-instructions-read-and-write). A program polling a timer can see a different answer if the emulator waits until the instruction ends to fetch that byte.

Start with the instruction result, then check its duration and the timing of each access. Tests 1–8 inspect registers, flags and memory. Tests 9–18 measure how long code takes. Tests 19–21 locate individual reads and writes inside that time. The final test combines a memory check and a timer reading for the longest possible copy.

Find the first failed comparison by matching the on-screen `#` to the table for that test. `GOT` is the observed value and `EXP` is the target. Hexadecimal bytes begin with `$`. Times use decimal fast CPU cycles. One fast cycle lasts three master clocks and one slow cycle lasts twelve. Resolve wrong instruction results first. Tests 1–8 do not need precise timing. Run `timer.pce` before investigating timing failures in tests 9–22.

## Register and flag changes

A is the accumulator and X and Y are index registers. The code gives them different starting values or saves the status immediately after an operation so a later comparison cannot hide what changed.

### 1. SWAP AND CLEAR

**Do exchanges preserve both values, and does clearing A preserve the flags?**

The ROM starts A, X and Y at `$12`, `$34` and `$56` respectively. After each exchange it checks both participants. Copying one register over the other would leave two identical bytes.

It then clears all three registers and combines them with OR. Any surviving bit makes the result nonzero. Finally `LDA #$FF` sets the negative flag (N) and clears the zero flag (Z). `CLA` must leave them that way. The ROM keeps only N (bit 7) and Z (bit 1) from the saved status. A result of `$02` would match loading zero with `LDA`.

| # | Operation and observation | Expected byte |
|---|---|---|
| 1–2 | `SAX`, A and X | `$34`, `$12` |
| 3–4 | `SAY`, A and Y | `$56`, `$12` |
| 5–6 | `SXY`, X and Y | `$56`, `$34` |
| 7 | A OR X OR Y after `CLA`, `CLX` and `CLY` | `$00` |
| 8 | N and Z after `LDA #$FF` and `CLA` | `$80` |

### 2. T FLAG

**Which instruction gets to use the transfer flag?**

`SET` raises the [transfer flag](https://github.com/drhelius/turbo-tests/wiki/Instructions#memory-operations-with-the-t-flag) (T). For the next logical operation or addition in these examples, the byte at `$2000 + X` takes the place of A. Each trial starts with A at `$80`. The `ADC` trial clears carry so the only inputs to the sum are the two bytes shown. The ROM checks the memory result first and A second. For example, OR combines `$41` with `$06` in memory while A remains `$80`.

One more `ORA` should update A. Even a `NOP` between `SET` and `ORA` uses up the opportunity. An unchanged A in the last checks suggests T persisted too long. The ROM infers where T acted from A and memory. It does not compare the flags after these operations.

| # | Operation and starting byte | Memory, then A unless noted |
|---|---|---|
| 1–2 | `ORA #$06` with `$41` | `$47`, `$80` |
| 3–4 | `AND #$3C` with `$F3` | `$30`, `$80` |
| 5–6 | `EOR #$FF` with `$F0` | `$0F`, `$80` |
| 7–8 | `ADC #$13` with `$21` | `$34`, `$80` |
| 9–10 | `SET`, `ORA #$06`, `ORA #$01` with `$41` in memory | `$47`, `$81` |
| 11 | A alone after `SET`, `NOP`, `ORA #$01` | `$81` |

### 3. DECIMAL

**Do decimal operations carry and borrow between digits?**

With decimal mode (D) set, each half of a byte holds a decimal digit. The ROM captures the result of `ADC` or `SBC` and the carry flag (C). These checks leave N, the overflow flag (V) and Z untested. A binary addition in the first case would produce `$3C`.

The third addition starts with carry set. Both subtractions start with carry set to request no incoming borrow. A wrong carry can spoil the next pair of digits in a score even if the current pair is correct. On subtraction a clear carry **afterward** reports a borrow, so 10 minus 20 wraps to 90 with C clear.

| # | Decimal arithmetic | A, then carry bit |
|---|---|---|
| 1–2 | 15 + 27 | `$42`, `$00` |
| 3–4 | 99 + 01 | `$00`, `$01` |
| 5–6 | 58 + 46 + 1 | `$05`, `$01` |
| 7–8 | 42 − 15 | `$27`, `$01` |
| 9–10 | 10 − 20 | `$90`, `$00` |

### 4. BITS

**Do bit operations change the intended bits and test the right value?**

Starting with `$F0`, `TSB` sets the bits selected by A and `TRB` clears them. The ROM then sets bit 3 and clears bit 7, leaving `$48`. It clears X before the branches. `BBS3` should skip one increment and `BBR3` should allow the next two.

X therefore ends at 2. A result of 3 means the first branch fell through. A result of 0 means the second branch jumped after the first one did.

`TST` and `BIT` take N and overflow (V) from bits 7 and 6 of memory. Z reports whether the masked result is zero. In check 5 the mask removes both high bits, yet N and V must remain set.

| # | Operation | Memory, X or masked status |
|---|---|---|
| 1 | `TSB` with A = `$33` and `$F0` in memory | `$F3` |
| 2 | `TRB` with A = `$33` | `$C0` |
| 3 | `SMB3` and `RMB7` | `$48` |
| 4 | `BBS3` jumps and `BBR3` does not | `$02` |
| 5 | `TST #$3F` with `$C0` in memory, N, V and Z | `$C2` |
| 6 | N, V and Z from `BIT` with A = `$41` and `$40` in memory | `$40` |

## Addresses, stack frames and copies

The next tests follow bytes across boundaries where the CPU must choose which address to use, which bank to select or which state to save.

### 5. ZERO PAGE WRAP

**Does a zero-page address wrap inside its own 256 bytes?**

On this machine the [zero page](https://github.com/drhelius/turbo-tests/wiki/Instructions#zero-page-addressing) occupies `$2000–$20FF`. The ROM puts the low byte of a pointer at `$20FF` and its high byte at `$2000`. Together they point at `$3012`, where it stores `$77`. Brackets in the table mark an indirect load through this pointer. All three should agree.

The last load adds 1 to offset `$FF` and reads the wrapped byte itself. Getting `$30` there but missing the earlier checks suggests the pointer fetch crossed into `$2100`.

| # | Load | Byte in A |
|---|---|---|
| 1 | `LDA [$20FF]` | `$77` |
| 2 | `LDA [$20FF],Y` with Y = 0 | `$77` |
| 3 | `LDA [$2000,X]` with X = 255 | `$77` |
| 4 | `LDA <$FF,X` with X = 1 | `$30` |

### 6. MAPPING

**Do bank changes affect every selected memory window?**

Eight memory page registers (MPRs) each choose an 8 KB bank for one [CPU address window](https://github.com/drhelius/turbo-tests/wiki/Memory#eight-windows). `TAM` writes selected registers from A and `TMA` reads a mapping back. The ROM changes MPR3, then maps cartridge bank 1 there and looks for the `NOP` opcode at `$6000`.

The ROM emits `$53 $18` for `TAM` with a mask that selects both MPR3 and MPR4. A mismatch in just one register suggests the write reached only the other. Finally the ROM maps RAM bank `$F8` into two windows, writes `$5C` at `$3020` and looks for it at `$7020`. Both have offset `$1020` in their windows.

| # | Mapping observation | Expected byte |
|---|---|---|
| 1 | Read MPR3 after mapping bank 7 | `$07` |
| 2 | Read `$6000` with bank 1 selected | `$EA` |
| 3–4 | Read MPR3 and MPR4 after writing bank 2 to both | `$02` each |
| 5 | Read the shared RAM byte through the second window | `$5C` |

### 7. BRK AND STACK

**Which return address and flags does a software break save?**

The ROM enters `BRK` with decimal mode and carry set and the interrupt disable flag (I) clear. The handler copies the stacked return address and status before returning with `RTI`. The address should skip the padding byte following the opcode, and the stacked status should include the break bit (B).

The exact return address depends on the build. `EXP` gives the corresponding byte of the address in this ROM. The handler itself should run with I set and D clear. A masked value of `$0D` in check 5 would leave decimal mode active. After return, D and C should be back and I clear.

| # | Observation | Expected value |
|---|---|---|
| 1 | Handler entries | `$01` |
| 2–3 | Return address after the padding byte, low then high | `LOW(.after + 1)`, `HIGH(.after + 1)` in `test_brk` |
| 4 | Stacked status masked to B, D, I and C | `$19` |
| 5 | Status in the handler, D, I and C. I is set and D is clear | `$05` |
| 6 | Status after `RTI`, D, I and C | `$09` |

### 8. BLOCK TRANSFER

**Which end of a block transfer moves after each byte?**

The ROM clears a RAM area and tries five [address patterns](https://github.com/drhelius/turbo-tests/wiki/Access#address-patterns) on the bytes `$11 $22 $33 $44`. `TII` advances both addresses and `TDD` moves both backward from their high ends. `TIN` holds the destination fixed, so the third write replaces the first two.

`TIA` alternates between two destinations, leaving the last pair there. `TAI` alternates between two sources, repeating the first pair. A final `TII` checks that the copy completed while preserving A, X and Y. An emulator that uses these registers as counters must restore them before the next instruction.

| # | Bytes inspected in order | Expected bytes |
|---|---|---|
| 1–4 | `TII` of 4 bytes, from the preceding guard byte through the first, last and following bytes | `$00`, `$11`, `$44`, `$00` |
| 5–6 | `TDD` of 4 bytes, lowest and highest destination addresses | `$11`, `$44` |
| 7–8 | `TIN` of 3 bytes, the destination and the next address | `$33`, `$00` |
| 9–10 | `TIA` of 4 bytes, both destination bytes | `$33`, `$44` |
| 11–12 | `TAI` of 4 bytes, third and fourth destination bytes | `$11`, `$22` |
| 13–15 | A, X and Y after the final `TII` | `$12`, `$34`, `$56` |
| 16 | Last byte copied by that same `TII` | `$44` |

## Measuring elapsed time

The timer counts down one step every 1024 fast cycles. The period is `(reload + 1) × 1024` fast cycles. Reload 1 gives a period of two steps, one at 1 and one at 0. The ROM starts the timer with this nominal period of 2048 fast cycles and runs the timed code with interrupts disabled.

It then enables interrupts and executes a stream of two-cycle `NOP` instructions until the timer interrupts it. The saved return address reveals how far the CPU got. A longer sequence leaves room for fewer `NOP` instructions.

The ROM measures an empty sequence twice and the test sequence twice. In each pair it shifts entry into the stream by one cycle. This lets one run resolve the boundary that falls between two `NOP` instructions in the other run.

For each starting position, subtract the timed run’s `NOP` count from the empty run’s count. Add the differences, then subtract nine cycles spent reaching the code. The branch into that path costs two extra cycles and the indirect jump costs seven.

For example, a five-cycle instruction costs 14 cycles including the overhead. Each run loses seven `NOP` instructions, so the ROM reports `7 + 7 − 9 = 5`. A four-cycle instruction costs 13 cycles and loses six in one run and seven in the other, giving `6 + 7 − 9 = 4`. `NONE` means the timer never interrupted at a usable position in the stream.

The tables include every instruction in the timed sequence. A common error across many cases warrants checking the timer, interrupt entry into the stream and basic instruction lengths before adjusting individual opcodes.

### 9. BASIC CYCLES

**What are the base costs of simple instructions?**

The ROM times individual register, stack and mapping operations. Comparing a push with a pull reveals their different costs even though each moves one byte.

For `TAM` the measurement includes saving A, loading the test bank number and restoring A. Subtracting those nine cycles from 14 leaves five for the mapping write. The final `CSH` selects high speed while already running fast.

| # | Timed instructions | Fast cycles |
|---|---|---|
| 1–5 | `NOP`, `LDA #`, `INX`, `ASL A`, `CLA` | 2 each |
| 6 | `SAX` | 3 |
| 7–8 | `PHA`, `PLA` | 3, 4 |
| 9 | `TMA` | 4 |
| 10 | `PHA`, `LDA #`, `TAM` and `PLA`, 3 + 2 + 5 + 4 | 14 |
| 11 | `CSH` at high speed | 3 |

### 10. BRANCH CYCLES

**How much time does a taken branch add?**

The ROM clears carry with `CLC` before testing `BCS` (branch if set) and `BCC` (branch if clear) in separate runs, then times jumps, calls and returns. A taken branch adds two cycles. The bit branches show the same difference with a zero byte in memory.

The `RTI` case includes building the return frame. The final jump leads to a backward branch across a 256-byte page boundary. Nine cycles there would suggest a page-crossing penalty.

| # | Timed path | Fast cycles |
|---|---|---|
| 1 | `CLC`, `BCS` not taken, 2 + 2 | 4 |
| 2 | `CLC`, `BCC` taken, 2 + 4 | 6 |
| 3–4 | `BRA`, `JMP` | 4 each |
| 5 | `JSR` and `RTS`, 7 + 7 | 14 |
| 6 | `BSR` and `RTS`, 8 + 7 | 15 |
| 7 | `JMP [address]` | 7 |
| 8–9 | `BBS` not taken, `BBR` taken | 6, 8 |
| 10 | `RTI` of 7 cycles, with 13 cycles to prepare it | 20 |
| 11 | `JMP` and a `BRA` to another page, 4 + 4. There is no extra cycle | 8 |

### 11. MEMORY CYCLES

**Does carrying an index into the next page cost time?**

All operands are in RAM. The ROM compares zero-page, absolute and indirect addressing. In the table `zp` denotes a zero-page operand and brackets mean the CPU fetches a pointer there.

Adding 255 to `$3001` reaches `$3100`. Checks 7, 8 and 10 include two cycles to set the index. A further cycle confined to those cases suggests a page-crossing penalty.

| # | Memory operation including index setup | Fast cycles |
|---|---|---|
| 1–2 | `LDA` and `STA` of the zero page | 4 each |
| 3 | `LDA` of the zero page with X, 2 + 4 | 6 |
| 4–6 | `LDA`, `STA` and `STZ` with an absolute address | 5 each |
| 7–8 | `LDX #$FF` followed by an absolute indexed `LDA` or `STA` crossing a page, 2 + 5 | 7 each |
| 9 | `LDA [zp]` | 7 |
| 10 | `LDA [zp],Y` with a page crossed, 2 + 7 | 9 |
| 11 | `LDA [zp,X]`, 2 + 7 | 9 |
| 12 | `STA [zp]` | 7 |

### 12. MODIFY CYCLES

**What does reading, changing and writing back a byte cost?**

The ROM times increments and shifts on RAM. Relative to the four-cycle zero-page and five-cycle absolute loads, these operations take two more cycles to update the value in memory.

For the indexed increment, `CLX` contributes two cycles and the increment itself should still take seven. An isolated error there points to the indexed form.

| # | Timed operation | Fast cycles |
|---|---|---|
| 1–2 | `INC` of the zero page, and with an absolute address | 6, 7 |
| 3 | `INC` with an absolute address and X, 2 + 7 | 9 |
| 4–5 | `ASL` of the zero page, `LSR` with an absolute address | 6, 7 |

### 13. BIT CYCLES

**Do bit tests and bit changes have distinct costs?**

The ROM times operations on RAM to avoid delays from peripheral registers. Setting one specific bit with `SMB0` takes a cycle longer than setting a mask of bits with zero-page `TSB`.

`TST` supplies its own immediate mask. Its absolute form takes eight cycles while `BIT` uses A and takes five. The indexed `TST` includes two cycles for clearing X. A timing error here accumulates on every trip through a loop that polls a flag.

| # | Bit operation | Fast cycles |
|---|---|---|
| 1 | `SMB0` | 7 |
| 2–3 | `TSB` of the zero page, and with an absolute address | 6, 7 |
| 4 | `TRB` with an absolute address | 7 |
| 5–6 | `TST` of the zero page, and with an absolute address | 7, 8 |
| 7 | `TST` with an absolute address and X, 2 + 8 | 10 |
| 8 | `BIT` with an absolute address | 5 |

### 14. T AND D CYCLES

**When do transfer and decimal mode add cycles?**

`SET` costs two cycles. Pairing it with `NOP` establishes that an instruction which simply consumes T keeps its normal cost. Redirecting `ADC` or `ORA` to zero-page memory adds three more cycles to that operation. The same rule applies to `AND` and `EOR`. If check 1 passes and checks 2 and 3 are three cycles short, check the cost of using T.

The decimal trials set D with `SED` and clear it afterward with `CLD`. Both operations are included. A result one cycle short in each trial suggests a missing decimal arithmetic cycle.

| # | Timed sequence | Fast cycles |
|---|---|---|
| 1 | `SET` and `NOP`, 2 + 2 | 4 |
| 2 | `LDX #`, `SET` and `ADC #`, 2 + 2 + 2 + 3 | 9 |
| 3 | `LDX #`, `SET` and `ORA` with an absolute address, 2 + 2 + 5 + 3 | 12 |
| 4 | `SED`, `ADC #` and `CLD`, 2 + 2 + 1 + 2 | 7 |
| 5 | `SED`, `SBC` with an absolute address and `CLD`, 2 + 5 + 1 + 2 | 10 |

### 15. BLOCK CYCLES

**How much of a block transfer is paid once?**

The ROM measures a one-byte `TII` and repeats with 32 bytes, then times the other four modes at the longer length. The difference of 186 cycles for 31 additional bytes gives six cycles per byte.

Removing six cycles from the short run leaves 17 fixed cycles. A constant error across both sizes points to that fixed cost. An error that grows with length points to the copy loop.

| # | RAM transfer | Fast cycles |
|---|---|---|
| 1 | `TII` of 1 byte | 23 |
| 2–6 | `TII`, `TDD`, `TIN`, `TIA` and `TAI` of 32 bytes | 209 each |

## Video accesses and CPU speed

The video display controller (VDC) and video color encoder (VCE) occupy `$0000–$07FF` in the normal mapping. Tests 16 and 17 avoid waits for video memory so the [extra cycle per video access](https://github.com/drhelius/turbo-tests/wiki/Access#the-extra-video-cycle) is visible. Test 18 changes the duration of a CPU cycle.

### 16. VIDEO CYCLES

**Is the video delay charged for each access?**

The ROM times ordinary loads and stores, dedicated video writes and instructions that combine operations. `INC` reads and writes an unused VCE port, adding two cycles to seven. `TST` only reads VDC status, adding one to eight.

The final loads access the sound generator, timer, controller port and interrupt request register `$1403`. A common result of six there suggests the video delay extends across the whole hardware bank.

| # | Timed instruction | Fast cycles |
|---|---|---|
| 1 | `LDA` of the VDC status | 6 |
| 2–3 | `STA` and `LDA` of `$0406`, in the VCE | 6 each |
| 4–5 | `ST0`, `ST1` | 5 each |
| 6 | `INC $0406`, a read and a write | 9 |
| 7 | `TST` of the VDC status | 9 |
| 8–11 | `LDA` from sound, timer, controller and interrupt ports | 5 each |

### 17. VIDEO BLOCKS

**Does a transfer pay for video accesses on both sides?**

The ROM selects VDC register 7 (horizontal scroll). It uses `TIN` to copy 32 bytes from RAM to a fixed address, first the unused VCE port `$0406` and later the low scroll port `$0002`. Each byte costs six cycles plus one for each end that touches a video chip. The fixed cost stays at 17.

The final `TIN` reads `$0406–$0425` in order, including mirrors of the palette data ports. Every write goes to `$0406`. Getting 241 instead of 273 would account for just one video access per byte.

| # | Transfer path | Fast cycles |
|---|---|---|
| 1 | 32 bytes from RAM to the VCE | 241 |
| 2 | 1 byte from the VCE to RAM | 24 |
| 3 | 32 bytes from RAM to the VDC scroll register | 241 |
| 4 | 32 bytes with the VCE as source and destination | 273 |

### 18. SPEED CHANGE

**How much time elapses when the program changes speed twice?**

Starting at high speed, the ROM first measures a switch to low speed and back with `CSL` and `CSH`. Each switch takes three cycles. In the model the last runs at the new speed. Two fast cycles and one slow give `2 + 4` fast cycles for the switch to slow. Two slow and one fast give `8 + 1` for the return. The pair measures their sum.

The remaining trials insert work between the switches. Each slow cycle lasts four fast cycles. A constant offset suggests checking the 15-cycle pair. A growing error suggests checking the ratio.

| # | Timed sequence | Fast cycles |
|---|---|---|
| 1 | `CSL`, `CSH`, (2 + 4) + (8 + 1) | 15 |
| 2 | `CSL`, `CSL`, `CSH` | 27 |
| 3 | `CSL`, four `NOP` instructions, `CSH` | 47 |
| 4 | `CSL`, RAM load, `CSH` | 35 |
| 5 | `CSL`, VDC status load taking six slow cycles, `CSH` | 39 |
| 6 | `CSL`, eight-byte `TII`, `CSH` | 275 |

## Locating the access inside an instruction

Tests 19–21 use a timer request as a changing input. The CPU leaves interrupts disabled so the ROM can see the request without entering a handler. Each trial stops the timer, waits 40 fast cycles, clears the previous request by writing `$1403` and starts the timer with reload zero. This gives a nominal period of 1024 fast cycles.

After the start write ends, the ROM waits 994 fast cycles before the first sequence and adds one cycle to that delay on each successive trial.

Across 32 starts, early reads of `$1403` see the timer request bit (bit 2) clear and later ones see it set. An early write leaves the coming request pending. A write late enough to acknowledge it leaves the bit clear.

The ROM counts how many accesses were too early. If a reference load reading in cycle 5 is early 28 times and another sequence is early 26 times, that sequence sampled two cycles later, in cycle 7.

Positions count from **cycle 1 of the whole sequence**, including any setup. `NONE` means all 32 trials fell on the same side of the change, except that the initial reference check in test 19 reports the actual count.

### 19. READ CYCLE

**When does the CPU sample its operand?**

The reference `LDA $1403` ends 999 through 1030 cycles after the end of the start write. The first read with bit 2 set occurs at 1027 or 1028 depending on the alignment of the timer and CPU clocks at power-on. That leaves 28 or 29 early reads. The ROM uses this count to locate the other reads.

The final two comparisons separate access time from total length. `TST` reads one cycle before it finishes. With `LDX` and `SET` ahead of `AND`, the read comes at `2 + 2 + 5`. The three extra cycles for updating memory come afterward.

| # | Reference count or sequence | Count for #1, then read cycle |
|---|---|---|
| 1 | Reference reads before the request | 28–29 |
| 2 | `NOP` then `LDA` | 7 |
| 3–4 | `LDX` alone, then `BIT` preceded by a two-cycle load | 5, 7 |
| 5 | Set X to 255 and load across a page boundary | 7 |
| 6 | `LDA [zp]` | 7 |
| 7–8 | Clear index and execute `LDA [zp],Y` or `LDA [zp,X]` | 9 each |
| 9 | `TST` with an immediate mask and absolute address | 7 |
| 10 | `LDX`, `SET`, absolute `AND` | 9 |

### 20. WRITE CYCLE

**When does a write reach the request register?**

Writing any value to `$1403` clears a pending timer request. The ROM repeats the sweep using `STZ $1403` as a cycle-5 write reference. After each sequence a seven-cycle `JSR` enters a 60-cycle delay. The five-cycle request read ends 72 cycles after the sequence. This gives writes their own reference because a read and a write can take effect at different points within a cycle.

`INC` and `TSB` write two cycles after an ordinary store. A result of 5 would place the update at the read. The two-byte `TIN` writes to the same address twice, so its second write can clear a request the first missed.

| # | Sequence | Write cycle |
|---|---|---|
| 1 | `STA` with an absolute address | 5 |
| 2 | `STA` with an absolute address and X, 2 + 5 | 7 |
| 3 | `STA [zp]` | 7 |
| 4–5 | `INC` and `TSB` with an absolute address | 7 each |
| 6 | `TII`, the first byte | 17 |
| 7 | `TIN`, the second byte | 23 |

### 21. BLOCK READS

**Do all five transfer modes sample the first byte together?**

A block read from `$1403` copies zero to RAM. The CPU’s input/output buffer still captures the device byte, so the ROM reads that buffer through `$1400` immediately after the copy and tests bit 2. If the sweep always gives `NONE`, check that the transfer updates the buffer even when it copies zero.

The transfer spends 14 cycles in setup. The first read occurs in cycle 15. The buffer samples the timer bit [one master clock after the load samples it](https://github.com/drhelius/turbo-tests/wiki/Timer-edges#reading-through-the-io-buffer) in the timing model. A request arriving in that gap makes the buffer see it one fast cycle before a normal load does. That gives one fewer early trial. The subtraction therefore adds one to the apparent read cycle, giving 16.

The first `TII` sets **one offset for the whole test**.

For the last check `TII` starts at `$1402` so the second byte reaches `$1403` six cycles later. A first result of 15 requires 15 for every other first byte and 21 for the second. A first result of 16 requires 16 and 22.

| # | Transfer and byte sampled | Apparent read cycle |
|---|---|---|
| 1 | First byte of `TII` | 15 or 16 |
| 2–5 | First byte of `TDD`, `TIN`, `TIA`, `TAI` | All equal to check 1 |
| 6 | Second byte of `TII` | 21 or 22, exactly check 1 + 6 |

## The full address space

A copy of every possible CPU address outlasts the timer period used in tests 9–18. The final test uses the timer counter itself to check roughly how much time passed.

### 22. LENGTH 0

**Does a zero length copy all 65,536 bytes?**

`TIN` advances the source and keeps one destination. The ROM temporarily maps RAM over the hardware ports so reading the whole address space cannot disturb the devices. A one-byte copy establishes `$A7` as the first byte. A length of zero should wrap the source all the way around and finish with the preceding byte, `$3C`. Skipping the copy or copying once would leave `$A7`.

At six cycles per byte plus 17, the copy takes 384 timer units of 1024 cycles plus 17 cycles. A 400-cycle head start keeps the sample away from a transition. Reload 99 gives a 100-unit period. Advancing 384 units leaves the count at 99 minus 84, or 15. This coarse check can miss small errors and whole multiples of 100 units.

| # | Observation | Expected byte |
|---|---|---|
| 1 | Destination after copying one byte | `$A7` |
| 2 | Destination after copying with length zero | `$3C` |
| 3 | Low seven timer bits after the full copy | `$0F` |
