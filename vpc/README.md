# vpc

The registers of the HuC6202, and how the CPU reaches the two VDCs of the SuperGrafx. This ROM needs a SuperGrafx. Only ACCESS CYCLES uses the CPU timer. The documentation is in [HuC6202](../docs/huc6202.md). What the VPC does with the picture is in [visual-sgx](../visual-sgx).

**1 – REGISTERS**: the CPU can read the last value of each register.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$0008` and `$0009`, the priorities | `$A5`, `$5A` |
| 3–4 | `$000A` and `$000C`, the low bytes of the widths | `$C3`, `$3C` |
| 5 | `$0008` again, after the other writes | `$A5` |
| 6–7 | `$000E`, the destination of the `ST` instructions | `$01`, `$00` |

**2 – WIDTH BITS**: the widths have 10 bits, and `$000E` has one. The bits that do not exist are 0.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$FF` in `$000B` and `$FE` in `$000D` | `$03`, `$02` |
| 3 | `$FF` in `$000E` | `$01` |

**3 – ONE BYTE**: each byte of a width is independent.

| # | Check | Expected |
|---|---|---|
| 1 | The high byte after a write to the low byte | `$02` |
| 2 | The low byte after a write to the high byte | `$34` |
| 3 | The low byte of the other width | `$00` |

**4 – NOT USED**

| # | Check | Expected |
|---|---|---|
| 1–2 | `$000F` after a write of `$FF` and of `$5A` | `$00` each |

**5 – MIRRORS**: the registers repeat every 32 addresses until `$03FF`.

| # | Check | Expected |
|---|---|---|
| 1 | Write to `$0028`, read of `$0008` | `$96` |
| 2–3 | Write to `$03E9`, read of `$0009` and `$0029` | `$69` each |
| 4 | Read of `$03E8` | `$96` |

**6 – EMPTY AREA**: there is no chip in the last 8 addresses of each group.

| # | Check | Expected |
|---|---|---|
| 1–4 | `$0018`, `$001A`, `$001F` and the mirror `$0038` | `$FF` each |

**7 – VDC ADDRESSES**: the VDC A is in `$0000` and the VDC B in `$0010`, with their own memory. The words of the VRAM of A start with `$A0`, and the ones of B with `$B0`.

| # | Check | Expected |
|---|---|---|
| 1–2 | The same address in A and in B | `$A001`, `$B001` |
| 3–4 | Another address | `$A0C8`, `$B0C8` |
| 5–7 | The VDC B in its mirror `$0014–$0017`: a word, and the low byte of the next one | `$03`, `$B0`, `$04` |

**8 – ST TO A AND B**: the bit 0 of `$000E` sends `ST0`, `ST1` and `ST2` to the VDC A or to the VDC B.

| # | Check | Expected |
|---|---|---|
| 1–2 | A word written with the value 0: A and B | `$C111`, `$B005` |
| 3–4 | Another one with the value 1: A and B | `$A006`, `$C222` |

**9 – ONLY ST**: the normal stores and the block transfers always use their address, also with the value 1 in `$000E`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Set the read addresses with `STA`, then read A and B with `LDA` | `$A009`, `$B009` |
| 3–4 | Two words copied to the VDC A with `TIA` | `$1234`, `$5678` |
| 5–6 | The same addresses of B, without changes | `$B00A`, `$B00B` |
| 7 | Use `ST0`, `ST1` and `ST2` to write the next word. It must reach B | `$CAFE` |

**10 – ACCESS CYCLES**: the accesses to the VPC and to both VDCs have the extra cycle of the video chips.

| # | Check | Expected |
|---|---|---|
| 1–2 | `LDA` and `STA` in the VPC | 6 each |
| 3–4 | `LDA` of the status of B and of A | 6 each |

**11 – RAM BANKS**: the banks `$F8` to `$FB` are 32 KB, without mirrors.

| # | Check | Expected |
|---|---|---|
| 1–4 | A different byte in each bank | `$5A`, `$5B`, `$58`, `$59` |

**12 – ST WITHOUT MPR0**: `ST0`, `ST1` and `ST2` do not use the bank registers. With RAM instead of the hardware page in MPR0, they still reach the VDC that `$000E` [selects](../docs/huc6202.md#34-the-destination-of-st0-st1-and-st2).

| # | Check | Expected |
|---|---|---|
| 1 | The word written to A | `$1200` |
| 2 | The word written to B in the same address | `$1201` |
| 3 | The bank in MPR0 during the writes, read with `TMA` | `$F8` |
