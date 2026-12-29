# Data

[Disc guide](README.md) · Group 6 · RAM records 35–40 (one-based)

Use the track layout in [the disc guide](README.md#the-disc). Times are in units of 1024 fast CPU cycles. A sequential sector takes about 93.2 units.

## 1. CONTENTS

The program reads five sectors with separate one-sector READs, from both data tracks and including the last numbered sector at LBA 68607.

A page is good if its CRC-16, page number and 24-bit sector number are all right, so valid data from another sector still fails. The value is the number of good pages. It is 0 if the drive does not give exactly one sector.

| # | Check | Expected |
|---|---|---|
| 1–5 | Good pages of the sectors 4102, 5125, 13505, 64512 and 68607 | `$08` each |

[Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data) · [`data_contents`](group-data.asm#L15)

## 2. 16 BITS

The program reads two sectors from LBA 65535, so the second one is at `$010000` and needs the third address byte. The program checks each sector number and its inverse in the first and last pages. Only the low bytes of the received and matching sector counts are compared.

If check 1 is right and check 2 is 1, one sector has a wrong or damaged number. Check for an address wrapping to `$0000` after `$FFFF`.

| # | Check | Expected |
|---|---|---|
| 1–2 | Sectors that came, and sectors with the right number | `$02` each |

[Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data) · [`data_carry`](group-data.asm#L58)

## 3. 256 SECTORS

The program sends a READ with length 0 from LBA `$FF80`, which must give 256 sectors, up to `$1007F`. A drive that takes 0 literally gives no sectors and fails both checks.

The range also crosses the 16-bit address limit halfway, so 256 sectors with only 128 right numbers point to the address carry and not to the length.

| # | Check | Expected |
|---|---|---|
| 1–2 | Sectors that came, and sectors with the right number | 256 each |

[Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data) · [`data_all`](group-data.asm#L69)

## 4. SECTOR TIME

The program records the first data request of 17 consecutive sectors from LBA 4102 and counts how many of the 16 intervals have 91 to 95 units. The disc gives a sector every 13.33 ms, or 93.2 units.

Up to three intervals can differ, because a drive can need another try. If check 1 is right and check 2 is low, the sector numbers match but delivery does not follow the expected cadence.

| # | Check | Expected |
|---|---|---|
| 1 | Sectors with the right number | `$11` |
| 2 | Times between two sectors that have 91 to 95 units, of 16 | 13–16 |

[Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data) · [`data_time`](group-data.asm#L80)

## 5. SLOW READ

The program reads 9 sectors from LBA 4102 three times, with a loop of about 10.6 ms per sector, with one of about 12.9 ms, and with a 2 ms pause before byte 1 of the first sector only. The first loop meets the deadline of about 12.0 ms. The second misses it but still ends before the next sector at 13.33 ms.

A late sector comes 512 units or more after the one before, because the disc has to turn again, and a normal one after 91 to 95 units. In the third run the next sector should be late. Check 10 tolerates one additional late sector in the remaining seven.

| # | Check | Expected |
|---|---|---|
| 1 | Fast loop: sectors with the right number | `$09` |
| 2 | Units to read sector 2 of the run | 71–79 |
| 3–4 | Late sectors and normal ones, of 8 | 0–1, 6–8 |
| 5–6 | Slow loop, sector count and units to read sector 2 | `$09`, 87–93 |
| 7 | Late sectors | 7–8 |
| 8 | Pause in one sector: sectors | `$09` |
| 9 | The next sector is late | `$01` |
| 10–11 | The other 7, late, and normal | 0–1, 5–7 |

If checks 2 and 6 pass but check 7 is low, too few sectors missed their deadline.

[Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data) · [`data_slow`](group-data.asm#L97)

## 6. LATE BYTE

The program pauses for about 2 ms before the same byte in each of 7 sectors, with bytes counted from 0. The transfer takes the same total time in all four cases, but a pause before byte 1 or 1540 makes the next sector late and one before byte 2046 or 2047 does not.

An emulator that applies the deadline to the last byte makes all four cases late. One that ignores the deadline makes none late.

| # | Pause before the byte | Sectors with the right number | Late sectors, of 6 | Normal ones |
|---|---|---|---|---|
| 1–3 | 1 | `$07` | 5–6 | 0–1 |
| 4–6 | 1540 | `$07` | 5–6 | 0–1 |
| 7–9 | 2046 | `$07` | 0–1 | 4–6 |
| 10–12 | 2047 | `$07` | 0–1 | 4–6 |

[Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data) · [`data_late`](group-data.asm#L175)
