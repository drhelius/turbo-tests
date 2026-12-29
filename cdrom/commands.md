# CD-ROM commands and drive state

The CPU and drive [exchange one byte at a time](https://github.com/drhelius/turbo-tests/wiki/CD-bus#byte-handshake). The drive raises REQ (request) when a byte is ready, and the CPU answers with ACK (acknowledge). The phase bits at `$1800` tell the CPU whether it is sending a command or receiving data, status or a message. The drive holds BSY (busy) until it releases the bus.

A command can complete this exchange perfectly and still fail. When the program asks for track 12 on this 11-track disc, it expects a transaction result of `$00` for a complete exchange and a drive status of `$02` for a rejected request. The CPU can then [ask the drive why it refused](https://github.com/drhelius/turbo-tests/wiki/CD-bus#status-and-sense-data).

Group 5 uses RAM records 29–34. Match the first failed `#` to the checks in that test. If a later check needs a successful command or a complete reply and cannot get one, it can report BLOCKED. A rejected command is a normal comparison when the rejection itself is under test.

## From bus signals to directory entries

First check the order of the bytes. Then compare their contents with the track layout and see how the drive handles a missing track.

### 1. PHASES

**Does each command return the right number of bytes and release the bus?**

The CPU acknowledges every byte through bit 7 of `$1802`. To identify the [bus phase](https://github.com/drhelius/turbo-tests/wiki/CD-bus#bus-signals), the program keeps only bits 3–5 of `$1800` (mask `$38`). Data, status and message then read `$08`, `$18` and `$38`. Including BSY and REQ gives `$C8`, `$D8` and `$F8` for the same three requests.

The program counts consecutive data requests as one phase. Each status and message request counts separately. TEST UNIT READY needs only status and a final message. Directory, position and sector reads add a data phase before them.

Each row lists the checks in order. The last three are the status byte, message byte and remaining BSY and REQ bits. READ checks the high byte of its count first and later checks the full count, as the other commands do. A drive that never releases BSY after the message gives TIME at the first check of that command, number 1, 9, 18 or 27.

| # | Command and fields in comparison order | Expected |
|---|---|---|
| 1–8 | TEST UNIT READY (`$00`) — result, phase count, two phases, byte count, status, message, bus | `$00 $02 $18 $38`, 0, `$00 $00 $00` |
| 9–17 | Directory (`$DE` mode 0) — result, phase count, three phases, byte count, status, message, bus | `$00 $03 $08 $18 $38`, 4, `$00 $00 $00` |
| 18–26 | Position (`$DD`) — same fields as the directory | `$00 $03 $08 $18 $38`, 10, `$00 $00 $00` |
| 27–36 | READ (`$08`) at sector 4102 — high count byte, then the same fields | `$08`, `$00 $03 $08 $18 $38`, 2048, `$00 $00 $00` |

### 2. CONTENTS

**Does the directory describe this disc all the way to its end?**

The program asks `$DE` for the first and last track, the lead-out (the first sector past the disc), and the start and type of every track. Each reply contributes five checks, first the byte count and then the four bytes in order. A bad exchange, an error status or a count above 255 makes the count check show `$FF`.

Track numbers and times use binary-coded decimal, so `$11` means track eleven. A start is index 01. Its three time bytes give minutes, seconds and frames at 75 frames per second, including a 150-frame offset. Track 1 starts at sector zero and therefore reads 0 minutes, 2 seconds and 0 frames. The last byte is `$00` for audio or `$04` for data. A consistent two-second error suggests an offset problem.

| # | Request | Expected count and reply |
|---|---|---|
| 1–5 | Mode 0, track range | 4, `$01 $11 $00 $00` |
| 6–10 | Mode 1, lead-out | 4, `$15 $18 $58 $00` |
| 11–15 | Mode 2, track 1 | 4, `$00 $02 $00 $00` |
| 16–20 | Track 2 | 4, `$00 $49 $65 $04` |
| 21–25 | Track 3 | 4, `$03 $20 $65 $00` |
| 26–30 | Track 4 | 4, `$03 $32 $67 $00` |
| 31–35 | Track 5 | 4, `$05 $32 $67 $00` |
| 36–40 | Track 6 | 4, `$12 $12 $67 $00` |
| 41–45 | Track 7 | 4, `$12 $54 $67 $00` |
| 46–50 | Track 8 | 4, `$13 $36 $67 $00` |
| 51–55 | Track 9 | 4, `$13 $52 $67 $00` |
| 56–60 | Track 10 | 4, `$14 $04 $67 $00` |
| 61–65 | Track 11 | 4, `$14 $22 $12 $04` |

### 3. NO TRACK

**Does an invalid track request go straight to error status?**

The program asks `$DE` mode 2 for five invalid track bytes. None should produce data, even `$00` or `$AA`. A drive that treats one as a special directory entry can return a plausible position and still fail the status and full 16-bit byte count checks.

After each rejection, REQUEST SENSE (`$03`) fetches a ten-byte explanation. Counting from zero, byte 2 is the error category, or sense key, and byte 9 is the specific code. Here `$05` and `$21` identify an invalid address. A failed sense reply gives `$FF` for its length.

| # | Track byte and comparison | Expected |
|---|---|---|
| 1–4 | `$00`, result, status, data count, sense length | `$00 $02`, 0, `$0A` |
| 5–14 | Sense bytes | `$70 $00 $05 $00 $00 $00 $00 $02 $00 $21` |
| 15–18 | `$12`, same four checks | `$00 $02`, 0, `$0A` |
| 19–28 | Sense bytes | Same ten bytes as checks 5–14 |
| 29–32 | `$1A`, same four checks | `$00 $02`, 0, `$0A` |
| 33–42 | Sense bytes | Same ten bytes as checks 5–14 |
| 43–46 | `$99`, same four checks | `$00 $02`, 0, `$0A` |
| 47–56 | Sense bytes | Same ten bytes as checks 5–14 |
| 57–60 | `$AA`, same four checks | `$00 $02`, 0, `$0A` |
| 61–70 | Sense bytes | Same ten bytes as checks 5–14 |

## What survives a change of command?

The drive can wait near a chosen audio start, play toward an end sector, or pause during playback. These states affect which command it accepts next. The final test interrupts a seek to separate the movement of the pickup from the reply on the bus.

### 4. WRONG ORDER

**Can the drive distinguish waiting to start from pausing a passage already playing?**

The program positions the pickup with `$D8` in [pause mode](https://github.com/drhelius/turbo-tests/wiki/CD-audio#legal-command-order). A pause command (`$DA`) should fail here and leave the drive ready for `$D9` mode 3, which sets the end sector and starts playback. While playing, the drive accepts both a new end and a pause. The program tries them again after the pause and after a short passage ends, then tries a pause after reading a sector.

Every row starts with the transaction result and drive status. For a refusal the program also checks the sense key and code. `$05 $2C` identifies a command sent in the wrong sequence. Accepting every pause command fails check 2.

| # | State and command | Expected result, status and any sense bytes checked |
|---|---|---|
| 1–4 | Waiting after `$D8`, send `$DA` | `$00 $02 $05 $2C` |
| 5–6 | After that refusal, send `$D9` | `$00 $00` |
| 7–8 | Playing, send `$D9` again | `$00 $00` |
| 9–10 | Playing, send `$DA` | `$00 $00` |
| 11–14 | Paused by `$DA`, send `$DA` again | `$00 $02 $05 $2C` |
| 15–18 | Still paused, send `$D9` | `$00 $02 $05 $2C` |
| 19–22 | After playback ends, send `$DA` | `$00 $02 $05 $2C` |
| 23–26 | After playback ends, send `$D9` | `$00 $02 $05 $2C` |
| 27–30 | After READ, send `$DA` | `$00 $02 $05 $2C` |

### 5. STATES

**When does the drive report that playback has paused?**

The program reads the first byte of each ten-byte position reply (`$DD`) while moving through the states below. It queries immediately after `$DA` and again about 73 ms after the first reply finishes. The immediate reply still shows stopped. The later one identifies the pause.

A drive that reports `$01` as soon as it accepts `$DA` fails check 4. One that keeps reporting `$03` fails check 5. The two observations bound the change without prescribing the exact instant.

| # | When the program asks for position | Expected state |
|---|---|---|
| 1 | After READ | `$03` stopped |
| 2 | Waiting at the start selected by `$D8` | `$02` ready to play |
| 3 | During playback | `$00` playing |
| 4 | Immediately after `$DA` | `$03` stopped |
| 5 | About 73 ms after the previous reply | `$01` paused by `$DA` |
| 6 | After the passage ends | `$03` stopped |

### 6. NEW SELECTION

**If the CPU takes the bus during a seek, does the pickup still reach its destination?**

The program starts at logical block address (LBA) 24900 and sends `$D8` to wait at 29900, a seek of 5000 sectors. About 18 ms after its last command byte, BSY should be high with no request. The CPU selects the drive again, sends the unknown command `$FF` and asks for position while the pickup is moving.

The interrupted command loses its reply, but the [seek continues](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions#an-abandoned-movement). The program watches the free bus for about two seconds, then asks for position up to six times with about half a second between attempts.

A late reply can fail check 6. Check 7 allows about 2.6 more seconds of waiting plus the queries themselves. If the selection canceled the seek, the drive may never reach the expected pause state. Check 8 confirms that the pickup is waiting just short of the target.

| # | Observation | Expected |
|---|---|---|
| 1 | BSY and REQ during the seek | `$80` |
| 2–3 | New selection and `$FF`, result and status | `$00`, `$02` |
| 4–5 | `$DD` during the seek, status and state | `$00`, `$03` |
| 6 | Bus activity during the two-second watch | `$00` |
| 7 | Last state reported by `$DD` | `$02` |
| 8 | 29900 minus the reported LBA, in sectors | 1–20 |

[Back to the CD-ROM tests](README.md)
