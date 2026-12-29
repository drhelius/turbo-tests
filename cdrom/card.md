# Arcade Card

[Disc guide](README.md) · Group 9 · RAM records 56–62 (one-based)

The program reads four identification bytes at `$1AFC–$1AFF`. If they differ from `$00 $00 $10 $51`, all seven tests show NONE. Check identification reads before debugging the ports. Keep port base, offset and effective RAM address separate in the trace.

## 1. REGISTERS

The program writes a different value to registers 2 to 8 of all four ports with their controls at 0, and reads them only after the last write. A register shared between ports therefore shows the value of a later port.

Registers 11 to 15 give `$FF`. The control reads back without its bit 7. The last five reads look for copies of the ports in `$1A42–$1AD2`, where a card that decodes too few address bits gives a register value and not `$FF`.

| # | Check | Expected |
|---|---|---|
| 1–12 | Port 0: registers 2 to 8, and 11 to 15 | `$A5 $A4 $A3 $A2 $A1 $A0 $AF`, and `$FF` five times |
| 13–48 | Ports 1, 2 and 3, 12 checks each one | The low byte of the address XOR `$A7`, and `$FF` five times |
| 49–50 | Control of the ports 0 and 3 after `$D5` and `$AA` | `$55`, `$2A` |
| 51–55 | `$1A42`, `$1A72`, `$1A82`, `$1AC2` and `$1AD2` | `$FF` each |

[Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) · [`card_registers`](group-card.asm#L119)

## 2. SHIFTER

The program writes `$81C2A5F3` one byte at a time to `$1AE0–$1AE3`, and then a count to `$1AE4` for a shift or `$1AE5` for a rotation. The write of the count does the operation. Counts 1 to 7 go left, and 8 to 15 go right by 8 to 1.

Only the low four bits count and read back. Each row has five checks, the count and the four bytes of the result, the low one first. The last case changes one byte between two shifts. Ignoring that write gives `$3C` in check 77. Shifting the original value again gives `$80` in check 76.

| # | Count | Shift, `$1AE4` | # | Rotation, `$1AE5` |
|---|---|---|---|---|
| 1–5 | `$01` | `$03854BE6` | 36–40 | `$03854BE7` |
| 6–10 | `$07` | `$E152F980` | 41–45 | `$E152F9C0` |
| 11–15 | `$08` | `$0081C2A5` | 46–50 | `$F381C2A5` |
| 16–20 | `$0F` | `$40E152F9` | 51–55 | `$C0E152F9` |
| 21–25 | `$00` | `$81C2A5F3` | 56–60 | `$81C2A5F3` |
| 26–30 | `$31`, that is `$01` | `$03854BE6` | 61–65 | `$03854BE7` |
| 31–35 | `$F8`, that is `$08` | `$0081C2A5` | 66–70 | `$F381C2A5` |

| # | Check | Expected |
|---|---|---|
| 71–75 | `$12345678` with a shift of 3 | `$03`, `$91A2B3C0` |
| 76–79 | Then `$FF` in `$1AE1` and a shift of 4 | `$1A2FFC00` |

[Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) · [`card_shifter`](group-card.asm#L195)

## 3. ADDRESS

The program tests nine combinations of control, base and offset. Port 3 writes a number directly at each expected address and port 0 reads it through its base and offset, checks 1 to 9. Then port 0 writes and port 3 reads, checks 10 to 18.

Bit 1 adds the offset, bit 3 gives it a sign, and the address wraps at 21 bits. If only rows 3 and 8 fail, look at the sign. If the same row fails in both directions, check port 0’s calculated address and port 3’s reference address.

| # | Control | Base | Offset | Address |
|---|---|---|---|---|
| 1, 10 | `$02` | `$000010` | `$7FFF` | `$00800F` |
| 2, 11 | `$02` | `$000010` | `$8000` | `$008010` |
| 3, 12 | `$0A` | `$000010` | `$8000` | `$1F8010` |
| 4, 13 | `$0A` | `$000020` | `$7FFF` | `$00801F` |
| 5, 14 | `$08` | `$001234` | `$5678` | `$001234` |
| 6, 15 | `$02` | `$1FFFFE` | `$0003` | `$000001` |
| 7, 16 | `$00` | `$E00040` | `$0000` | `$000040` |
| 8, 17 | `$0A` | `$FF0005` | `$FFF0` | `$1EFFF5` |
| 9, 18 | `$02` | `$FFFFF0` | `$0030` | `$000020` |

Checks 1–9 expect `$09` down to `$01`. Checks 10–18 expect the complements, `$F6` through `$FE`.

[Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) · [`card_address`](group-card.asm#L238)

## 4. INCREMENT

The program reads the data of port 0 three times, through `$1A00`, `$1A01` and `$1A00`, and then checks the three bytes of the base and the two of the offset, the low one first. Bit 0 enables the increment, bit 4 chooses the base or the offset, and bit 2 gives the increment a sign in the 24-bit base.

The offset advances even when bit 1 does not use it in the address. Three writes then check the order, because the increment comes after each access. If `$A1` lands one address late, check for a pre-increment.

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

| # | Check | Expected |
|---|---|---|
| 56–58 | Three writes with an increment of 1, read with another port from the first address | `$A1 $A2 $A3` |

[Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) · [`card_increment`](group-card.asm#L276)

## 5. ADD OFFSET

The program loads the base and the offset with the control at 0, sets the control, and writes one register. Bits 5 and 6 choose the write that adds the offset to the base, `$20` the low byte of the offset, `$40` the high byte, `$60` register 10 and `$00` none.

The add uses the new byte and happens even if its value does not change. A failure only in checks 51–60 means that the card waits for a change of value. With bit 3 on, the offset has a sign. Each row has five checks.

| # | Control | Base | Offset | Write | Base after | Offset after |
|---|---|---|---|---|---|---|
| 1–5 | `$20` | `$001000` | `$1234` | 5: `$56` | `$002256` | `$1256` |
| 6–10 | `$20` | `$001000` | `$1234` | 6: `$56` | `$001000` | `$5634` |
| 11–15 | `$20` | `$001000` | `$1234` | 10: `$56` | `$001000` | `$1234` |
| 16–20 | `$40` | `$001000` | `$1234` | 5: `$56` | `$001000` | `$1256` |
| 21–25 | `$40` | `$001000` | `$1234` | 6: `$56` | `$006634` | `$5634` |
| 26–30 | `$40` | `$001000` | `$1234` | 10: `$56` | `$001000` | `$1234` |
| 31–35 | `$60` | `$001000` | `$1234` | 5: `$56` | `$001000` | `$1256` |
| 36–40 | `$60` | `$001000` | `$1234` | 6: `$56` | `$001000` | `$5634` |
| 41–45 | `$60` | `$001000` | `$1234` | 10: `$56` | `$002234` | `$1234` |
| 46–50 | `$00` | `$001000` | `$1234` | 10: `$56` | `$001000` | `$1234` |
| 51–55 | `$20` | `$001000` | `$1234` | 5: `$34`, the same value | `$002234` | `$1234` |
| 56–60 | `$40` | `$001000` | `$1234` | 6: `$12`, the same value | `$002234` | `$1234` |
| 61–65 | `$48` | `$012000` | `$0010` | 6: `$FF` | `$011F10` | `$FF10` |
| 66–70 | `$40` | `$012000` | `$0010` | 6: `$FF` | `$021F10` | `$FF10` |
| 71–75 | `$68` | `$000010` | `$8000` | 10: `$00` | `$FF8010` | `$8000` |
| 76–80 | `$60` | `$FFFFF0` | `$0020` | 10: `$00` | `$000010` | `$0020` |

[Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) · [`card_add`](group-card.asm#L357)

## 6. BANKS

The program uses banks `$40–$43` as the data of ports 0 to 3. A TII writes 16 bytes through bank `$40`, one read at offset `$1234` of each bank gives four consecutive bytes, and another TII reads 8 through bank `$41`.

The address inside the bank does not matter, and each byte moves its port once. Wrong data in checks 2–5 with right bases in 6–9 point to the memory address or the data, not to the increment.

| # | Check | Expected |
|---|---|---|
| 1 | Low byte of the base after a TII of 16 bytes to the bank `$40` | `$50` |
| 2–5 | One read in each bank, at the offset `$1234`, with the bases in four consecutive addresses | `$3C $A5 $01 $FE` |
| 6–9 | Low bytes of the four bases | `$41 $42 $43 $44` |
| 10 | Low byte of the base of the port 1 after a TII of 8 bytes from the bank `$41` | `$4A` |
| 11–18 | These 8 bytes | `$01 $FE $77 $10 $C8 $5B $92 $0D` |

[Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) · [`card_banks`](group-card.asm#L377)

## 7. LOST WRITE

The program puts `$10 $20 $30` at `$012340` and lets one instruction read and write port 0 with an increment of 1. At high speed, INC, TSB and TII write the data 2 cycles after the read.

The checked bytes stay unchanged and the port advances only once. At low speed, or with LDA and STA, both accesses work and the write goes to the next address.

A register still takes a write 2 cycles after the read, as the TII to register 7 shows. After each instruction there are four checks, the low byte of the base and the three bytes. If the base is `$42` in the first three cases, the card accepts a write that must be lost.

| # | Instruction | Expected |
|---|---|---|
| 1–4 | INC, high speed. The write is lost | `$41`, `$10 $20 $30` |
| 5–8 | TSB, high speed | `$41`, `$10 $20 $30` |
| 9–12 | TII of one byte from the port to itself, high speed | `$41`, `$10 $20 $30` |
| 13–16 | INC, low speed. The write goes to the next address | `$42`, `$10 $11 $30` |
| 17–20 | The same TII, low speed | `$42`, `$10 $10 $30` |
| 21–24 | LDA and STA, high speed | `$42`, `$10 $10 $30` |
| 25 | TII of one byte from the data to the register 7, high speed: the register | `$10` |
| 26–29 | The base, that advanced with the old increment, and the bytes | `$41`, `$10 $20 $30` |

[Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) · [`card_lost`](group-card.asm#L497)
