# ADPCM transfer

[Disc guide](README.md) · Group 4 · RAM records 25–28 (one-based)

Each test stops if the transfer times out. A sector has eight 256-byte pages. The page number, sector number and CRC identify each page. All period-based times use hundredths of the rate-0 nibble period, even during rate-14 playback.

An intact sector gives eight good pages. Tests 3 and 4 need the playback period (`$AD01` if unavailable). An unfinished ADPCM write blocks subsequent ADPCM cases with `$AD00`.

## 1. ONE SECTOR

The test reads three sectors and writes `$01` to `$180B` three times. The first write takes sector 1 and turns off. The second comes between sectors, with no request on the bus, so it must turn off and leave sector 2 for the CPU.

The third comes with a request and takes sector 3. The CPU also writes `$5A` between the two transfers. The memory must have sector 1, `$5A` and sector 3 in order.

If check 3 returns `$01`, the transfer stayed on and the test stops. If it passes but check 4 or 5 fails, look for bytes taken after `$180B` cleared. A short CPU read with no earlier failure gives BLOCKED.

| # | Check | Expected |
|---|---|---|
| 1 | Bits 0 and 1 of `$180B` after the first sector | `$00` |
| 2 | Signals between the sectors | `$88` |
| 3 | Bits 0 and 1 of `$180B` 0.4 ms after the second `$01` | `$00` |
| 4 | Signals 1 ms after the next request | `$C8` |
| 5 | Good pages of the second sector, from the CPU | `$08` |
| 6 | Bits 0 and 1 of `$180B` after the third sector | `$00` |
| 7–8 | Status and low byte of the number of data bytes left for the CPU | `$00` each |
| 9 | Good pages of the first sector in the ADPCM memory | `$08` |
| 10 | The byte that the CPU wrote after it | `$5A` |
| 11 | Good pages of the third sector | `$08` |

[Transferring sectors to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) · [`transfer_one`](group-transfer.asm#L67)

## 2. ALL SECTORS

The test writes `$02` to `$180B` once and reads three sectors. This mode must stay on in the gap between sectors and also when the drive reaches status. The first sample comes about 10 ms after the write, when the first sector is done and the bus has no request.

The program then turns the transfer off, writes `$5A` and checks the memory. If `$180B` is 0 in check 2, the mode stops after one sector like `$01`. A bad page or a misplaced `$5A` means that bytes were lost, repeated or added.

| # | Check | Expected |
|---|---|---|
| 1–2 | Between the first two sectors: signals and bits 0–1 of `$180B` | `$88`, `$02` |
| 3–4 | When the drive gives the status: signals and bits 0–1 of `$180B` | `$D8`, `$02` |
| 5 | Status | `$00` |
| 6–8 | Good pages of the three sectors | `$08` each |
| 9 | The byte that the CPU wrote after them | `$5A` |

[Transferring sectors to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) · [`transfer_all`](group-transfer.asm#L146)

## 3. TWO SLOTS

The test loads a length 512 or 1536 bytes below 32768 and transfers a sector. The first byte turns on the half flag, and the byte that finds 32768 turns it off. Each byte takes two memory slots, and a period at rate 0 has 288, so the flag stays on for about 3.56 and 10.67 periods.

If both times change by the same factor, the transfer speed is wrong. A similar error in both points to the moment when the flag changes. Times that are too long can also mean that the drive offers its bytes too slowly.

| # | Check | Expected |
|---|---|---|
| 1 | With 512 bytes left to 32768 | 348–364 |
| 2 | With 1536 bytes left | 1059–1075 |

[Transferring sectors to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) · [`transfer_slots`](group-transfer.asm#L208)

## 4. AND PLAYBACK

A sector goes to the ADPCM memory while the sound plays at rate 14. The length starts 1000 bytes below 32768. Each transferred byte adds two nibbles in two slots, and the playback removes one nibble every 36 slots. The half flag therefore goes off after about 1029 bytes, or 714 hundredths of a period.

A result near 694 means that the playback did not reduce the length. A longer time can indicate a slower transfer or playback consuming too many nibbles. The other checks confirm that the sound still plays and that the sector and the next `$5A` are intact.

| # | Check | Expected |
|---|---|---|
| 1 | Bits 0 and 1 of `$180B` after the sector | `$00` |
| 2 | Time with the half flag on, with 1000 bytes left | 705–723 |
| 3 | Bit 3 of `$180C` after the transfer | `$08` |
| 4 | Status | `$00` |
| 5–6 | Good pages of the sector, and the byte after it | `$08`, `$5A` |

[Transferring sectors to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) · [`transfer_playback`](group-transfer.asm#L253)
