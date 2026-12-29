# bus

Map bank `$FF` at MPR0 unless the case changes the mapping. The addresses below are CPU addresses. These checks do not require raster timing.

`$1400` reads back the I/O buffer. The ROM writes distinctive patterns so that a retained bit can be distinguished from a constant or a bit driven by the selected device.

## 1. BUFFER WRITE

Any write to `$0800–$17FF` leaves its byte in the I/O buffer, also when the address is not a register. Before each write the test clears the buffer, and afterward it reads `$1400`.

The values have bits that the registers do not keep, such as `$AF` in `$1402`. Getting only the low three bits there means that the buffer was filled from the register and not from the bus. A `$00` means that the write did not reach the buffer.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write to `$1400` and `$1401`, which are not registers | `$A5`, `$5A` |
| 3–4 | Write to `$1402` and `$1403` | `$AF`, `$C3` |
| 5–7 | Write to the sound generator, the timer and the port | `$95`, `$69`, `$96` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_write`](bus.asm#L49)

## 2. BUFFER READ

A read of the timer, the interrupt controller or the port also updates the buffer. The bits that the chip does not drive keep their old value, so `$A0` in the buffer and a mask of 6 give `$A6`.

The test reads the register first and then `$1400`. A result equal to the old buffer means that only writes update it. A `$06` in checks 1 or 2 means that the missing bits were read as 0.

| # | Check | Expected |
|---|---|---|
| 1–2 | Buffer `$A0` and `$58`, read of `$1402` with the value 6 | `$A6`, `$5E` |
| 3–4 | Buffer `$80` and `$70`, read of the timer with the value 6 | `$86`, `$06` |
| 5 | Difference between the byte read from the port and the buffer | `$00` |
| 6 | Bits 4 and 5 of the port. Buttons, region and CD hardware do not affect these bits | `$30` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_read`](bus.asm#L63)

## 3. BUFFER KEPT

Accesses to the VDC, the VCE, RAM and ROM do not change the I/O buffer. The test puts `$3C` in it, makes one access and reads `$1400`. The first four checks use reads and renew the value each time.

The last three use writes, including `ST0` and `ST1`, and do not renew it. A failure in check 5 or 6 can therefore carry over to the next ones.

| # | Check | Expected |
|---|---|---|
| 1–4 | Read of the VDC, the VCE, the RAM and the ROM | `$3C` each |
| 5–7 | Write to the VCE, to the RAM, and `ST0` and `ST1` | `$3C` each |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_kept`](bus.asm#L89)

## 4. SOUND READ

The sound generator, `$1400` and `$1401` have nothing to read, so the CPU gets the I/O buffer. The test writes a different value to `$1400` before each read, at addresses up to the end of each area.

A constant `$FF` or `$00` means that these reads were treated as an empty bus. A returned sound register means that the write-only registers were made readable.

| # | Check | Expected |
|---|---|---|
| 1–3 | `$0800`, `$0809` and `$0BFF`, in the sound generator | `$A5`, `$5A`, `$C3` |
| 4–5 | `$1401` and `$17FC` (a mirror of `$1400`) | `$3C`, `$96` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_sound`](bus.asm#L114)

## 5. IRQ UPPER BITS

`$1402` and `$1403` drive only bits 0 to 2, and bits 3 to 7 come from the I/O buffer. The test changes the buffer between reads while the mask stays at 2.

For `$1403` it checks only the upper five bits, because a pending request can change the others. Code that compares the whole byte without a mask works or fails depending on the last I/O access.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$1402` with the value 2, and `$F8` or `$00` in the buffer | `$FA`, `$02` |
| 3–4 | Bits 3 to 7 of `$1403`, with `$A8` or `$00` in the buffer | `$A8`, `$00` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_upper`](bus.asm#L123)

## 6. IRQ MIRRORS

The four addresses of the interrupt controller repeat through `$17FF`. The test writes the mask at `$1406` and `$17FE` and reads it at `$1402`, then reads it at `$17FE`.

A timer period gives a request to read at `$17FF`, and a write there must clear it in `$1403`. If check 4 passes and check 5 fails, the mirror is decoded for reads but not for the acknowledge.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write to `$1406` and to `$17FE`, read of `$1402` | `$01`, `$02` |
| 3 | Read of `$17FE` | `$02` |
| 4 | A timer request in `$17FF` | `$04` |
| 5 | The request after a write to `$17FF` | `$00` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_irq_mirrors`](bus.asm#L147)

## 7. BLOCK READ I/O

A block transfer that reads `$0800–$17FF` copies `$00`, although the buffer takes the same byte as in a normal read. The four `TII` cases check the copied byte and the value read back from `$1400`. Check 9 uses `TAI` and checks only the destination.

The first eight checks go in pairs, first the copy and then the buffer. If the copy has the value of the register, the transfer was handled like `LDA`. A zero in the buffer suggests that the copied zero replaced the actual byte. In checks 6 and 8, an unchanged buffer suggests that the read failed to update it.

| # | Check | Expected |
|---|---|---|
| 1–2 | From `$1400` | `$00`, `$A5` |
| 3–4 | From the sound generator | `$00`, `$A5` |
| 5–6 | From `$1402` with the value 6 | `$00`, `$A6` |
| 7–8 | From the timer with the value 6 | `$00`, `$86` |
| 9 | `TAI` from `$1400` | `$00` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_block_io`](bus.asm#L194)

## 8. BLOCK READ VCE

The zeros of the previous test do not apply to the video chips, where a block transfer copies the bits driven by the chip. `TII` reads two bytes from the VCE data port, then two from the VDC data port with a known word in VRAM.

For the color, only bit 0 of the high byte counts. Zeros in checks 1, 3 and 4 mean that the I/O rule was extended to the whole hardware page.

| # | Check | Expected |
|---|---|---|
| 1–2 | The color `$05A` of the VCE, and only bit 0 of its high byte | `$5A`, `$00` |
| 3–4 | The word `$1234` of the VRAM | `$34`, `$12` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_block_vce`](bus.asm#L218)

## 9. VCE UNUSED

The VCE registers that cannot be read return `$FF`, and so do the unused addresses. The high byte of a color has one real bit, and the test stores a color of 0 to make it clear.

On a PC Engine the other seven bits read as 1, which gives `$FE`. On a SuperGrafx they are not constant, so check 7 looks only at bit 0. On PC Engine, `$00` in check 7 means that the unused bits were read as 0.

| # | Check | Expected |
|---|---|---|
| 1–6 | `$0400`, `$0401`, `$0402`, `$0403`, `$0406` and `$0407` | `$FF` each |
| 7 | High byte of the color `$000` | `$FE` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_vce_unused`](bus.asm#L256)

## 10. VCE MIRRORS

The eight VCE addresses repeat through `$07FF`. The test sets a palette address and writes a color with `$040A–$040D`, after storing a different color through the normal registers. It then selects the same color through `$07FA` and `$07FB`.

For check 4 the ROM writes low bytes `$5A` and `$33` to adjacent entries. It reads `$07FD` to advance the address, then compares the next low byte at `$0404`. Getting `$5A` instead of `$33` points to a missing increment.

| # | Check | Expected |
|---|---|---|
| 1–2 | Write `$0A5` with `$040A–$040D`. Read the low byte at `$0404` and the high byte at `$040D`. In the SuperGrafx, only bit 0 of the high byte counts | `$A5`, `$FE` |
| 3 | The same color with the address in `$07FA` and `$07FB`, read in `$07FC` | `$A5` |
| 4 | Read `$0404` after the high-byte read at `$07FD` | `$33` |

[HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [`test_vce_mirrors`](bus.asm#L280)

## 11. VDC MIRRORS

The four VDC addresses repeat through `$0007`, and the group repeats every 32 addresses through `$03FF`. Each case selects registers, writes a VRAM word and reads it back through one mirror. The read address is set with `ST0`, `ST1` and `ST2`, which do not depend on the mirror.

All cases use the same word with different values, so data from the previous case means that the mirrored writes were lost. The PC Engine has more mirrors, but these ones are the same in both consoles.

| # | Check | Expected |
|---|---|---|
| 1–2 | `$0000` | `$10`, `$11` |
| 3–4 | `$0004` | `$20`, `$21` |
| 5–6 | `$0020` | `$30`, `$31` |
| 7–8 | `$03E4` | `$40`, `$41` |

[HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [`test_vdc_mirrors`](bus.asm#L343)

## 12. STORE NO READ

An indexed store on the HuC6280 does not read its target first. Some related processors do, and here that read would clear the vertical blank flag, bit 5 of the VDC status.

The test waits longer than a frame, writes to `$0000` with an index of 0 and then reads the status. A `$00` in check 2 or 3 means that the store made an extra read. The last check confirms that a real read does clear the flag.

| # | Check | Expected |
|---|---|---|
| 1 | The flag without a store before | `$20` |
| 2 | After `STA $0000,X` | `$20` |
| 3 | After `STA [zp],Y` | `$20` |
| 4 | A second read, which finds it clear | `$00` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_store`](bus.asm#L358)

## 13. INDEX CARRY

When an index crosses a page, the CPU does not access the address without the carry. The test uses `$0706` with an index of 255, so the real address is `$0805`, in the sound generator.

The address without the carry is `$0705`, a VCE mirror where any access moves to the next color. A `$22` in checks 1 to 3 shows that extra access. The last three checks verify the I/O buffer effects. They cannot distinguish `$0805` from another port with the same behavior.

| # | Check | Expected |
|---|---|---|
| 1 | After `LDA $0706,X` with X = 255 | `$11` |
| 2 | After `STA $0706,X` | `$11` |
| 3 | After `LDA [zp],Y` | `$11` |
| 4–6 | The actual address is `$0805`. Check the first read, the buffer after the store and the indirect read | `$5A`, `$00`, `$5A` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_carry`](bus.asm#L386)

## 14. ST WITH MPR0

`ST0`, `ST1` and `ST2` write to the VDC without using the mapping registers. The test maps RAM at MPR0, writes a VRAM word with them, then restores the hardware page and reads the word back.

An emulator that sends these writes through logical address `$0000` leaves the old word in VRAM. It also overwrites bytes of the RAM bank mapped there, so later failures can come from the same error.

| # | Check | Expected |
|---|---|---|
| 1–2 | The word `$6677` in the VRAM | `$77`, `$66` |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_st`](bus.asm#L432)

## 15. RAM BANKS

Banks `$F8` to `$FB` share 8 KB on the PC Engine and hold 32 KB on the SuperGrafx. The test writes 3, 2, 1 and 0 to the same offset of banks `$FB` through `$F8`, in descending order, and then reads all four.

On a PC Engine the last write appears in every bank. The ROM identifies the console by checking whether `$F8` and `$F9` share RAM. Check the console name on the screen too, because a SuperGrafx with only 8 KB can pass as a PC Engine.

| # | Check | Expected |
|---|---|---|
| 1 | The bank `$F8` | `$00` |
| 2–4 | Difference between the banks `$F9` to `$FB` and what this console has | `$00` each |

[Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [`test_ram`](bus.asm#L452)
