# CD-ROM audio playback and command timing

The CD drive can play an audio track while the CPU does other work. The CPU selects a start with `$D8` and supplies the last sector and [playback mode](https://github.com/drhelius/turbo-tests/wiki/CD-audio#end-modes) with `$D9`. The mode determines when the drive answers. For a two-second passage, mode 2 keeps the CPU waiting for status until the end. Mode 3 returns status almost immediately, with playback still to come.

The program uses a silent passage of track 5. It follows the pickup through position replies (`$DD`) and watches the bus to see when the drive needs the CPU. **POSITION** checks that the reported location advances at the right speed before later tests use it to predict when the passage will end.

Group 7 uses RAM records 41–47. One timer unit is 1024 fast CPU cycles, about 0.143 ms. One sector takes about 93.2 units at 75 sectors per second. A required position reply must complete successfully with ten bytes or the case stops.

A failed prerequisite can give BLOCKED, also when a required position command gets no answer in time. A timeout in a wait that belongs to the case gives TIME unless an earlier failure already determined the result.

## Following the pickup

The first cases compare the reported position, the timing of the reply and the movement of the pickup. A paused drive can still report a different sector on every query.

### 1. POSITION

**Does playback advance with elapsed time even when nobody asks for position?**

The program starts at logical block address (LBA) 24900 and waits about 0.4 seconds. The position reply gives the play state and fields from the disc’s Q channel. These identify the track and the section within it (index) and give both elapsed track time and absolute disc time in packed decimal.

Decode each pair of decimal digits, then convert each time to sectors by multiplying total seconds by 75 and adding the frame count. Subtract 150 from the absolute time to get the LBA. Subtract elapsed track sectors from that LBA to recover the start of track 5.

The program waits 20, 700 and 7000 units in turn before asking again. It divides the measured time between observations by 93.22 and rounds to the nearest sector. For example, 700 units give 7.51 sectors, rounded to 8. The actual change in LBA may differ by up to two sectors, with a minimum of zero. A drive that advances once per query will fall behind on the longer waits.

| # | Observation | Expected |
|---|---|---|
| 1–4 | State, first Q byte (control and frame type), track, index | `$00 $01 $05 $01` |
| 5 | Reported LBA minus elapsed track sectors | 24817 |
| 6–8 | Advance after waits of about 2.9 ms, 0.1 s and 1 s | Elapsed time in sectors ±2 for each interval |

### 2. END MODES

**Does the drive wait for the end of playback before requesting status, or only before releasing the bus?**

The program plays 75 and 150 sectors in mode 2, then 150 in mode 3, each from LBA 24900. It times both the first request and bus release from the last command byte of `$D9`. An early status followed by a delayed message might give the right release time while failing the first measurement.

At 93.22 units per sector the passages last about 6992 and 13983 units. Timing starts before playback, so the upper limits for the end of the passage also allow for the wait for the start sector. Mode 3 should return status and free the bus well before the audio ends.

The first request should be status. The program checks the byte before acknowledging it. If the phase is wrong or the bus is already free, check 2, 5 or 8 compares bits 3–7 of `$1800` with `$D8` (busy, request and status) and stops the test. A timeout in the remaining exchange gives TIME at check 3, 6 or 9 in RAM. The first failure takes precedence.

The remaining exchange must contain just that status and one message, both `$00`. Checks 15–23 count the phases and compare the last status and message, so a second status with an error cannot pass.

In mode 3 the program polls until playback ends. Check 10 includes the final wait of about 18 ms after the first reply reporting that playback has stopped. All times in the table are timer units.

| # | Run and observation | Expected |
|---|---|---|
| 1–3 | Mode 2, 75 sectors, first request time, status and final state | 6950–10500, `$00`, `$03` |
| 4–6 | Mode 2, 150 sectors, first request time, status and final state | 13940–17500, `$00`, `$03` |
| 7–8 | Mode 3, 150 sectors, first request time and status | 1–700, `$00` |
| 9 | State about 0.4 seconds later | `$00` playing |
| 10–11 | Time until polling detects the end and final state | 13940–18000, `$03` stopped |
| 12–14 | Bus release times for the three runs in order | 6950–10500, 13940–17500, 1–700 |
| 15–17 | First run, number of phases, last status and message | 2, `$00`, `$00` |
| 18–20 | Second run, the same | 2, `$00`, `$00` |
| 21–23 | Third run, the same | 2, `$00`, `$00` |

### 3. PAUSE

**Does the pickup keep reading a short stretch of the disc while it waits?**

The program asks `$D8` to wait at LBA 24900, lets the drive settle for about 0.4 seconds and requests 42 positions. The first establishes the state and starting position. For the next 40, it measures the distance to the target and counts changes in both directions. The last query checks the state again.

The disc keeps turning. The pickup [reads toward the target and jumps back](https://github.com/drhelius/turbo-tests/wiki/CD-audio#waiting-in-pause). A frozen position can stay in range but fails the movement checks. An isolated excursion is possible on a physical drive. These limits apply to this passage.

| # | Observation | Expected |
|---|---|---|
| 1 | Initial state | `$02` |
| 2–41 | 24900 minus each reported LBA, in sectors | 3–17 each |
| 42–43 | Forward changes, then backward changes | 10–40, 1–20 |
| 44 | Difference between nearest and farthest positions, in sectors | 5–14 |
| 45 | Largest backward jump, in sectors | 4–14 |
| 46 | Final state | `$02` |

## When another command takes the bus

Mode 2 leaves a status reply pending. The CPU can [select the drive again](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions#taking-the-bus) and send an unknown command (`$FF`). The drive rejects it with status `$02` and frees the bus after the message. The following cases change what the CPU does next and observe whether that old reply returns.

### 4. LATE STATUS

**Can the drive return the original status on an otherwise idle bus?**

The program starts 150 sectors from LBA 24900 in mode 2, waits about 0.4 seconds, takes the bus and completes a position query. The reply should show playback in progress. Subtracting the reported LBA from 25050 gives the expected number of sectors until the end.

Timing starts at the end of the position reply and stops when both BSY (busy) and REQ (request) are high. BSY alone is too early. The program divides elapsed units by 93.22 and rounds to the nearest sector before comparing with the remaining distance.

Check 4 keeps only the phase bits of `$1800` (mask `$38`), so status reads `$18`. With BSY and REQ included, the same request reads `$D8`, as in END MODES and CUT ANSWER.

No request within about 2.9 seconds gives TIME. If the first phase is not status, check 4 ends the case. Otherwise the drive should send status and a message, then leave the bus quiet.

| # | Observation | Expected |
|---|---|---|
| 1–2 | Position command status and playback state | `$00` each |
| 3 | Time to first request, converted to sectors | Remaining sectors ±3 |
| 4–7 | First phase, phase count, status and message | `$18 $02 $00 $00` |
| 8–9 | Bus activity over the next 0.2 seconds and final state | `$00`, `$03` |

### 5. CUT ANSWER

**What happens if the old status arrives halfway through a position reply?**

The program plays 150 sectors starting 50 sectors into track 5. After about 0.4 seconds it takes the bus with `$FF` in mode 2. In mode 3 the bus is already free. In both runs a position query tells the program how long to wait before sending a second one.

About eight sectors before the end the program asks again, acknowledges five bytes and leaves the sixth on the bus. That byte gives elapsed track seconds. About 192 sectors have passed since the track began, so the byte is `$02`. The program watches for a phase change for about 0.3 seconds.

In mode 2 the [phase changes to status](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions#with-a-data-byte-waiting) with the old byte still at `$1801`. Only after the CPU acknowledges that byte does the real status appear. Leaving the bus in the data phase fails check 3. Replacing the byte immediately fails check 4. Mode 3 has already delivered its status, so the position reply can finish undisturbed.

| # | Observation | Expected signals and byte, unless noted |
|---|---|---|
| 1–2 | Mode 2, sixth byte before the end | `$C8 $02` data |
| 3–4 | At the end, same byte in the new phase | `$D8 $02` status |
| 5–6 | After acknowledging the old byte | `$D8 $00` actual status |
| 7–8 | Final message | `$F8 $00` |
| 9 | BSY after the message | `$00` |
| 10–11 | Mode 3, sixth byte before the end | `$C8 $02` data |
| 12–13 | Same request after the end | `$C8 $02` data |
| 14–15 | Remaining data byte count including the held byte, then status | 5, `$00` |

### 6. NO STATUS

**Which commands cancel the pending mode 2 reply?**

The program twice starts 150 sectors at LBA 24900 and reselects the drive with `$FF`. In the first run it asks for position and then reads three numbered sectors from LBA 4102. In the second it issues the pause command `$DA`.

After each operation the program watches the free bus for two seconds, long enough to pass the original end. Activity in check 4 or 6 suggests the interrupted command still has a reply pending. The final state confirms that the pause took effect.

| # | Observation | Expected |
|---|---|---|
| 1 | Position command status after the first selection with `$FF` | `$00` |
| 2–3 | Sectors received and correctly numbered | 3 each |
| 4 | Bus activity for two seconds after READ | `$00` |
| 5 | Status of `$DA` in the second run | `$00` |
| 6–7 | Bus activity for two seconds after `$DA` and final state | `$00`, `$01` |

## Repeating a passage

Mode 1 signals each pass with a data byte. That gives the CPU a way to time the repeats and test whether acknowledging that byte controls playback.

### 7. REPEAT

**Does the next pass wait for the CPU to acknowledge the previous one?**

The program repeats 30 sectors from LBA 24900. At 93.22 units per sector each pass contains about 2797 units of audio (0.4 seconds). The first interval includes the wait for playback to start. Later intervals include the [silent gap](https://github.com/drhelius/turbo-tests/wiki/CD-audio#repeat) as the pickup returns to the start.

Near the end of each pass the drive requests a data transfer with byte `$00`. The CPU acknowledges the first request immediately and delays the second acknowledgment by 3150 units, about 0.45 seconds.

Check 8 near 2800 units suggests continuous playback without the return gap. Check 9 still measures from the second request, so a value above 7000 suggests the drive waited for the acknowledgment. A free bus, wrong phase or nonzero byte at the third request gives zero. A stalled request or acknowledgment gives TIME.

| # | Observation | Expected |
|---|---|---|
| 1–3 | First end, bus signals, byte at `$1801` and bits 5–6 of `$1803` | `$C8 $00 $40` |
| 4 | Units from the last byte of `$D9` to the first request | 2750–6500 |
| 5–7 | Second end, same signals, byte and flags | `$C8 $00 $40` |
| 8 | Units from the first request to the second | 3500–7000 |
| 9 | Units from the second request to the third, including the delay | 3500–7000 |

[Back to the CD-ROM tests](README.md)
