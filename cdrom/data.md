# CD-ROM data reads and sector timing

A game can receive every byte it asked for and still spend much longer loading than it should. If the CPU takes too long to collect one sector, the drive may need [extra turns of the disc](https://github.com/drhelius/turbo-tests/wiki/CD-data#late-sectors) before it can deliver the next one. The tests check the contents and the time between sectors separately.

The CPU sends READ (`$08`) with a starting logical block address (LBA) and a sector count. Each data sector contains 2048 bytes. Reading `$1808` takes one byte and automatically acknowledges it. For example, a two-sector request starting at 65535 should deliver 4096 bytes. The numbers stored inside those bytes tell the program whether the drive actually advanced to 65536.

Group 6 uses RAM records 35–40. The `#` column identifies the first failed comparison in that test. If the drive rejects READ or the exchange cannot complete, the case can show BLOCKED. Check the command phases before interpreting sector counts.

## Identifying the data

Each numbered sector has eight 256-byte pages. Every page carries its own page number, the sector number and its bitwise inverse. That lets the program verify whole pages on short reads and use a quicker check when it needs to keep up with the disc.

### 1. CONTENTS

**Does a single-sector request return all eight pages in order?**

The program issues five separate reads across both data tracks. For each page it computes a 16-bit checksum (CRC-16, initial value `$FFFF`, polynomial `$1021`) over the first 254 bytes and compares it with the last two bytes, low byte first. It also checks the page number and the three-byte LBA. A valid page copied from a neighboring sector therefore fails.

GOT counts good pages. If the command delivered anything other than one sector, the program reports zero without counting pages. A low count confined to check 5 is worth investigating for a lost high address byte.

| # | LBA requested | Expected good pages |
|---|---|---|
| 1–3 | 4102, 5125, 13505 on track 2 | `$08` each |
| 4–5 | 64512 and 68607 on track 11 | `$08` each |

### 2. 16 BITS

**Does the sector address carry from `$00FFFF` to `$010000` within one READ?**

The program requests two sectors from 65535. It counts sectors received and sectors with the expected number and its inverse in both the first and last pages. It also checks that the last page is page 7. Both counts are 16-bit, so extra sectors cannot disappear when the low byte wraps.

If the first count is 2 and the second is 1, check whether the drive wrapped to sector zero. The same quick check of sector numbers is used throughout the remaining tests.

| # | Count | Expected |
|---|---|---|
| 1 | Sectors received | 2 |
| 2 | Correctly numbered sectors | 2 |

### 3. 256 SECTORS

**Does a zero in the one-byte length field request 256 sectors?**

The program sends length 0 at LBA `$FF80`. The range ends at `$1007F` and crosses the 16-bit boundary exactly halfway through. A literal zero-length transfer gives two zero counts if the command succeeds. A full transfer with only 128 correct sectors points to the address change halfway through.

| # | Count | Expected |
|---|---|---|
| 1 | Sectors received | 256 |
| 2 | Correctly numbered sectors | 256 |

## Measuring the time available to the CPU

The timer advances once per 1024 fast CPU cycles, about 0.143 ms. The program measures from the first data request of one sector to the first request of the next. At 75 sectors per second the expected interval is 13.33 ms, or about 93.2 units. This excludes the initial seek.

The tests count intervals of 91–95 units as normal and intervals of 512 units or more as late. Other intervals count toward neither total. The time the CPU spends reading the 2048 bytes of one sector is a separate measurement.

### 4. SECTOR TIME

**Can the drive sustain the normal rate on a sequential read?**

The program reads 17 sectors from LBA 4102 and compares the 16 intervals between them. The limits allow up to three irregular intervals because a physical drive may need another attempt. If only check 2 fails, the numbers arrived in order but too few sectors arrived on time.

| # | Count | Expected |
|---|---|---|
| 1 | Correctly numbered sectors | 17 |
| 2 | Intervals of 91–95 units out of 16 | 13–16 |

### 5. SLOW READ

**Can a transfer finish in less than 13.33 ms and still delay the next sector?**

The program reads nine sectors from LBA 4102 three times. The first loop takes about 10.6 ms per sector. The second takes about 12.9 ms. Both fit within one sector period, but the slower loop crosses the apparent [deadline](https://github.com/drhelius/turbo-tests/wiki/CD-data#transfer-deadline) around 12 ms after the first request. The program measures the duration of the second sector in each run to confirm the loop speeds.

In the last run the faster loop pauses for 15 units (about 2 ms) before byte 1 of the first sector only, counting from byte 0. The delay should affect the very next sector and then clear. If checks 2 and 6 pass but check 7 is low, check whether the drive simply waits for the CPU and then delivers the next sector without another turn of the disc.

| # | Run and measurement | Expected |
|---|---|---|
| 1 | Fast loop, correctly numbered sectors | 9 |
| 2 | Fast loop, units to read the second sector | 71–79 |
| 3–4 | Fast loop, late and normal intervals out of 8 | 0–1, 6–8 |
| 5–6 | Slow loop, correctly numbered sectors and units to read the second sector | 9, 87–93 |
| 7 | Slow loop, late intervals out of 8 | 7–8 |
| 8 | One pause, correctly numbered sectors | 9 |
| 9 | Late intervals between sectors 1 and 2 of this run | `$01` |
| 10–11 | Late and normal intervals among the remaining 7 | 0–1, 5–7 |

### 6. LATE BYTE

**Does the point where the CPU pauses matter if total transfer time stays the same?**

Four runs each read seven sectors from LBA 4102. The CPU adds the same 15-unit pause to the fast loop, about 2 ms on top of 10.6 ms. Within each run it pauses before the same byte of every sector. With a pause before byte 1 or 1540, the next sector usually arrives late. When only two bytes or one byte remain, the same pause has little effect.

A deadline applied to the very last byte would make all four runs late. Ignoring the deadline would make all four normal. These cases distinguish the two mistakes without assuming exactly which byte the drive monitors.

| # | Pause before byte, counting from 0 | Correctly numbered sectors | Late intervals out of 6 | Normal intervals out of 6 |
|---|---:|---|---|---|
| 1–3 | 1 | 7 | 5–6 | 0–1 |
| 4–6 | 1540 | 7 | 5–6 | 0–1 |
| 7–9 | 2046 | 7 | 0–1 | 4–6 |
| 10–12 | 2047 | 7 | 0–1 | 4–6 |

[Back to the CD-ROM tests](README.md)
