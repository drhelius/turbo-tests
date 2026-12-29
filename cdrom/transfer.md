# CD-ROM tests for transfers to ADPCM memory

The CD unit can copy data from the drive straight into sound memory. The player decodes the data there using adaptive differential pulse-code modulation (ADPCM). When using [direct memory access](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA#transfer-modes) (DMA), the CPU chooses the destination and starts the transfer. The hardware acknowledges each data byte. The CPU still finishes the command and, in continuous mode, clears DMA before acknowledging status.

The difficult part is deciding who takes the next byte. A gap between sectors can look like the end of a read even though the drive still owes the program data.

Group 4 uses numbered sectors to find out which bytes reached sound memory and which stayed on the bus for the CPU. The CPU also writes a marker byte of its own. For example, after a single 2048-byte transfer to `$4000`, that marker should land at `$4800`. A correct sector followed by a missing marker is a reason to check where the transfer left the write pointer.

RAM records 25–28 hold these results. Within each test, `#` identifies the first failed comparison. A missing data request can leave a test **BLOCKED** before the transfer starts. An unfinished ADPCM write blocks later ADPCM tests with `$AD00`. Only tests 3 and 4 need playback calibration. They report **BLOCKED** with `$AD01` if it fails.

## Who takes the next sector?

A READ command asks the drive for several sectors. The tests sample the high five bits of the bus register at `$1800`. During data delivery, `$88` means the drive is busy between requests and `$C8` means a byte is waiting. At `$D8` the drive offers the command status. A status byte of `$00` means success.

Sector numbers count from zero on the disc. Bits 0 and 1 of `$180B` select the transfer mode. To check the result, the program splits each sector into eight 256-byte pages. A page counts only if its page number, sector number and 16-bit checksum (CRC) all match. Even an intact page in the wrong position fails.

### 1. ONE SECTOR

**Does a single-sector transfer wait for the next sector if the CPU starts it too early?**

The drive reads sectors 4102–4104. The CPU writes `$01` to `$180B` when the first byte is ready, waits for the transfer to turn itself off and writes `$5A` through the sound data port at `$180A`. It tries `$01` again in the gap. This time the transfer should turn off without taking a byte. A millisecond after the next request, sector 4103 should still be waiting for the CPU.

The CPU reads that sector itself and starts the last transfer with a byte ready. Sound memory should now contain sector 4102, the marker and sector 4104.

If the mode stays active, the test stops. A result of `$01` in check 3 means this happened in the gap. If check 3 passes but 4 or 5 fails, look for a transfer that took data after its mode bits cleared. An incomplete CPU read reports **BLOCKED** if no earlier comparison failed.

| # | Observation | Expected |
|---|---|---|
| 1 | Mode after sector 4102 | `$00` |
| 2 | Bus after the CPU writes the marker | `$88` |
| 3 | Mode about 0.4 ms after starting in the gap | `$00` |
| 4 | Bus about 1 ms after the request for sector 4103 | `$C8` |
| 5 | Valid pages of sector 4103 read by the CPU | `$08` |
| 6 | Mode after sector 4104 | `$00` |
| 7 | Command status | `$00` |
| 8 | Data bytes left for the CPU after the last transfer | 0 |
| 9 | Valid pages of sector 4102 at `$4000` | `$08` |
| 10 | Marker at `$4800` | `$5A` |
| 11 | Valid pages of sector 4104 at `$4801` | `$08` |

### 2. ALL SECTORS

**Does continuous mode stay enabled even when the drive has only status left to send?**

The program requests sectors 4110–4112 and writes `$02` once when data is ready. On the Duo tested the first [sector transfer](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA#transfer-time) takes about 7.1 ms and the next request arrives about 13.3 ms after the first. Sampling the bus and mode at 10 ms catches the gap. The test samples both again at the status request. A zero mode in check 2 suggests the transfer stopped at the first gap.

The CPU disables DMA before accepting status. If the status request never appears, the test ends after check 4. Otherwise the CPU writes `$5A` and reads back the three sectors and the marker. A failed page check or a misplaced marker can reveal a missing, repeated or extra byte even if the mode stayed on throughout.

| # | Observation | Expected |
|---|---|---|
| 1–2 | Bus and mode between sectors 4110 and 4111 | `$88`, `$02` |
| 3–4 | Bus and mode when the drive offers status | `$D8`, `$02` |
| 5 | Command status | `$00` |
| 6–8 | Valid pages in sectors 4110, 4111 and 4112, in order | `$08` each |
| 9 | Marker at `$5800` | `$5A` |

## Timing the transfer with the length counter

The CPU cannot read the running sound length directly. It can watch the half flag, bit 2 of `$1803`. Before each nibble, the hardware sets this flag if the count is below 32768 bytes and clears it otherwise. By starting a known distance below the threshold, the program can time part of a transfer without including the wait for the drive.

A memory slot is the time for one four-bit access, or one nibble. A [playback period](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback#playback-rate) spans `18 × (16 − rate)` slots. The program measures one period at rate 0 (288 slots) and uses a hundredth of that time as its unit, even when playback runs faster.

### 3. TWO SLOTS

**How much time does each incoming byte take?**

The program transfers sector 4118 twice with playback stopped. The first byte sets the half flag. The byte that finds the length at 32768 clears it. Starting 512 bytes below that level puts 512 byte intervals between those two events.

At two slots per byte, 512 intervals take `512 × 2 / 288 ≈ 3.56` periods. Starting 1536 bytes below the threshold takes about 10.67 periods. The displayed values are in hundredths, about 356 and 1067.

If a single-sector transfer stays enabled for about 30 ms, the test stops waiting. A proportional timing error points to the transfer rate or the rate at which the drive supplies bytes. A similar fixed error in both readings suggests checking when the flag changes.

| # | Starting length | Time from half flag set to half flag clear |
|---|---|---|
| 1 | `$7E00`, 512 bytes below the threshold | 348–364 |
| 2 | `$7A00`, 1536 bytes below the threshold | 1059–1075 |

### 4. AND PLAYBACK

**Do transfers and playback update the same length at the same time?**

The program loads `$7C18`, 1000 bytes below the threshold, and starts playback at rate 14. The first playback nibble sets the half flag and starts the measurement. The CPU then starts DMA for sector 4126. Each transferred byte adds two nibbles in two slots. Playback consumes one nibble every `18 × (16 − 14) = 36` slots.

In 36 slots the [counter gains 35 nibbles](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA#transferring-during-playback). Gaining 2000 nibbles therefore takes about 1029 transferred bytes, or 714 hundredths of a rate-0 period. The accepted range allows for the short delay between detecting half and starting DMA.

A reading near 694 would fit a transfer with no playback subtraction. A time above 723 suggests a slow transfer or playback consuming too many nibbles. Compare the times in TWO SLOTS with playback stopped.

The program checks that playback is still active, then stops it and verifies the sector and marker. If DMA stays active, it skips the final three checks.

| # | Observation | Expected |
|---|---|---|
| 1 | Mode after sector 4126 | `$00` |
| 2 | Time from half flag set to half flag clear | 705–723 |
| 3 | Playing bit, bit 3 of `$180C`, after the transfer | `$08` |
| 4 | Command status | `$00` |
| 5 | Valid pages of sector 4126 at `$4000` | `$08` |
| 6 | Marker at `$4800` | `$5A` |

[Back to the CD-ROM tests](README.md)
