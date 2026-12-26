# The CD-ROM unit

The CD-ROM unit adds a CD drive, a sound chip for compressed voices with its own memory, a small memory that keeps its data without power, and more work memory. It has no screen of its own: the video chips do not know if the program came from a disc or from a card.

This document describes the hardware that the program sees: the registers, the bus of the drive, the commands, the timing of the disc, the ADPCM chip, and the Arcade Card.

The words *high speed*, *CPU cycle* and *hardware page* are explained in [the system document](README.md), sections 4.2 and 7.1. The CPU and the video chips use the master clock of that document. The disc and the ADPCM have clocks of their own, so nothing puts them in step with the picture. A CPU cycle in this document is always one of high speed, 3 master clocks or 0.1397 µs.

The numbers describe a **Japanese PC Engine Duo**. The digital rules come from its chips. The times of the drive depend on its mechanism and on the disc, and each section says which ones can be different in another console.

**Contents**

1. [The parts](#1-the-parts)
2. [The registers](#2-the-registers)
3. [The bus of the drive](#3-the-bus-of-the-drive)
4. [The commands](#4-the-commands)
5. [The disc turns](#5-the-disc-turns)
6. [Reading data](#6-reading-data)
7. [Playing audio](#7-playing-audio)
8. [The subcode](#8-the-subcode)
9. [The ADPCM memory](#9-the-adpcm-memory)
10. [Playing ADPCM](#10-playing-adpcm)
11. [From the disc to the ADPCM memory](#11-from-the-disc-to-the-adpcm-memory)
12. [The backup memory](#12-the-backup-memory)
13. [The memory of the programs](#13-the-memory-of-the-programs)
14. [The Arcade Card](#14-the-arcade-card)
15. [Clock sheets](#15-clock-sheets)
16. [Unspecified behavior](#16-unspecified-behavior)

## 1. The parts

![Block diagram of the CD-ROM unit](images/cdrom-block.svg)

- The **drive** has a processor of its own. It moves the **pickup**, the part that reads the disc with a laser. The program does not control the motor or the pickup. It sends commands through a bus, and the drive answers when it can.
- The **interface** connects that bus to the CPU. It also joins the interrupts of all the parts into **IRQ2**, and gives the program some data that does not pass through the bus: the samples of the music, and the **subcode**, a small stream of information that the disc has beside the sound or the data, with the position.
- The **ADPCM** chip plays voices and effects from a memory of 64 KB. Each sample uses 4 bits, which describe the change from the sample before.
- The **backup memory** keeps 2 KB of saved games without power.
- The **work memory** contains the program that comes from the disc. The first units have 64 KB, and a Super CD-ROM unit has 256 KB.

A card in the slot of the console, the **System Card**, contains the routines that start the disc. In a Duo it is inside the console. Its routines are software and use the same registers as the programs, so this document does not describe them. A program can also use the drive and the ADPCM without them.

The **Arcade Card** is another card, with 2 MB more (section 14).

## 2. The registers

The registers are in the offsets `$1800–$180F` of the hardware page. The bit 7 of the pad port, `$1000`, is 0 if there is a CD-ROM unit.

| Offset | Read | Write |
|---|---|---|
| `$1800` | Signals of the bus | Any value: ask for the bus |
| `$1801` | Data of the bus | Data of the bus |
| `$1802` | Interrupt mask and ACK, the answer to a byte of the bus | Interrupt mask and ACK |
| `$1803` | Interrupt requests, and the channel of the last audio sample. It also closes the backup memory | Nothing known |
| `$1804` | Not known | Bit 1: reset of the drive |
| `$1805` | Audio sample, low byte | Any value: take a new sample |
| `$1806` | Audio sample, high byte | Nothing known |
| `$1807` | Subcode | Bit 7: open the backup memory |
| `$1808` | Data of the bus, with an automatic ACK | ADPCM address, low byte |
| `$1809` | Not known | ADPCM address, high byte |
| `$180A` | ADPCM memory | ADPCM memory |
| `$180B` | ADPCM transfer | ADPCM transfer |
| `$180C` | ADPCM state | Not known |
| `$180D` | Not known | ADPCM control |
| `$180E` | Not known | ADPCM speed |
| `$180F` | Not known | Volume fader, and a test mode of the ADPCM memory |

`$1810–$181F` are not copies of the first sixteen. They read `$FF`, except `$1818` and `$181A`, which have not been checked.

**The interrupts.** The bits 2 to 6 of `$1802` enable the requests of the same bits of `$1803`. With a 1, the request asks for IRQ2. This is the opposite of `$1402`, the mask of the CPU, where a 1 disables. `$1803` shows the requests even if they are disabled in `$1802`.

| Bit | In `$1802` | In `$1803` |
|---|---|---|
| 0 | Not known | Not known |
| 1 | Not known | Channel of the audio sample in `$1805` and `$1806`. It is not an interrupt |
| 2 | Enable | Half flag of the ADPCM (section 9.5) |
| 3 | Enable | End flag of the ADPCM (section 9.5) |
| 4 | Enable | There is a new byte of the subcode |
| 5 | Enable | The drive gives a byte of status or a message |
| 6 | Enable | The drive gives a byte of data |
| 7 | ACK, the signal of the bus | Not known |

The bits 2 to 6 of `$1802` read back as they were written. Several requests can be there at the same time, and IRQ2 stays active while any enabled one is there. A read of `$1803` does not remove the request of the subcode, and a read of `$1807` does. Section 9.5 explains when the two flags of the ADPCM change.

## 3. The bus of the drive

### 3.1 The signals

The drive uses a bus of the type SCSI, with one byte of data and a few signals. Five of them are in `$1800`:

| Bit | Name | Meaning |
|---|---|---|
| 7 | BSY | The bus is in use |
| 6 | REQ | The drive asks for a byte, or offers one |
| 5 | MSG | A message |
| 4 | CD | 1 for control: commands, status and messages. 0 for data |
| 3 | IO | 1 if the byte goes to the CPU, and 0 if it comes from it |

While the bus is in use, the bits 5, 4 and 3 give its **phase**. The program does not choose it. It reads the phase and does what the drive asks for.

| `$1800` | With REQ | Phase | The byte goes |
|---|---|---|---|
| `$00` | | Free | |
| `$80` | | Busy. The drive has the command and works | |
| `$90` | `$D0` | Command | To the drive |
| `$88` | `$C8` | Data in | To the CPU |
| `$98` | `$D8` | Status | To the CPU |
| `$B8` | `$F8` | Message | To the CPU |

### 3.2 One byte

Each byte has a handshake with two signals, REQ from the drive and ACK from the program:

1. The drive puts REQ. If the byte goes to the CPU, it is already in `$1801`.
2. The program reads or writes `$1801`, and puts ACK, the bit 7 of `$1802`.
3. The drive takes REQ away.
4. The program takes ACK away.
5. The drive prepares the next byte, or changes the phase.

For the data that go to the CPU, `$1808` does it all with one read. It gives the byte, puts ACK and takes it away. It is the fast way to read a sector, and also a trap: *any* read of `$1808` in a data phase, with REQ at 1 and ACK at 0, takes a byte.

A program that writes the bit 7 of `$1802` also writes the interrupt mask, because both are in the same register.

### 3.3 One command

![A command on the bus](images/cdrom-bus.svg)

The program writes `$81` to `$1801`, and then any value to `$1800`. This is the **selection**. Some milliseconds later the drive answers with the command phase, and the program sends 6 or 10 bytes. The first byte says how many.

The bus stays busy, `$80`, while the drive works. A normal command ends in this way: the data, if it has them, one byte of status, one byte of message, and the bus is free. The status is `$00` if the command was good and `$02` if not. The message is `$00`.

These are times of the Duo, for the parts that do not depend on the disc:

| From | To | Time |
|---|---|---:|
| Selection, disc ready | The drive puts BSY | 5.0–5.2 ms, or 9.6–9.9 ms |
| Selection, disc not ready | The drive puts BSY | 1.3–2.9 ms |
| The program puts ACK, in the status and the message | REQ goes away | 1–3 µs |
| Last byte of TEST UNIT READY | Status | 203–208 µs |
| Last byte of the data of a READ | Status | 710–1008 µs |
| End of the ACK of the status | Message | 53–66 µs |
| End of the ACK of the message | Free bus | 76–89 µs, once 278 µs |

A program must not depend on the exact values. It has to wait for the signals.

### 3.4 Reset

The bit 1 of `$1804` keeps the drive in reset while it is 1. After the reset the bus is free, and the drive can answer to a selection before the disc is ready. In that time TEST UNIT READY gives the status `$02`. In one start with a disc, it was ready after 6 seconds. In one start without a disc, the error changed from "not ready" to "no disc" after 14 seconds.

## 4. The commands

### 4.1 The list

| First byte | Bytes | Name | Function |
|---|---|---|---|
| `$00` | 6 | TEST UNIT READY | Says if the disc is ready |
| `$03` | 6 | REQUEST SENSE | Explains the last error |
| `$08` | 6 | READ | Reads sectors of data |
| `$D8` | 10 | Audio start | Goes to a position, and plays or waits there |
| `$D9` | 10 | Audio end | Sets the end of the audio, and what to do there |
| `$DA` | 10 | Audio pause | Stops the audio |
| `$DD` | 10 | Read position | Gives the state of the audio and the position in the disc |
| `$DE` | 10 | Read contents | Gives the tracks of the disc |

The first byte `$FF` ends with the status `$02`.

A **sector** is a piece of the disc that lasts 1/75 of a second. Sectors have two kinds of numbers. The **LBA** counts from 0, the start of the first track. The **absolute time** has minutes, seconds and frames, with 75 frames in a second, and starts 2 seconds earlier. So the LBA 0 is `00:02:00`, and the absolute time in frames is always the LBA plus 150. All the times of the commands are in BCD, so the second 23 is `$23`.

### 4.2 Errors

After a status `$02`, REQUEST SENSE says why. With `$0A` in the fifth byte of the command, the answer has ten bytes:

`03 00 00 00 0A 00` gives `70 00 KK 00 00 00 00 02 00 CC`

| Key KK | Code CC | Cause |
|---|---|---|
| `$00` | `$00` | There is no error |
| `$02` | `$04` | The drive is not ready |
| `$02` | `$0B` | There is no disc |
| `$05` | `$21` | A track that does not exist, in `$DE` |
| `$05` | `$2C` | The command is not possible in this state |

### 4.3 READ

| Byte | Contents |
|---|---|
| 0 | `$08` |
| 1 | Bits 0–4: LBA, bits 16–20 |
| 2 | LBA, bits 8–15 |
| 3 | LBA, bits 0–7 |
| 4 | Number of sectors. `$00` means 256 |
| 5 | `$00` |

Each sector gives 2048 bytes. A READ that starts at 65535 continues at 65536 in the normal way. Section 6 is about its times.

### 4.4 `$D8`, start of the audio

| Byte | Contents |
|---|---|
| 0 | `$D8` |
| 1 | `$00`: go there and wait in pause. `$01`: go there and play |
| 2–8 | Position |
| 9 | Kind of position: `$00`, `$40` or `$80` |

| Byte 9 | Position |
|---|---|
| `$00` | LBA, in the bytes 3 (high), 4 and 5 (low) |
| `$40` | Absolute time, BCD, in the bytes 2 (minutes), 3 (seconds) and 4 (frames) |
| `$80` | Track, BCD, in the byte 2 |

A track can have a part before its normal start, the **pregap**. It has the index 00, and the normal start has the index 01. `$D8` also plays the pregap, if the position is inside it.

### 4.5 `$D9`, end of the audio

The position has the same format as in `$D8`. The byte 1 is the mode:

| Mode | At the end | When does the status come? |
|---|---|---|
| `$00` | Silence at once. Not checked | |
| `$01` | It repeats from the start position | It does not come. See section 7.4 |
| `$02` | The audio stops | At the end of the audio |
| `$03` | The audio stops | 0.6–0.7 ms after the last byte of the command |

With the modes 1, 2 and 3, `$D9` also starts the sound if `$D8` left the drive in pause.

**The sector of the end is included** in the modes 2 and 3. From P to P + 74 the drive plays 75 sectors, exactly one second.

### 4.6 `$DA`, pause

`$DA` stops the audio. It is possible only while the audio plays. `$D9` with mode `$03` is possible while the audio plays and in the pause of `$D8`:

| State | `$DA` | `$D9`, mode `$03` |
|---|---|---|
| Playing | Good | Good |
| Pause of `$D8` | `$02` | Good |
| After `$DA` | `$02` | `$02` |
| After the end of the audio | `$02` | `$02` |
| After a READ | `$02` | Not known |

The errors have the key `$05` and the code `$2C`. A refused `$DA` in the pause of `$D8` does not end that pause, and a `$D9` after it works.

### 4.7 `$DD`, position

The answer has 10 bytes: the state, and nine bytes from the Q channel of the disc (section 8):

| Byte | Contents |
|---|---|
| 0 | State |
| 1 | Control and address |
| 2 | Track, BCD |
| 3 | Index |
| 4–6 | Time in the track: minutes, seconds, frames |
| 7–9 | Absolute time: minutes, seconds, frames |

| State | Meaning |
|---|---|
| `$00` | The audio is playing |
| `$01` | Stopped after `$DA` |
| `$02` | In the pause of `$D8` |
| `$03` | Stopped: after the end of the audio or after a READ. Also immediately after `$DA` |

After `$DA`, the state is `$03` for some tens of milliseconds and then `$01`. A `$DD` sent up to 10 ms after the end of `$DA` gives `$03`. After 40 ms it gives `$01`, and after 20 ms any of the two. The change does not need any `$DD` to happen.

The time in the track counts from the index 01, and continues through the indexes 02 and 03. In the pregap the track is already the next one, the index is `$00`, and the time goes down to the start of the track. The high half of the control byte has the flags of the track, and the low half is 1 for a position: `$01` in a normal audio track, `$11` in one with pre-emphasis, and `$41` in a normal data track.

While the audio plays, the position is the one of the sector that sounds. The first sample taken after the answer was 1.3 to 3.9 ms after the start of that sector.

In the pause of `$D8`, a `$DD` normally ends 5 to 9 ms after the end of the Q frame that has its position. A program that sends one `$DD` after another gets the consecutive sectors, without losing one. The answers are often about 13.9 ms apart and sometimes about 10.4 ms, so their mean follows the 13.33 ms of the sectors. When the pickup jumps back, the next answer takes longer (section 5.3).

Before the first track there is the **lead-in**, that has the contents of the disc in place of positions. There `$DD` can give the track `$00`, the number of a track in place of the index, and the start of that track in the last three bytes.

### 4.8 `$DE`, contents of the disc

The byte 1 selects the answer. The three of them have 4 bytes when the command is good:

| Byte 1 | Byte 2 | Answer |
|---|---|---|
| `$00` | | First track, last track, `$00`, `$00` |
| `$01` | | End of the disc: minutes, seconds, frames, `$00` |
| `$02` | Track, BCD | Start of the track: minutes, seconds, frames, and its type: `$00` audio, `$04` data |

The start of a track is the one of its index 01, in absolute time. The type of an audio track with pre-emphasis is also `$00`. A track that does not exist gives the status `$02` without data, with the key `$05` and the code `$21`. In a disc with 11 tracks it was the same for `$00`, `$12`, `$1A`, `$99` and `$AA`.

### 4.9 A command that is abandoned

A new selection can take the bus from a command that has not finished. Normally the bus becomes free 2 to 5 ms later, and then the drive asks for the new command. The old command can continue inside the drive:

| Abandoned command | What happens |
|---|---|
| READ, between two sectors | The drive does not ask for the new command. It goes to the status phase, with the status `$00`, and the message. After them the program can select again |
| `$D8` with pause | The pickup continues its movement and reaches the pause, if no other movement replaces it. No status of the old command was seen in the next two seconds |
| `$D9`, mode 1 | If it loses the bus in the silence between two passes, the next pass plays complete, and then the audio stops |
| `$D9`, mode 2 | The audio continues, and **the drive still gives the status and the message at the end of the audio** |

During the movement of an abandoned `$D8`, a `$DD` works. It takes 55 to 106 ms, and gives the state `$03` and a position on the way. A READ replaces the movement.

The status of the mode 2 depends on what the bus is doing at the end of the audio:

- **The bus is free.** The drive asks for the status and the message, without any command.
- **A `$DD` has sent its command, and its first byte has not come yet.** It gives no data, only the status `$00` and the message.
- **A `$DD` has a byte that waits for the CPU.** The phase changes from data to status with the request on. The first request still has the byte of the answer. After its ACK there is another request of status, with `$00`, and then the message. The rest of the answer never comes.

A READ or a `$DA` cancels this pending status. A `$DD` does not. With the mode 3 there is no second status, so nothing of this happens.

## 5. The disc turns

### 5.1 One spiral

A CD has one spiral of a few kilometers, from the inside to the outside. The tracks with numbers are parts of it. The drive reads it at a constant speed of 75 sectors per second, so a sector always takes **13.333 ms**, 95454.5 CPU cycles.

But the circles are longer on the outside. To keep the speed, the disc turns more slowly there, and more sectors fit in one turn. Almost all the times of the drive depend on this:

- r₀ = 25 mm is the radius in the absolute time `00:00:00`.
- p is the distance between two turns of the spiral, 1.5 µm.
- v is the speed of the surface, 1.2115 m/s.

For the sector s, counted as LBA:

```
r(s) = sqrt(r₀² + (s + 150) · v · p / (75 · π))
turn = 2 · π · r(s) / v
sectors in a turn = 75 · turn
```

| LBA | One turn | Sectors in a turn |
|---:|---:|---:|
| 0 | 129.8 ms | 9.7 |
| 4102 | 133.0 ms | 10.0 |
| 20000 | 144.9 ms | 10.9 |
| 100000 | 193.9 ms | 14.5 |
| 200000 | 241.5 ms | 18.1 |
| 300000 | 281.2 ms | 21.1 |

All the lengths of the formula are in meters. The speed and the distance are the ones of one recorded disc, and the standard of the CD permits other values.

### 5.2 The angle decides

The data of a sector can be read only when the sector passes under the pickup. The drive can move the pickup faster or slower, but then it has to wait until the disc brings the sector. So the time of a command has two parts:

1. The **movement**, that depends on the mechanism.
2. The **wait** for the sector, from 0 to one complete turn, that depends only on the angle of the disc.

The sum is not random. If two commands with a short movement go to the same sector, their ends are nearly at a whole number of turns from each other. A program that waits 5 ms more before a command does not get its data 5 ms later. It can get them in the same moment, or a complete turn later.

![The disc decides the moment](images/cdrom-turn.svg)

This is the reason for an effect that programs with voices and pictures can suffer. A small change of the time of one command, in the limit, can cost a complete turn, from 130 to 290 ms.

While the drive follows the spiral, the position of the pickup goes up by 75 sectors each second. In a short movement the disc keeps its angle: the pickup crosses a whole number of turns of the spiral, and lands in the place that is then under it.

This model is good for the short movements and for the waits. The long ones do not keep the angle so well (section 5.4).

### 5.3 Waiting in a place

In a pause the disc does not stop. The pickup follows the spiral and jumps back one turn again and again. In the pause of `$D8`, the last position before the jump is normally 5 sectors before the target, also in the first pass after a movement. The first position after the jump depends on the place, because the outer turns have more sectors:

| LBA | Sectors that repeat | Time of the jump, about |
|---|---|---|
| 19797 | −14 to −5 | 24.7 ms |
| 24900 | −14 to −5 | 28.3 ms |
| 30000 | −15 to −5 | 18.5 ms |
| 36000 | −15 to −5 | 22.6 ms |
| 44900 | −15 to −5 | 28.4 ms |

A `$DD` in the pause gives them in order. At LBA 19797 they are −6, −5, −14, −13, and so on. The time of the jump is the time of one turn less the time of the sectors between both positions. For example, at LBA 19797 a turn has 10.86 sectors, or 144.7 ms, and from −14 to −5 there are 9 sectors, or 120 ms. The difference is 24.7 ms.

Sometimes a jump goes to another turn, some sectors before or after, and the pickup needs more jumps to come back. This can happen in the first pass or in a later one, and it does not follow a pattern.

After the end of the audio and after `$DA` it does the same in the last place.

### 5.4 Movements

The time of a movement depends on the mechanism, its age and the disc. These are observations of one drive, from the last byte of `$D8` to its status. They show the size of the times and how much they change, and they are not constants:

| Distance in sectors | Time |
|---:|---:|
| 30 | 74–190 ms |
| 300 | 124–315 ms |
| 1200 | 468–1481 ms |
| 2500 | 1038–1473 ms |
| 5000 | 440–1559 ms |
| 10000 | 578–1109 ms |
| 20000 | 477–1043 ms |

The table is not ordered: 2500 sectors can need more time than 10000. The drive has two ways to move, and the limit between them is about **300 turns** of the spiral, not a number of sectors.

Below it, the positions that the drive reads in the subcode show a chain of steps, until it is a little before the target. Each step can have one or more jumps of the pickup, and crosses only a part of what is left:

- The first step from a pause is different. With about 110 turns to cross, it needed about 180 ms and crossed from 32 to 74 turns.
- The next ones, with 80 turns or more left, usually cross from 17% to 31% of the distance, in about 160 ms.
- Near the target the pickup can jump in the two directions.

Above it, the drive uses a faster movement first, and then the steps. The first good position after the fast movement can be farther from the target than the start.

In the short movements, the times agree best with a disc that already turns at the speed of the target. In the long ones, the first steps do not follow this rule, and the errors of a movement to the outside and of its return do not cancel. How the speed changes is not known.

## 6. Reading data

### 6.1 The first sector

After the last byte of the command the bus is busy, `$80`, while the pickup moves. When the drive is a little before the target, the phase changes to data in, `$88`, still without REQ. `$1801` can then have an old byte, like the seconds of the last `$DD`. The first request comes a whole number of sectors later, less 3.75 ms. In the cases seen there were 10 to 15 sectors, so from 130 to 196 ms.

At the first request the pickup is already about **two sectors after the start** of the requested sector. The time to read the sector and to correct its errors can explain this delay.

### 6.2 The next ones

The drive continues to read while the program takes the bytes, so the first requests of consecutive sectors are 13.333 ms apart. If the program is fast it waits for each sector. A loop of 41 CPU cycles for each byte needs 11.7 ms for a sector, so it ends 1.6 ms before the next sector, but only about 0.3 ms before the deadline of section 6.3.

### 6.3 A late sector

What if the program is slow? The disc does not wait. If the program takes too long with a sector, the drive misses the next one, and has to look for it again:

- The **deadline** is about **12.0 ms** after the first request of the sector. With a loop of 41 CPU cycles for each byte the next sector was always in time. With 42 it was always late.
- The place of the delay is important. A pause of 1.96 ms before the byte 1540 made the next sector late. The same pause before the byte 2046 or 2047, the last two, did not, even with the last byte taken 13.1 ms after the first request. If the drive looks at a fixed place of the transfer, it is when there are between 2 and 507 bytes left.
- The late sector normally comes **two complete turns** later. Three and four turns are also possible. At the LBA 4102, with two turns, the two sectors are 279.2 ms apart, and not 13.3 ms.
- Delays of 2, 8.6 and 15.7 ms could all cost the same two turns.
- No data is lost. After a sector that the program takes in time, the next one comes 13.333 ms later again.

![A late sector](images/cdrom-late.svg)

For example, a program reads 32 sectors near the LBA 4102 with a loop that needs 12.5 ms for each one. If it misses the next sector each time, and each miss costs two turns, the READ needs 8.2 seconds more. The interrupts count too: a handler that takes 1 ms in every frame can move a loop from one side of the deadline to the other.

### 6.4 A new command during a READ

A selection between two sectors of a READ ends it. See section 4.9.

## 7. Playing audio

### 7.1 The start

The audio starts when the sector passes under the pickup. There is no constant delay between the command and the sound. In the same place, it was normally between 23 and 208 ms after the last byte of `$D9`, and twice about 480 ms. But the starts themselves are normally at whole turns from each other.

A program that needs an exact moment sends `$D8` with pause first, and `$D9` later. The drive then waits before the target (section 5.3), and `$D9` opens the sound the next time that the start of the sector passes. The last byte of `$D9` must arrive some sectors before. The limit was about 65 ms before the sector, almost 5 sectors, and with `$D9` later than that the sound waits one more turn, or more. This limit is not a constant. With 50 to 66 ms, some starts were in time and others were not. For example, a `$D9` that ended 57 ms before the sector was in time, and another one that ended 60 ms before it was late.

Normally the first sample is about 1 ms before the start of the requested sector in the image of the disc. Sometimes the sound opens one or more complete sectors late. Then it starts with the music of the sector that passes at that moment. A late start does not move the next ones, because the disc keeps its angle.

`$D8` with pause stops the audio that was playing 1.4 to 1.9 ms after its last byte, and once 2.9 ms. A READ does it after 1.1 to 1.6 ms.

### 7.2 The status of `$D8`

With pause, the status comes when the drive reads a good position from about 14 to 6 sectors before the target, normally 17 to 20 ms after that position. In the outer part of the disc it can be 15 sectors before. If the pickup is already in one of these positions it needs only 9 to 22 ms. If it is in another part of the turn, it needs more, even if the target is the same as before.

### 7.3 The end

The sector of the end is played complete. With mode 2 the status comes at the end of the last sector, with an error of some tenths of a millisecond. After the end, `$DD` gives the state `$03`. At once the position is 8 sectors before the end, and later the pickup repeats the ones from 13 to 4 sectors before it.

### 7.4 The repetition

With mode 1 the audio repeats, but it is not continuous. After the last sector the pickup has to go back, and the next pass starts when the first sector passes again. So the time between two passes is a whole number of turns, with silence at the end:

| Length | From one start to the next |
|---:|---|
| 30 sectors, 400 ms | 5 turns |
| 76 sectors, 1013 ms | 9 turns |
| 120 sectors, 1600 ms | 13 turns |

These are for a turn of about 145 ms. In another place, with a turn of 141.3 ms, one pass of 30 sectors needed only 4 turns. The silence was 163 to 321 ms.

At the end of each pass the bus changes to the data phase, `$C8`, with a request, the byte `$00`, and the bit 6 of `$1803`. It can come 2 to 5 ms before the last sample. The program can take the byte or not. The audio repeats in the same way, and there is a new request at the next end. Without an ACK, the request can also go away for a moment and come back.

### 7.5 The samples

`$1805` and `$1806` let the program read the music, for example to draw its level. A write to `$1805` asks for a sample. The next edge of a clock of 88.2 kHz, two times the sample rate of the disc, takes the value and its channel, the bit 1 of `$1803`: 1 for the left one and 0 for the right one. They change together, and stay there until the next write.

That clock has a period of 81.2 CPU cycles, and each half of it is one channel. So after the write the program has to wait up to **44 CPU cycles** for the new value. Before that it can read the old one or the new one. The channel depends on the moment of the write, so a program has to look at the bit in each sample.

The values are not the samples of the disc. They agree with the output of a digital filter that doubles the sample rate, with a gain of about 0.90.

## 8. The subcode

Each sector has 98 bytes of **subcode** beside its data or audio. They pass at 7350 bytes per second, one every **136.05 µs**, 974 CPU cycles. `$1807` gives them:

1. A new byte arrives, and the bit 4 of `$1803` is 1. It asks for IRQ2 if it is enabled.
2. The program reads `$1807`. This gives the byte and clears the bit.
3. If the program reads again before the next byte, it gets the same value.

If the program does not read, the next byte replaces the old one.

The first two bytes of each group of 98 are a mark, and read as `$1F` and `$FD`. The other 96 have eight channels, one in each bit. The bit 6 is the **Q channel**. Its 96 bits, from the first one, high bit first, make 12 bytes:

| Byte | Contents in a normal position |
|---|---|
| 0 | Control in the high half, and the kind of data in the low half: 1 for a position |
| 1 | Track |
| 2 | Index |
| 3–5 | Time in the track |
| 6 | `$00` |
| 7–9 | Absolute time |
| 10–11 | CRC, a number calculated from the other ten to find errors. Inverted, polynomial `$1021`, from zero |

The two marks do not say that the bytes after them are good. Only the CRC says it, and only for the Q channel.

Some frames do not have a position. They have 2 or 3 in the low half of the first byte, for the catalog number of the disc and the code of the recording.

The bytes continue to come at the same mean rate while the pickup moves. The marks can come at irregular distances, and many groups are not good. The good ones that have a position give the place of the pickup on its way.

## 9. The ADPCM memory

### 9.1 The slots

The ADPCM has a memory of 64 KB. Its chips have 4 bits, so each byte is made of **two halves**, the high one first. Many of the details of this section come from that.

The accesses to the memory are done in **slots**. The slots come from the clock of the ADPCM, that is not the one of the CPU. It has a resonator of its own, and its frequency is not exact. A slot is about **12.4 CPU cycles** in the Duo, and there are exactly 18 in the shortest period of the samples.

The slots are always running, with the ADPCM stopped or playing. The CPU does not wait: an access of the program finishes in the next slots, some cycles after its instruction.

### 9.2 The registers

| Offset | Contents |
|---|---|
| `$1808`, `$1809` | Address, 16 bits. The control register decides when the pointers and the length use it |
| `$180A` | A write puts a byte in the memory. A read gives the byte of the *last* read, and starts the next one |
| `$180C` | State, below |
| `$180D` | Control, below |

| Bit | `$180C` |
|---|---|
| 0 | The end. The same as the bit 3 of `$1803` |
| 2 | A write is pending |
| 3 | The ADPCM is playing |
| 7 | A read is pending |

| Bit | `$180D` |
|---|---|
| 0 | Holds the write pointer |
| 1 | Selects the address for the write pointer (section 9.4) |
| 2 | Holds the read pointer |
| 3 | Selects the address for the read pointer (section 9.4) |
| 4 | The length takes the address |
| 5 | Play |
| 6 | Stop at the end |
| 7 | Reset |

There are two pointers, one for the writes and one for the reads. Both count halves of a byte, so they have 17 bits. The playback uses the read one.

### 9.3 Reading and writing

**Writing.** The program writes to `$180A`, and the bit 2 of `$180C` is 1 until the byte is in the memory. That takes 8 to 21 CPU cycles. The program must wait for it, or leave enough time between two writes. A write during another one can be lost, or the one before it can. On a real console it can also **block the writes until the power is turned off**: the bit 2 stays at 1, the resets of the ADPCM and of the drive do not free it, and in that state each write to `$180B` takes only one byte from the drive.

**Reading.** The program reads `$180A` and gets the byte that the last read left there. This read starts another one. The bit 7 of `$180C` is 1 for 16 to 30 CPU cycles. Then the new byte is in `$180A`. So, if the program waits long enough between two reads, each one gives the byte of the access before. The high half of the new byte arrives one slot before the low one. A read that comes too soon can give the old byte, the new high half with the old low half, or even the complete new byte, and be **lost**: it does not start another read. The clock sheet of section 15 has these times.

### 9.4 The pointers

The pointers change **after each half**, and also when the program changes some bits of `$180D`. After each half of a read:

| Bit 2 | Bit 3 | After each half, the read pointer |
|---|---|---|
| 0 | 0 | Advances one half |
| 0 | 1 | Takes the address, high half |
| 1 | Any | Stays |

There is one more event. When the bit 2 changes from 1 to 0, the pointer takes the address if the bit 3 *was* 1. Then it advances one half if the bit 3 *is now* 0.

The writes are the same with the bits 0 and 1, but the event is different. When the bit 0 changes from 1 to 0, the pointer takes the address if the bit 1 *is now* 1, and advances one half if it is 0.

![The pointers of the ADPCM](images/cdrom-pointer.svg)

**The normal way to read.** With `$180D` at `$00`, a program writes the address to `$1808` and `$1809`, and then `$08` to `$180D`. It reads `$180A` once, waits for the end of the read, and writes `$00` to `$180D`. This first read is necessary, because the pointer takes the address only after a half. Its high half still comes from the old place, and its low half is the high half of the first byte. After each half the pointer takes the address, so it ends at the start of the first byte. The first two reads give bytes that the program must ignore:

| Read | `$180D` | It gives | It loads |
|---|---|---|---|
| 1 | `$08` | An old byte | Half of the old place, and the high half of the first byte |
| 2 | `$00` | That mixed byte | The first byte |
| 3 | `$00` | The first byte | The second byte |

For example, with `$A5` as the first byte and zeros in the old place, the second read gives `$0A`.

A change of only the bit 3, with the bit 2 at 0 and without an access, does nothing.

With an odd number of halves the pointer is in the middle of a byte. A change of `$180D` or of the address between the two halves of an access can give a byte with halves from two places.

**The test mode.** With the bit 7 of `$180F` at 1 the pointers advance in another way. For each half, each of the four hexadecimal digits of the address adds one, without a carry to the next. The high and the low halves continue in turns. From `$0000`, the halves come from the high half of `$0000`, the low half of `$1111`, the high half of `$2222`, and so on. From `$0001` they come from `$0001`, `$1112`, `$2223`, until `$FFF0`.

### 9.5 The length and its flags

The **length** says how much is left. It is not only for the playback. A normal read of the CPU takes one byte off, and a write, from the CPU or from the disc, adds one byte.

It works like a counter of halves with 18 bits, that wraps at `$40000`. For each half that is read, written or played, the chip does these steps in order:

1. The **half flag**, the bit 2 of `$1803`, becomes 1 if the count is less than `$10000`, that is 32768 bytes. If not, it becomes 0.
2. If the count is 0, the **end flag** becomes 1.
3. A write adds 1 to the count. A read or the playback takes 1 off, if the end flag was 0 before the step 2.

While the bit 4 of `$180D` is 1, the count is always two times the address. The step 1 works, and the steps 2 and 3 do not. When the program loads a length, the end flag becomes 0. The half flag does not change until the next half.

A reset, the bit 7 of `$180D`, puts the two flags at 0. The values of the pointers and the length after it are not known.

Some results of these rules:

| Length loaded before | Action | Half flag | End flag |
|---|---|---|---|
| `$0000` | One read | 1, and then 0 | 1 |
| `$0000` | One write | 1 | 1 |
| `$0001` | One read | 1 | 0 |
| `$8000` | One read | 1 | 0 |
| `$8002` | The third read | 1 | 0 |
| `$7FFF` | One write | 1 | 0 |
| `$8000` | One write | 0 | 0 |

The first row needs an explanation. In the first half the count is 0, so both flags go to 1. The end flag was 0 before, so the count goes down to `$3FFFF`. In the second half the count is not less than `$10000`, and the half flag goes to 0.

## 10. Playing ADPCM

### 10.1 The speed

`$180E` has the speed R, from 0 to 15. Each sample is one half of a byte, and it takes

```
18 · (16 − R) slots
```

The fastest speed, R = 15, is near 32 kHz, and the others are 32 / (16 − R) kHz. As the clock is a resonator, its exact frequency can be different in each console, and a program cannot be exactly synchronized with it.

This clock always runs. A start, a stop, a reset or a new length does not move its periods. A new speed in the middle of a period changes the speed of the rest of it, and the part that was already done counts.

### 10.2 Start and end

At the start of each period the chip looks at `$180D`. It **runs** if the bit 5 is 1, except when the bit 6 and the end flag are both 1.

- The first period that runs takes nothing from the memory. It turns on the bit 3 of `$180C`.
- Each one after it takes one half, and does the three steps of section 9.5.
- A period that does not run takes nothing. The next one that runs is a first one again.
- When two periods in a row do not run, the bit 3 of `$180C` goes to 0 half a period after the start of the second one.

For a length of N bytes that starts with the ADPCM stopped, the end flag comes 2N + 1 periods after the bit 3 of `$180C` goes to 1. With the bit 6 of `$180D` at 1, the bit 3 of `$180C` goes to 0 two periods and a half later.

With the bit 6 at 0 the playback does not stop. The end flag is 1, the half flag goes to 0 one period later, and the chip continues with the next bytes of the memory until the program stops it.

**Example.** A length of 2 bytes, with `$60` in `$180D`. In periods after the bit 3 of `$180C` goes on: the halves are taken at 1, 2, 3 and 4, and the count goes from 4 to 0. At 5 the chip takes one half more. The count is 0, so the end flag goes to 1, and the pointer advances again. The periods 6 and 7 do not run, and at 7.5 the bit 3 of `$180C` goes to 0.

### 10.3 Changes during the playback

- A write to `$180A`, or a byte from the disc, adds to the length. A program can play a voice that is longer than the memory if it writes in time.
- A new length replaces what is left. With 0, the end comes in the next period.
- If the bit 6 goes to 1 after the end flag, the playback stops too.
- A new address does not move the playback until the read pointer takes it.
- With the bit 4 of `$180D` at 1 the playback works and the length does not go down.
- The byte that is ready for the CPU in `$180A` does not change with the playback.

### 10.4 The fader

`$180F` reduces the volume of the music or of the ADPCM slowly, without work for the CPU. Its bit 3 turns it on, the bit 1 selects the ADPCM and not the music, and the bit 2 the shorter of its two times. The times have not been measured for this document.

## 11. From the disc to the ADPCM memory

A voice can go from the drive to the ADPCM memory without passing through the CPU. `$180B` controls this transfer:

| Value | Function |
|---|---|
| `$01` | Transfer until the end of the sector, and turn off this bit |
| `$02` | Transfer also the next sectors |

With one of them, each byte of a READ goes to the ADPCM memory, with the write pointer and the length of section 9, and the handshake is automatic. Each byte needs **two slots**, one for each half, about 25 CPU cycles. So a sector of 2048 bytes takes about 7.1 ms, well before the deadline of section 6.3. It can work while the ADPCM plays.

With `$01`, the transfer turns off 163 to 189 CPU cycles after the last byte of the sector. So the program has to write it again for each sector, and it must do it when the next request is there. If it does it too early, between two sectors, the bit turns off again, in 0.14 ms or less, and the next sector stays for the CPU.

With `$02` it continues with the next sectors, and it is still on when the drive gives the status. The program turns it off.

## 12. The backup memory

The backup memory has 2 KB, in the first quarter of the bank `$F7`. The other three quarters are not copies of it. The addresses checked there read `$FF` at low speed. A read of `$1807` gives the subcode, and not the state of this memory.

The bit 7 of a write to `$1807` opens it if it is 1 and closes it if it is 0. No sequence is necessary, and the other bits do not matter. **A read of `$1803` closes it.** This includes a read in an interrupt handler.

When it is closed, the writes do nothing. The reads at low speed give `$FF`. At high speed a normal read gives the high byte of the address, or of the pointer, before the CPU adds the index. For example, `LDA $5FFF,X` with X = 1 reads `$6000` and gives `$5F`. A block transfer gives other values.

It works at high speed for reads and writes. Programs often select the low speed to use it, but the memory does not need it.

## 13. The memory of the programs

| Banks | Contents |
|---|---|
| `$00–$1F` | The System Card |
| `$40–$43` | The ports of an Arcade Card |
| `$68–$7F` | 192 KB of a Super CD-ROM |
| `$80–$87` | 64 KB of the first CD-ROM unit |
| `$F7` | The backup memory |
| `$F8` | The work memory of the console |

A Super CD-ROM gives `$00 $AA $55 $03` in `$18C0–$18C3`, and programs use these bytes to recognize it. In a Duo, `$18C0–$18C7` gives `$00 $AA $55 $03 $FF $FF $FF $FF` even if nothing was written there before. When a program of a disc is running, writes of `$00`, `$AA`, `$55` and `$FF` to `$18C0`, and of `$00` to `$18C1`, do not turn the memory off or change these values.

The 32 banks from `$68` to `$87` are 32 different ones, with the same speed as the work memory of the console, without waits. They are not empty when the program starts, and the program must not expect zeros.

With an Arcade Card Duo, no copies of the System Card were found in the banks `$20–$3F` and `$44–$67`. The addresses checked there and in `$88–$F6` give `$FF`.

## 14. The Arcade Card

### 14.1 The ports

The Arcade Card has 2 MB. They are not in the banks of the CPU. The program uses them through four equal **ports**. Each port has a **base**, the start address, an **offset** that can be added to it to find the byte, and an **increment** that changes one of the two after each access. The byte appears in its data register:

| Port | Registers | Data also in the bank |
|---|---|---|
| 0 | `$1A00–$1A0F` | `$40` |
| 1 | `$1A10–$1A1F` | `$41` |
| 2 | `$1A20–$1A2F` | `$42` |
| 3 | `$1A30–$1A3F` | `$43` |

The four ports use the same 2 MB. All the addresses of the bank of a port give its data, so a block transfer can use them.

There are no copies of the registers in the addresses checked: `$1A42`, `$1A72`, `$1A82`, `$1AC2`, `$1AD2`, `$1B02` and `$1E02`. They read `$FF`, and the writes to them did not change the low byte of any base.

| Offset | Contents |
|---|---|
| 0, 1 | Data, the same in both |
| 2, 3, 4 | Base, 24 bits, low byte first |
| 5, 6 | Offset, 16 bits |
| 7, 8 | Increment, 16 bits |
| 9 | Control. The bit 7 reads as 0 |
| 10 | A write adds the offset to the base, if the control says so |
| 11–15 | Nothing, `$FF` |

| Bit | Control |
|---|---|
| 0 | Add the increment after each access to the data |
| 1 | The address is the base plus the offset. With 0 it is only the base |
| 2 | The increment has a sign when it goes to the base |
| 3 | The offset has a sign |
| 4 | The increment goes to the base. With 0 it goes to the offset |
| 5–6 | What adds the offset to the base: 0 nothing, 1 a write to the register 5, 2 a write to the register 6, 3 a write to the register 10 |

The address has 21 bits and wraps at 2 MB. The base wraps at 24 bits and the offset at 16.

A few details that are easy to miss:

- The bits 1 and 4 are independent. With the increment on, the offset advances with the bit 4 at 0, even if the bit 1 says that the address does not use it.
- With the bit 2, an increment of `$FFFF` takes one off the base. Without it, it adds 65535. For the offset there is no difference, because it has only 16 bits.
- An access to the data does not copy its address to the base. It changes the base only with the increment.
- The sign of the offset is evaluated in each access, for the address and for the add to the base. With the base `$000010` and the offset `$8000` with sign, the port uses the address `$1F8010`.
- The add of the bits 5 and 6 happens with every write to the selected register, even if the value does not change. With the registers 5 and 6 it uses the new value of the byte written, and the old value of the other one. With the register 10 it uses the offset as it is.

### 14.2 The shifter

`$1AE0–$1AE3` have a number of 32 bits, low byte first. A write to one of them changes its byte at once. A write to `$1AE4` shifts the number, and a write to `$1AE5` rotates it. Only the low 4 bits of the value count:

| Value | Action |
|---|---|
| 0 | Nothing |
| 1–7 | 1 to 7 bits to the left |
| 8–15 | 8 to 1 bits to the right |

The shift to the right puts zeros at the left. The result is ready at once, and `$1AE4` and `$1AE5` read back the 4 bits of their own last value.

`$1AFC–$1AFF` read `$00 $00 $10 $51`, the identification of the card.

### 14.3 Time

The accesses to the card take the same time as the ones to the work memory, at both speeds. But there is a limit between a read and a write.

At high speed, if an instruction reads the data of a port and writes to the data of a port 2 CPU cycles later, **the write is lost**. The byte does not go to the memory, and only the read advances its port. This happens with `INC`, `DEC`, `ASL`, `TSB`, `TRB`, and with a `TII` from the card to itself, also from the port 0 to the port 1.

At low speed `INC` and `TII` do the two accesses. If the increment is on, the write of the same port goes to the next address. At high speed, `LDA` and then `STA` have 5 cycles between the accesses, and both work.

A write to a **register** of the port is not lost, even 2 cycles after a read of its data. For example, a `TII` of one byte from `$1A00` to `$1A07` changes the increment, and the base advances with the old one.

A block transfer between a port and the work memory or the video chips advances the port once for each byte. The addresses of the source and the destination after the last byte do not advance it. An indexed read that crosses from `$7FFF` to `$8000` does not make an extra advance either.

## 15. Clock sheets

| Event | Time | CPU cycles |
|---|---:|---:|
| One sector of data or audio | 13.333 ms | 95454.5 |
| One byte of subcode | 136.05 µs | 974.0 |
| One channel of an audio sample in `$1805` | 5.67 µs | 40.6 |
| New sample after a write to `$1805` | Up to 6.1 µs | 44 |
| Deadline of a sector, from its first request | About 12.0 ms | About 86000 |
| One turn of the disc, from the inside to 72 minutes | 129.8–290 ms | |

| ADPCM | Slots |
|---|---:|
| One slot | About 12.4 CPU cycles |
| One sample with the speed R | 18 · (16 − R) |
| One byte from the disc | 2 |

The next times are from an access of the CPU to its effect. They are the shortest ones, approximately. Each one can be up to one slot longer, and all of them follow the same clock of the slots:

| Access | Effect | Shortest time in CPU cycles |
|---|---|---:|
| Write | The bit 2 of `$180C` goes to 0 | 8–9 |
| Read | The high half of the new byte arrives, and the length and the flags change for that half | 3 |
| Read | The low half of the new byte | 15.4 |
| Read | The bit 7 of `$180C` goes to 0 | 16.9 |
| Read | The chip accepts another read | 17.5 |

A write is still pending after 8 cycles, and never after 21. A read is still pending after 16, and never after 30. The interrupt of the end can come while the read is still pending.

## 16. Unspecified behavior

| Point | Notes |
|---|---|
| Times of the movements | They depend on the mechanism and the disc |
| The two times between the selection and BSY | Which one comes is not known |
| Late sector | What decides between two, three and four turns, and how much of the sector the program must take before the deadline |
| The limit of about 300 turns between the two kinds of movement | Not exact |
| The start of the audio | It can open some whole sectors late. A sector without a position in its Q channel can be one of the causes |
| An abandoned READ with a byte that waits for the CPU | What the bus does |
| The status of `$D9` with mode 2 at the end of the audio | What it does if a command other than `$DD`, READ or `$DA` has the bus |
| Bits 5 and 6 of `$1803` | When the drive sets and clears them, and if they change between the bytes |
| A second write to `$1805` before the sample of the first one | The sample |
| Real frequency of the ADPCM | A resonator, near 32 kHz for the fastest speed |
| Two writes to `$180A` too close | Lost bytes, or a blocked memory |
| The test mode of `$180F` | What it does to the length |
| `$180B` with `$03`, and with `$02` after the status | |
| What the ADPCM sounds like | The Duo has an MSM5205 for the conversion from 4 bits to a sample. The analog output is not described here |
| The fader | Its two times and its curve |
| `$18C0–$18C3` | What enables the memory of a Super CD-ROM |
| Contents of the work memory and the backup memory after power on | |
| Pre-emphasis | The flag can be read. If the console corrects the sound is not known |
| The Arcade Card | Transfers from the card to itself with the other block instructions, and between other ports |
| Other consoles | The numbers are of a Japanese PC Engine Duo |
