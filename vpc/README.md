# vpc

SuperGrafx only. ACCESS CYCLES uses the CPU timer. The register checks establish what the CPU reads back and which VDC receives each write. Use [visual-sgx](../visual-sgx) to verify how those settings affect pixels.

## 1. REGISTERS

The CPU writes distinct values to both priority registers and the low bytes of both window widths, then reads each one back. It reads `$0008` again after the other writes to catch registers that share storage.

It also switches `$000E` to VDC B and back to VDC A. A changed `$0008` points to address aliasing, while a constant or open-bus value means the register is treated as write-only.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$0008` and `$0009`, the priorities | `$A5`, `$5A` |
| 3–4 | `$000A` and `$000C`, the low bytes of the widths | `$C3`, `$3C` |
| 5 | `$0008` again, after the other writes | `$A5` |
| 6–7 | `$000E`, the destination of the `ST` instructions | `$01`, `$00` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_registers`](vpc.asm#L117)

## 2. WIDTH BITS

The routine writes bits that the registers do not have. The high byte of each window width keeps only bits 0 and 1, so `$FF` reads as `$03` and `$FE` reads as `$02`.

`$000E` keeps only bit 0, so `$FF` reads as `$01`. An extra bit indicates incorrect readback. Each high byte is read immediately after its write, so this case cannot detect a latch shared by the two windows. The [circle](../visual-sgx/README.md#1-circle) uses different widths at the same time.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$FF` in `$000B` and `$FE` in `$000D` | `$03`, `$02` |
| 3 | `$FF` in `$000E` | `$01` |

[Window boundaries and line timing](https://github.com/drhelius/turbo-tests/wiki/Windows) · [`test_width`](vpc.asm#L134)

## 3. ONE BYTE

The routine sets both bytes of window 1, rewrites the low byte and checks that the high byte stays `$02`. It then rewrites the high byte and checks that the low byte stays `$34`.

Window 2 must still read zero in its low byte. A lost byte means one write clears or reloads the full width. A nonzero window 2 value means both windows share storage or address decoding.

| # | Check | Expected |
|---|---|---|
| 1 | The high byte after a write to the low byte | `$02` |
| 2 | The low byte after a write to the high byte | `$34` |
| 3 | The low byte of the other width | `$00` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_byte`](vpc.asm#L145)

## 4. NOT USED

The CPU writes `$FF` and then `$5A` to the unused address `$000F` and reads it after each write. Both reads must return `$00`.

Reading back the written value means the address has storage it should not have. A result of `$FF` means it is treated like the empty area at `$0018`–`$001F`, although this address belongs to the VPC range.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$000F` after a write of `$FF` and of `$5A` | `$00` each |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_unused`](vpc.asm#L162)

## 5. MIRRORS

The 32-byte register block repeats through `$03FF`. The routine writes priority registers through mirrors at `$0028` and `$03E9`, then reads them through the base addresses and other mirrors.

The last access uses `$03E8`, in the final block. A failure only at the high addresses means mirroring stops too early. If the base address keeps an old value, the mirror write went to separate storage or was ignored.

| # | Check | Expected |
|---|---|---|
| 1 | Write to `$0028`, read of `$0008` | `$96` |
| 2–3 | Write to `$03E9`, read of `$0009` and `$0029` | `$69` each |
| 4 | Read of `$03E8` | `$96` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_mirrors`](vpc.asm#L168)

## 6. EMPTY AREA

Reads from `$0018`, `$001A` and `$001F` must return `$FF`, and so must the mirror at `$0038`. These addresses follow VDC B in each 32-byte block and contain no register. A VDC status or data value here means the decode of VDC B extends too far. A failure only at `$0038` points to the repeated block.

| # | Check | Expected |
|---|---|---|
| 1–4 | `$0018`, `$001A`, `$001F` and the mirror `$0038` | `$FF` each |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_empty`](vpc.asm#L184)

## 7. VDC ADDRESSES

The routine fills the same 256 VRAM addresses in both VDCs, using high byte `$A0` for A and `$B0` for B. Reads at offsets 1 and 200 must return each chip's own words.

It then reads offset 3 of VDC B through `$0014`–`$0017`, and the next low byte through `$0012`. Matching high bytes mean both ports reach one VRAM. If the last read is not `$04`, the mirrored high-byte read did not advance the same VDC B address.

| # | Check | Expected |
|---|---|---|
| 1–2 | The same address in A and in B | `$A001`, `$B001` |
| 3–4 | Another address | `$A0C8`, `$B0C8` |
| 5–7 | Read B through its mirror, then read the next low byte at `$0012` | `$03`, `$B0`, `$04` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_addresses`](vpc.asm#L196)

## 8. ST TO A AND B

With `$000E` at 0, `ST0`, `ST1` and `ST2` write `$C111` at offset 5 through VDC A. With it at 1, the same instructions write `$C222` at offset 6 through VDC B.

The test reads both offsets from both chips, so the unselected VRAM must keep its fill words. A new word in both chips means the write is duplicated. Two changes in A mean the emulator ignores `$000E`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write with `$000E = 0`. Read A and B | `$C111`, `$B005` |
| 3–4 | Write with `$000E = 1`. Read A and B | `$A006`, `$C222` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_st`](vpc.asm#L219)

## 9. ONLY ST

With `$000E` set to VDC B, `STA` and `LDA` still use the VDC named by their address, and `TIA` still copies two words into VDC A. VDC B has its write address set to the same offset beforehand, so a misrouted transfer would overwrite its fill words.

The following `ST` writes must reach B. Changes at offsets 10 or 11 in B mean the selection wrongly affects block transfers. A missing `$CAFE` means it no longer applies to `ST`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Set the read addresses with `STA`, then read A and B with `LDA` | `$A009`, `$B009` |
| 3–4 | Two words copied to the VDC A with `TIA` | `$1234`, `$5678` |
| 5–6 | The same addresses of B, without changes | `$B00A`, `$B00B` |
| 7 | Use `ST0`, `ST1` and `ST2` to write the next word. It must reach B | `$CAFE` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_only`](vpc.asm#L243)

## 10. ACCESS CYCLES

The CPU timer measures one absolute `LDA` or `STA` at a time for the VPC and the status ports of both VDCs. Each instruction must take 6 cycles, one more than the same access to ordinary memory.

A result of 5 means that address misses the video access penalty. If both the VPC and VDC B are short while A passes, check whether the penalty covers only A.

| # | Check | Expected |
|---|---|---|
| 1–2 | `LDA` and `STA` in the VPC | 6 each |
| 3–4 | `LDA` of the status of B and of A | 6 each |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_cycles`](vpc.asm#L272)

## 11. RAM BANKS

The routine maps banks `$FB` down to `$F8` in MPR3 and writes a different byte at the same offset in each. It then reads them back from `$F8` to `$FB`.

Startup requires distinct RAM at `$F8` and `$F9`. If `$FA` and `$FB` mirror them, checks 3 and 4 return `$5A` and `$5B`. Other repeated values identify which banks share storage.

| # | Check | Expected |
|---|---|---|
| 1–4 | A different byte in each bank | `$5A`, `$5B`, `$58`, `$59` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_ram`](vpc.asm#L289)

## 12. ST WITHOUT MPR0

The routine maps RAM bank `$F8` into MPR0, then uses `ST0`, `ST1` and `ST2` to write one word to VDC B and another to VDC A at the same offset. These instructions reach the VDC without using the bank registers, and `$000E` still selects the chip.

If the original fill words remain, the emulator probably sends `ST` through the MPR0 mapping. Check 3 compares the final `TMA` result. The second call replaces the bank value saved by the first.

| # | Check | Expected |
|---|---|---|
| 1 | The word written to A | `$1200` |
| 2 | The word written to B in the same address | `$1201` |
| 3 | The bank in MPR0 during the writes, read with `TMA` | `$F8` |

[Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [`test_unmapped`](vpc.asm#L325)
