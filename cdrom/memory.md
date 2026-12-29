# ADPCM memory

[Disc guide](README.md) · Group 2 · RAM records 6–14 (one-based)

Each of the seven regions spans offsets −4 through +9 around its reference address, wrapping at 16 bits. The centers are `$1234`, `$5679`, `$1279`, `$5634`, `$0000`, `$0100` and `$8000`. The [zone_bytes table](group-memory.asm#L47) gives the initial bytes in that order.

## 1. READ POINTER

Setup leaves `$C9` in the buffer and the next sequential byte at `$567B`, and the address changes to `$1234`. Six sequences of `$180D` then try to move the pointer. Each sequence runs twice, first with two reads before the final `$00` and two after it, and then with all four reads after it.

The memory reads one nibble at a time, high nibble first, and bits 2 and 3 act on the pointer after each nibble. When bit 2 clears, the pointer loads the address if bit 3 was set.

It then advances one nibble if bit 3 is now clear. Mixed bytes such as `$FC` show the exact nibble where the pointer moved. A model that moves whole bytes cannot produce them.

| # | Values of `$180D` before the `$00` | Reads before and after | Reads after |
|---|---|---|---|
| 1–8 | `$08`, the usual way to read | `$C9 $FC $CC $CF` | `$C9 $F9 $50 $5A` |
| 9–16 | `$0C` | `$C9 $FF $FF $FB` | `$C9 $FB $C7 $88` |
| 17–24 | `$0C $08` | `$C9 $CC $CC $CF` | `$C9 $CF $BC $78` |
| 25–32 | `$08 $0C $08` | `$C9 $CC $CC $CF` | `$C9 $CF $BC $78` |
| 33–40 | `$04` | `$C9 $FF $FF $95` | `$C9 $95 $05 $A3` |
| 41–48 | `$04 $08` | `$C9 $FC $CC $CF` | `$C9 $F9 $50 $5A` |

The bytes from `$1234` are `$CF $BC $78`, and the ones after the old place are `$F9 $50 $5A`. If a byte is right but one place early or late, check what happens when bit 2 clears. If its halves are of two places, look at when the pointer takes the address.

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_reads`](group-memory.asm#L213)

## 2. CHANGED ADDRESS

Checks 1–15 set bit 3 of `$180D` first and then change the low byte, the high byte or both bytes of the address. Bit 3 does not change again before the read, so the pointer must take the current address and not a copy from when the bit went on.

The first byte is the old buffered `$C9`. The second joins a high nibble from the old place with one from the new place. Checks 16–33 set `$0000`, `$0100` or `$8000` before bit 3 goes on and read forward from there.

| # | Check | Expected |
|---|---|---|
| 1–5 | A new low byte, `$1279`: one read, then `$180D` at 0 and four reads | `$C9 $F6 $6A $21 $16` |
| 6–10 | A new high byte, `$5634` | `$C9 $F7 $7B $45 $15` |
| 11–15 | Both bytes, `$5679` | `$C9 $F0 $0A $C9 $F9` |
| 16–21 | From `$0000`: one read, `$180D` at 0 and five reads | `$C9 $FA $A1 $1C $AD $7C` |
| 22–27 | From `$0100` | `$C9 $F0 $02 $6C $A0 $0B` |
| 28–33 | From `$8000` | `$C9 $F5 $51 $4A $AC $6D` |

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_hold`](group-memory.asm#L237)

## 3. WRITE POINTER

The write pointer starts at `$5679` for checks 1–10 and the address is `$1234`. Each sequence of `$180D` writes `$E1` and `$D2`, and one check then compares all 98 bytes of the zones.

Writes store the high nibble first and move their own pointer after each nibble. When bit 0 clears, the write pointer loads the address if bit 1 is still set. Otherwise it advances one nibble. Clearing both bits together skips the load.

A `$02` pulse without a write must not move it. Checks 11–13 change the address while bit 1 is on. GOT and EXP show the first listed change that is wrong. If those are right, they show the first other byte that changed.

| # | Sequence of writes | Bytes that change |
|---|---|---|
| 1 | `$02`, `$E1`, `$00`, `$D2` | `$1234 = $D2`, `$5679 = $EA` |
| 2 | `$02`, `$00`, `$E1`, `$D2` | `$5679 = $E1`, `$567A = $D2` |
| 3–4 | `$03`, `$00`: `$E1` before or after the `$00` | `$5679 = $1D`, `$567A = $29`, or `$5679 = $0E`, `$567A = $1D`, `$567B = $29` |
| 5–6 | `$03`, `$02`, `$00`, the same two ways | `$1234 = $D2`, or `$1234 = $E1`, `$1235 = $D2` |
| 7–8 | `$02`, `$03`, `$02`, `$00` | The same as 5–6 |
| 9–10 | `$01`, `$00` | The same as 3–4 |
| 11–13 | `$02`, a new low byte, high byte or both, `$E1`, `$00`, `$D2` | `$1279`, `$5634` or `$5679` `= $D2` |

The comparison covers only the seven regions. In checks 11–13 the high nibble written outside them is not checked.

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_writes`](group-memory.asm#L299)

## 4. HALF FLAG

Each step has one check. The value adds `$01` for bit 0 of `$180C`, `$04` for the half flag and `$08` for the end flag of `$1803`. After the check of each reset, the program loads length 0. The steps cross `$8000` in both directions.

A read from `$8000` turns the half flag on, but a write from `$8000` leaves it off, because the chip tests the count before each nibble. Comparing only once per byte, or after the update, moves the change by one access. Loading a length must not change the flag.

| # | Steps | Expected |
|---|---|---|
| 1–8 | Reset, length `$7FFE`, 3 writes, 3 reads | `$00 $00 $04 $04 $00 $00 $04 $04` |
| 9–14 | Reset, length `$7FFF`, read, 3 writes | `$00 $00 $04 $04 $04 $00` |
| 15–21 | Reset, length `$8000`, read, 2 writes, 2 reads | `$00 $00 $04 $04 $00 $00 $04` |
| 22–26 | Reset, length `$8000`, write, 2 reads | `$00 $00 $00 $00 $04` |
| 27–32 | Reset, length `$8002`, 4 reads | `$00 $00 $00 $00 $04 $04` |
| 33–39 | Reset, length `$FFFF`, 2 writes, 3 reads | `$00` each |

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_half`](group-memory.asm#L579)

## 5. END FLAG

The end flag belongs to the access that finds length 0, not to the one that reaches it. A length of 5 therefore needs 6 reads. "Reads to the end" counts reads until the end flag is on. At length 0, a read leaves only the end flags on, while a write also turns on the half flag.

The steps also separate the two ways to clear them. A new length clears the end flag and keeps the half flag, and a reset clears both. A count that is one too low means the flag comes when the length reaches 0.

| # | Steps | Expected |
|---|---|---|
| 1–7 | Reset, length 0, 2 reads, write, 2 reads | `$00 $00 $09 $09 $0D $0D $0D` |
| 8–13 | Reset, length 1, 2 reads, write, read | `$00 $00 $04 $09 $0D $0D` |
| 14–18 | Reset, length 0, write, 2 reads | `$00 $00 $0D $0D $0D` |
| 19–25 | Reset, length 5, reads to the end, 2 writes, length 3, reads to the end | `$00 $00`, 6, `$0D $0D $04`, 4 |
| 26–29 | Reset, write, length `$FFFF`, read | `$00 $0D $04 $00` |
| 30–32 | Reset, write, reset | `$00 $0D $00` |

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_end`](group-memory.asm#L625)

## 6. LONG LENGTH

Long runs of writes show what happens to the count after the end and beyond 16 bits. Once the end flag is on, writes still add to the length but reads no longer subtract from it. The half flag shows where the hidden count is.

The last sequence starts at `$FFFF` and stays at `$00` through 65537 writes, and the end flag comes with the next one. A 16-bit byte count wraps too early and sets flags during that run.

| # | Steps | Expected |
|---|---|---|
| 1–7 | Reset, read, 32767 writes, write, read, 2 writes | `$00 $09 $0D $0D $0D $09 $09` |
| 8–16 | Reset, write, 3 reads, 32767 writes, write, read, write | `$00 $0D $0D $0D $0D $0D $09 $09 $09` |
| 17–24 | Reset, length `$FFFF`, write, 65535 writes, 3 writes, reads to the end | `$00 $00 $00 $00 $00 $0D $0D`, 0 |

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_long`](group-memory.asm#L663)

## 7. LENGTH HELD

While bit 4 of `$180D` is on, the length follows the address. The first sequence changes the address from 3 to 1 with the bit still on, and the count must use 1. Later sequences read and write with the bit on.

The half flag still works, but the length does not move and the end flag does not come, even at length 0. Counting starts again when the bit goes off. The last sequence changes the address with the bit off, which must leave the length at 9. A result based on 2 there means the length still follows the address.

| # | Steps. Bit 4 of `$180D` stays on until "off" | Expected |
|---|---|---|
| 1–5 | Reset, address 3 with the bit on, address 1, off, reads to the end | `$00 $00 $00 $00`, 2 |
| 6–11 | Reset, address 2, 2 writes, off, reads to the end | `$00 $00 $04 $04 $04`, 3 |
| 12–17 | Reset, address 4, 2 reads, off, reads to the end | `$00 $00 $04 $04 $04`, 5 |
| 18–23 | Reset, address 0, 2 reads, off, read | `$00 $00 $04 $04 $04 $09` |
| 24–27 | Reset, length 9 and off, address 2, reads to the end | `$00 $00 $00`, 10 |

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_held`](group-memory.asm#L693)

## 8. TIMES

Each check makes 24 accesses to `$180A` with varied waits between them and reads `$180C` a fixed number of cycles later. It counts how many still have bit 2 on for a write, or bit 7 for a read. The memory serves the CPU in slots about 12 cycles apart, so the middle distances must give a mix.

A count of 0 means every access finished before that sample. A count of 24 means none did. Check access latency and slot timing. The short and long distances set the limits of that delay.

| # | Check | Expected |
|---|---|---|
| 1–3 | Writes still pending 7, 15 and 31 cycles later | 24, 1–23, 0 |
| 4–6 | Reads still pending 15, 23 and 37 cycles later | 24, 1–23, 0 |

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_times`](group-memory.asm#L737)

## 9. CLOSE READS

The test reads `$180A` twice, 5 to 31 cycles apart, with 24 trials at each of 14 distances. The memory has `$50 $61 $72` and the length is 1. A second read that is too early is lost and returns `$50`, `$60` or `$61`. `$60` has the new high nibble and the old low one.

An accepted read returns `$61`, sets the end flag and makes the third read return `$72`. If `$60` never appears, check for a whole-byte update or a gap between nibbles too short to sample. Any other combination means that the data, the pointer and the length disagree.

| # | Check | Expected |
|---|---|---|
| 1 | At 5 cycles, second reads that were accepted or had the new byte | 0 |
| 2 | At 31 cycles, second reads that were accepted | 24 |
| 3 | In all, reads with the new high nibble and the old low nibble, `$60` | 1–255 |
| 4 | Results that are not one of the four | 0 |

[ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) · [`memory_close`](group-memory.asm#L814)
