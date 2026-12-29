# CD-ROM tests for Arcade Card memory and arithmetic

The optional Arcade Card adds 2 MB of RAM. The CPU reaches that memory through four ports. Each port has its own [address registers](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card#address-calculation), but all four see the same RAM. The program can therefore write a byte at a known address through one port and ask a second port to find it by calculation.

Three values are easy to confuse. A port stores a 24-bit base and a 16-bit offset. The memory uses only the low 21 bits of the calculated address. For example, a port with base `$1FFFFE` and offset 3 can reach byte `$000001`. Reading the base back should still give `$1FFFFE` unless a separate operation changed it.

Group 9 occupies RAM records 56–62. The program expects `$00 $00 $10 $51` at `$1AFC–$1AFF` in ascending address order. The program reads them from `$1AFF` down and stops at the first mismatch. If identification fails, all seven tests show **NONE** and do not count toward the totals. If a card is present but the group shows **NONE**, check the identification reads first.

For a card that passes identification, `#` identifies the first failed comparison in the named test. Multi-byte results below are written as whole numbers. The program checks one byte at a time, low byte first.

## Registers and the 32-bit shifter

Each port has a block of 16 register addresses starting at `$1A00`, `$1A10`, `$1A20` or `$1A30`. Register numbers below are decimal offsets within a block. Registers 0 and 1 both access data. Registers 2–4 hold the base, 5–6 the offset, 7–8 the increment and 9 the control.

Depending on the control, writing register 5, 6 or 10 can [add the offset to the base](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card#adding-the-offset-to-the-base). The card also has a separate set of registers for shifting and rotating bits.

### 1. REGISTERS

**Can one port overwrite another port's settings?**

With all four controls clear, the program fills registers 2–8 of every port before reading any back. It chooses each value by applying exclusive OR (XOR) with `$A7` to the low byte of the register address. If two ports share storage by mistake, the earlier port will return the later port's pattern.

The program also reads registers 11–15, checks that the control drops bit 7 and probes five addresses outside the four blocks. A base byte at one of the last five addresses suggests the card ignores an address bit when selecting a port.

| # | Registers read | Expected bytes in order |
|---|---|---|
| 1–12 | Port 0, registers 2–8 then 11–15 | `$A5 $A4 $A3 $A2 $A1 $A0 $AF`, then five `$FF` |
| 13–24 | Port 1, same registers | `$B5 $B4 $B3 $B2 $B1 $B0 $BF`, then five `$FF` |
| 25–36 | Port 2, same registers | `$85 $84 $83 $82 $81 $80 $8F`, then five `$FF` |
| 37–48 | Port 3, same registers | `$95 $94 $93 $92 $91 $90 $9F`, then five `$FF` |
| 49–50 | Controls of ports 0 and 3 after writing `$D5` and `$AA` | `$55`, `$2A` |
| 51–55 | `$1A42`, `$1A72`, `$1A82`, `$1AC2`, `$1AD2` | `$FF` each |

### 2. SHIFTER

**Does a count write operate on the current four bytes, and where do the outgoing bits go?**

The CPU loads `$81C2A5F3` at `$1AE0–$1AE3` before each operation. Writing a count to `$1AE4` shifts the value and fills the vacated bits with zeros. Writing it to `$1AE5` [rotates the outgoing bits](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card#shifter) back into the opposite end. The top bit starts set, so a left shift by one ends in `$E6` and a left rotation ends in `$E7`.

Only the low four count bits take effect and read back. Zero leaves the number unchanged, 1 through 7 shift left by that many bits and 8 through 15 shift right by 16 minus the count. Each group of five checks compares the count first and then the four result bytes. For example, checks 1–5 expect `$01 $E6 $4B $85 $03`.

| # | Count written | Count read | Shift result | Rotate # | Rotate result |
|---|---|---|---|---|---|
| 1–5 | `$01` | `$01` | `$03854BE6` | 36–40 | `$03854BE7` |
| 6–10 | `$07` | `$07` | `$E152F980` | 41–45 | `$E152F9C0` |
| 11–15 | `$08` | `$08` | `$0081C2A5` | 46–50 | `$F381C2A5` |
| 16–20 | `$0F` | `$0F` | `$40E152F9` | 51–55 | `$C0E152F9` |
| 21–25 | `$00` | `$00` | `$81C2A5F3` | 56–60 | `$81C2A5F3` |
| 26–30 | `$31` | `$01` | `$03854BE6` | 61–65 | `$03854BE7` |
| 31–35 | `$F8` | `$08` | `$0081C2A5` | 66–70 | `$F381C2A5` |

The last pair chains two shifts. Between them the CPU replaces only the second byte of the first result, making `$91A2FFC0`. A value of `$3C` in check 77 suggests that write was ignored. A value of `$80` in check 76 would fit shifting the original input again.

| # | Operation | Expected |
|---|---|---|
| 71–75 | Load `$12345678` and shift left by 3 | Count `$03`, result `$91A2B3C0` |
| 76–79 | Write `$FF` to `$1AE1` and shift left by 4 | Result `$1A2FFC00` |

## Calculating an address and changing the port

The next three tests separate the address used for a single access from changes that persist in the registers. First the program checks where a byte lands. Then it reads back the registers after data accesses and after writes that explicitly add the offset to the base.

### 3. ADDRESS

**When is the offset included, and can it move an address backward?**

Port 3 writes nine different bytes directly to the expected addresses. Port 0 reads them with the listed settings. Then port 0 writes the bitwise complement of each byte and port 3 reads it at the reference address. The two check numbers in a row cover these opposite directions.

Control bit 1 includes the offset in the address. Bit 3 treats it as a signed 16-bit value. Thus `$8000` adds 32768 in check 2 and subtracts 32768 in check 3.

Failures confined to the negative offsets in checks 3 and 8 and their return checks 12 and 17 suggest a sign extension error. Failures close to the top of RAM point to the 21-bit wrap. If both directions fail in one row, compare the calculated address on port 0 with the reference address on port 3.

| # | Control | Base | Offset | RAM address | Port 0 reads | Port 3 reads |
|---|---|---|---|---|---|---|
| 1, 10 | `$02` | `$000010` | `$7FFF` | `$00800F` | `$09` | `$F6` |
| 2, 11 | `$02` | `$000010` | `$8000` | `$008010` | `$08` | `$F7` |
| 3, 12 | `$0A` | `$000010` | `$8000` | `$1F8010` | `$07` | `$F8` |
| 4, 13 | `$0A` | `$000020` | `$7FFF` | `$00801F` | `$06` | `$F9` |
| 5, 14 | `$08` | `$001234` | `$5678` | `$001234` | `$05` | `$FA` |
| 6, 15 | `$02` | `$1FFFFE` | `$0003` | `$000001` | `$04` | `$FB` |
| 7, 16 | `$00` | `$E00040` | `$0000` | `$000040` | `$03` | `$FC` |
| 8, 17 | `$0A` | `$FF0005` | `$FFF0` | `$1EFFF5` | `$02` | `$FD` |
| 9, 18 | `$02` | `$FFFFF0` | `$0030` | `$000020` | `$01` | `$FE` |

### 4. INCREMENT

**Which register advances after a data access, and at what width does it wrap?**

The CPU reads port 0 through `$1A00`, `$1A01` and `$1A00`. It then checks three base bytes and two offset bytes. Control bit 0 enables the increment. With bit 4 set it goes to the base, otherwise to the offset. The offset can advance even when bit 1 excludes it from the RAM address.

Bit 2 makes the increment signed when added to the base. Compare checks 16–20 with 21–25. The same `$FFFF` adds 65535 or subtracts 1 on each read. Checks 6–10 catch a base cut short at the 21-bit RAM limit of `$1FFFFF`. Checks 11–15 verify that the base wraps after `$FFFFFF`, its 24-bit limit.

| # | Control | Base | Offset | Increment | Base after | Offset after |
|---|---|---|---|---|---|---|
| 1–5 | `$01` | `$000100` | `$FFFE` | `$0001` | `$000100` | `$0001` |
| 6–10 | `$11` | `$1FFFFE` | `$1234` | `$0001` | `$200001` | `$1234` |
| 11–15 | `$11` | `$FFFFFE` | `$0000` | `$0001` | `$000001` | `$0000` |
| 16–20 | `$11` | `$030001` | `$0000` | `$FFFF` | `$05FFFE` | `$0000` |
| 21–25 | `$15` | `$030001` | `$0000` | `$FFFF` | `$02FFFE` | `$0000` |
| 26–30 | `$15` | `$000100` | `$55AA` | `$7FFF` | `$0180FD` | `$55AA` |
| 31–35 | `$13` | `$000200` | `$0010` | `$0100` | `$000500` | `$0010` |
| 36–40 | `$03` | `$000200` | `$8000` | `$8001` | `$000200` | `$0003` |
| 41–45 | `$05` | `$000300` | `$0002` | `$FFFF` | `$000300` | `$FFFF` |
| 46–50 | `$0B` | `$000400` | `$7FFE` | `$0001` | `$000400` | `$8001` |
| 51–55 | `$16` | `$000500` | `$0010` | `$0005` | `$000500` | `$0010` |

The final three checks establish the order of the operations. With an increment of 1 in the base, the CPU writes three bytes through the same alternating port addresses. Port 3 reads back from the original base. If `$A1` lands one byte late, the port probably advanced before the write.

| # | RAM addresses read through port 3 | Expected |
|---|---|---|
| 56–58 | `$012340–$012342` | `$A1 $A2 $A3` |

### 5. ADD OFFSET

**Which register write permanently adds the offset to the base?**

The program loads the base and offset with control clear, selects the control and makes one write. Bits 5–6 select the trigger. With `$20` it is register 5 (offset low byte), with `$40` register 6 (high byte) and with `$60` register 10. With both bits clear no write triggers the addition. Each row checks the three base bytes and then the two offset bytes.

In the first row the new low byte makes the offset `$1256`. Adding that to `$001000` gives `$002256`. Using the old offset would give `$002234`. Checks 51–60 write the same byte back to show that the write itself triggers the add.

If only these checks fail, look for an implementation that waits for the value to change. The last rows test signed offsets with bit 3 and wrapping of the 24-bit sum.

| # | Control | Base | Offset | Write to a register | Base after | Offset after |
|---|---|---|---|---|---|---|
| 1–5 | `$20` | `$001000` | `$1234` | `$56` to register 5 | `$002256` | `$1256` |
| 6–10 | `$20` | `$001000` | `$1234` | `$56` to register 6 | `$001000` | `$5634` |
| 11–15 | `$20` | `$001000` | `$1234` | `$56` to register 10 | `$001000` | `$1234` |
| 16–20 | `$40` | `$001000` | `$1234` | `$56` to register 5 | `$001000` | `$1256` |
| 21–25 | `$40` | `$001000` | `$1234` | `$56` to register 6 | `$006634` | `$5634` |
| 26–30 | `$40` | `$001000` | `$1234` | `$56` to register 10 | `$001000` | `$1234` |
| 31–35 | `$60` | `$001000` | `$1234` | `$56` to register 5 | `$001000` | `$1256` |
| 36–40 | `$60` | `$001000` | `$1234` | `$56` to register 6 | `$001000` | `$5634` |
| 41–45 | `$60` | `$001000` | `$1234` | `$56` to register 10 | `$002234` | `$1234` |
| 46–50 | `$00` | `$001000` | `$1234` | `$56` to register 10 | `$001000` | `$1234` |
| 51–55 | `$20` | `$001000` | `$1234` | `$34` to register 5, the same value | `$002234` | `$1234` |
| 56–60 | `$40` | `$001000` | `$1234` | `$12` to register 6, the same value | `$002234` | `$1234` |
| 61–65 | `$48` | `$012000` | `$0010` | `$FF` to register 6 | `$011F10` | `$FF10` |
| 66–70 | `$40` | `$012000` | `$0010` | `$FF` to register 6 | `$021F10` | `$FF10` |
| 71–75 | `$68` | `$000010` | `$8000` | `$00` to register 10 | `$FF8010` | `$8000` |
| 76–80 | `$60` | `$FFFFF0` | `$0020` | `$00` to register 10 | `$000010` | `$0020` |

## Accessing the ports through CPU instructions

The card also maps each data port across an entire CPU memory bank. A block transfer can access the same port repeatedly even as the CPU address changes. The final test puts a read and a write close together and checks both the memory contents and the number of advances.

### 6. BANKS

**Does the bank number select the port regardless of the address inside the bank?**

The CPU maps banks `$40–$43` in turn at `$6000–$7FFF`. It first uses the block transfer instruction `TII` to copy 16 bytes to `$6100` in bank `$40`. Although `TII` increments both CPU addresses, every destination byte should go through port 0. Its base starts at `$012340` and advances by 16.

Next the program sets the four bases to `$012340–$012343` and reads at `$7234` in each bank. Each read should advance just its own port once. That leaves port 1 at `$012342` for an eight-byte `TII` from `$6000` in bank `$41`. If checks 2–5 give wrong data but checks 6–9 show the right advances, check whether the address within the bank leaked into the RAM calculation.

| # | Observation | Expected |
|---|---|---|
| 1 | Low base byte of port 0 after writing 16 bytes | `$50` |
| 2–5 | Reads at bank offset `$1234`, banks `$40` through `$43` | `$3C $A5 $01 $FE` |
| 6–9 | Low base bytes of ports 0 through 3 after those reads | `$41 $42 $43 $44` |
| 10 | Low base byte of port 1 after the eight-byte transfer | `$4A` |
| 11–18 | Eight bytes copied from bank `$41` | `$01 $FE $77 $10 $C8 $5B $92 $0D` |

### 7. LOST WRITE

**Will a port accept a data write two fast CPU cycles after a data read?**

Before each instruction the program restores `$10 $20 $30` at `$012340` and sets port 0 there with an increment of 1 in the base. A read returns `$10` and advances to `$012341`. If an `INC` write succeeds, it stores `$11` at that second address and advances again. Reading back the low base byte and all three data bytes distinguishes these effects.

At high CPU speed the closely spaced data accesses in `INC`, `TSB` and a one-byte `TII` leave only the effects of the read. If the base ends in `$42` in check 1, 5 or 9, the port counted a second access. Check the next three bytes to see whether it also stored the write.

At low speed the two cycles last as long as eight fast cycles. At high speed, an `LDA` followed by an `STA` leaves five fast cycles between accesses. Both longer gaps let the [data write complete](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card#same-port-example).

The test only inspects the three bytes shown and the port position. It cannot exclude a write elsewhere. The last `TII` targets register 7 instead. That register takes the write, and the base advances using the old increment.

| # | Operation on port 0 | Low base byte | RAM bytes from `$012340` |
|---|---|---|---|
| 1–4 | Fast `INC` | `$41` | `$10 $20 $30` |
| 5–8 | Fast `TSB` with accumulator `$0F` | `$41` | `$10 $20 $30` |
| 9–12 | Fast `TII` from data to data | `$41` | `$10 $20 $30` |
| 13–16 | Slow `INC` | `$42` | `$10 $11 $30` |
| 17–20 | Slow `TII` from data to data | `$42` | `$10 $10 $30` |
| 21–24 | Fast `LDA` followed by `STA` | `$42` | `$10 $10 $30` |

| # | Fast `TII` from data to register 7 | Expected |
|---|---|---|
| 25 | Low byte of the new increment | `$10` |
| 26–29 | Low base byte and three RAM bytes | `$41`, `$10 $20 $30` |

[Back to the CD-ROM tests](README.md)
