# bus

The hardware page `$0000–$1FFF`: the mirrors of the registers, the bits that do not exist, the buffer of the I/O area, and what each access really touches. No test needs exact timing. The documentation is in [The rest of the hardware page](../docs/README.md#10-the-rest-of-the-hardware-page) and [The memory map](../docs/README.md#71-the-memory-map).

The **buffer** is the last byte that has passed between the CPU and one of the chips of `$0800–$17FF`. The tests read it in `$1400`.

**1 – BUFFER WRITE**: a write to each chip leaves its byte in the buffer.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write to `$1400` and `$1401`, which are not registers | `$A5`, `$5A` |
| 3–4 | Write to `$1402` and `$1403` | `$AF`, `$C3` |
| 5–7 | Write to the sound generator, the timer and the port | `$95`, `$69`, `$96` |

**2 – BUFFER READ**: a read of the timer, the interrupt controller or the port leaves in the buffer the byte that the CPU got. The bits that do not exist keep the old value.

| # | Check | Expected |
|---|---|---|
| 1–2 | Buffer `$A0` and `$58`, read of `$1402` with the value 6 | `$A6`, `$5E` |
| 3–4 | Buffer `$80` and `$70`, read of the timer with the value 6 | `$86`, `$06` |
| 5 | Difference between the byte read from the port and the buffer | `$00` |
| 6 | Bits 4 and 5 of the port. Buttons, region and CD hardware do not affect these bits | `$30` |

**3 – BUFFER KEPT**: the video chips, the memory and the ROM do not use the buffer.

| # | Check | Expected |
|---|---|---|
| 1–4 | Read of the VDC, the VCE, the RAM and the ROM | `$3C` each |
| 5–7 | Write to the VCE, to the RAM, and `ST0` and `ST1` | `$3C` each |

**4 – SOUND READ**: an address that cannot be read gives the buffer.

| # | Check | Expected |
|---|---|---|
| 1–3 | `$0800`, `$0809` and `$0BFF`, in the sound generator | `$A5`, `$5A`, `$C3` |
| 4–5 | `$1401` and `$17FC` (a mirror of `$1400`) | `$3C`, `$96` |

**5 – IRQ UPPER BITS**: `$1402` and `$1403` have three bits. The bits 3 to 7 come from the buffer.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$1402` with the value 2, and `$F8` or `$00` in the buffer | `$FA`, `$02` |
| 3–4 | Bits 3 to 7 of `$1403`, with `$A8` or `$00` in the buffer | `$A8`, `$00` |

**6 – IRQ MIRRORS**: the four addresses repeat until `$17FF`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write to `$1406` and to `$17FE`, read of `$1402` | `$01`, `$02` |
| 3 | Read of `$17FE` | `$02` |
| 4 | A timer request in `$17FF` | `$04` |
| 5 | The request after a write to `$17FF` | `$00` |

**7 – BLOCK READ I/O**: a block transfer that reads `$0800–$17FF` copies `$00`, but the buffer takes the byte of a normal read. The checks go in pairs, first the copy and then the buffer.

| # | Check | Expected |
|---|---|---|
| 1–2 | From `$1400` | `$00`, `$A5` |
| 3–4 | From the sound generator | `$00`, `$A5` |
| 5–6 | From `$1402` with the value 6 | `$00`, `$A6` |
| 7–8 | From the timer with the value 6 | `$00`, `$86` |
| 9 | `TAI` from `$1400` | `$00` |

**8 – BLOCK READ VCE**: a block transfer reads the video chips like `LDA`.

| # | Check | Expected |
|---|---|---|
| 1–2 | The color `$05A` of the VCE, and only the bit 0 of its high byte | `$5A`, `$00` |
| 3–4 | The word `$1234` of the VRAM | `$34`, `$12` |

**9 – VCE UNUSED**: the registers of the VCE that cannot be read, and the bits that do not exist, are 1. In a SuperGrafx nothing drives the bits 1 to 7 of the high byte of a color, so the check 7 looks only at the bit 0 there.

| # | Check | Expected |
|---|---|---|
| 1–6 | `$0400`, `$0401`, `$0402`, `$0403`, `$0406` and `$0407` | `$FF` each |
| 7 | High byte of the color `$000` | `$FE` |

**10 – VCE MIRRORS**: the eight addresses repeat until `$07FF`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write `$0A5` with `$040A–$040D`. Read the low byte at `$0404` and the high byte at `$040D`. In the SuperGrafx, only the bit 0 of the high byte counts | `$A5`, `$FE` |
| 3 | The same color with the address in `$07FA` and `$07FB`, read in `$07FC` | `$A5` |
| 4 | A read of `$07FD` goes to the next color | `$33` |

**11 – VDC MIRRORS**: a word written and read in each mirror. The four addresses repeat until `$0007`, and the group repeats every 32 addresses until `$03FF`. The PC Engine has more mirrors, but these ones are the same in both consoles.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$0000` | `$10`, `$11` |
| 3–4 | `$0004` | `$20`, `$21` |
| 5–6 | `$0020` | `$30`, `$31` |
| 7–8 | `$03E4` | `$40`, `$41` |

**12 – STORE NO READ**: some processors of this family read an address before they write to it. The HuC6280 does not. Here that read would clear the flag of the vertical blank, bit 5 of the VDC status.

| # | Check | Expected |
|---|---|---|
| 1 | The flag without a store before | `$20` |
| 2 | After `STA $0000,X` | `$20` |
| 3 | After `STA [zp],Y` | `$20` |
| 4 | A second read, which finds it clear | `$00` |

**13 – INDEX CARRY**: an index that crosses a page does not touch the address without the carry. Here it would be `$0705`, and an access there goes to the next color.

| # | Check | Expected |
|---|---|---|
| 1 | After `LDA $0706,X` with X = 255 | `$11` |
| 2 | After `STA $0706,X` | `$11` |
| 3 | After `LDA [zp],Y` | `$11` |
| 4–6 | The actual address is `$0805`. Check the first read, the buffer after the store and the indirect read | `$5A`, `$00`, `$5A` |

**14 – ST WITH MPR0**: `ST0`, `ST1` and `ST2` write to the VDC also when MPR0 has the RAM and not the hardware page.

| # | Check | Expected |
|---|---|---|
| 1–2 | The word `$6677` in the VRAM | `$77`, `$66` |

**15 – RAM BANKS**: banks `$F8` to `$FB` share 8 KB on the PC Engine and hold 32 KB on the SuperGrafx. The ROM identifies the console by checking whether `$F8` and `$F9` share RAM. Check the console name on the screen too. A SuperGrafx with only 8 KB can pass as a PC Engine.

| # | Check | Expected |
|---|---|---|
| 1 | The bank `$F8` | `$00` |
| 2–4 | Difference between the banks `$F9` to `$FB` and what this console has | `$00` each |
