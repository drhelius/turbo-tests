# CD-ROM

Load `cdrom.cue` with `cdrom.bin` beside it. Use System Card 3.0 and press RUN. For CD-R, write a single disc-at-once session. Keep the volume low.

The groups run automatically. The screen shows totals when they finish. If a test fails, the display alternates between totals and the failed cases.

A solid red screen at startup means the BIOS failed to load the program banks after five attempts. **THE PROGRAM IS NOT COMPLETE** means a loaded bank failed its check. In that case the signature is present but the state is still 0.

## Groups and result records

Match the group and screen name first. The `#` column identifies the first failed check within that test. Test numbers restart in each guide. RAM uses continuous numbering.

For ADPCM failures, start with [READ POINTER](memory.md#1-read-pointer). For drive failures, start with [PHASES](commands.md#1-phases). Check [POSITION](audio.md#1-position) before diagnosing CD audio.

| Group | RAM records | What it checks |
|---|---:|---|
| [Registers](registers.md) | 1–5 | Readback, subcode and shared IRQ2 |
| [ADPCM memory](memory.md) | 6–14 | Pointer writes, nibble timing, length and flags |
| [ADPCM playback](playback.md) | 15–24 | Rates, start, stop and changes during playback |
| [ADPCM transfer](transfer.md) | 25–28 | Single and multiple sectors, concurrent playback |
| [Commands](commands.md) | 29–34 | Bus phases, directory, sense data and command order |
| [Data](data.md) | 35–40 | Contents, sector counts and read deadlines |
| [CD audio](audio.md) | 41–47 | Position, end modes, interrupted replies and repeat |
| [Sound, subcode](sound.md) | 48–55 | Sample channels, Q frames, indexes and emphasis |
| [Arcade Card](card.md) | 56–62 | Port arithmetic, shifts, bank mapping and write timing |

A drive **unit** is 1024 fast CPU cycles, about 0.143 ms. A sequential sector takes about 93.2 units. ADPCM times use hundredths of the measured period for one nibble at rate 0. The period is about 0.5 ms. The playback and transfer groups each measure it on entry.

## Reading a failure

The [normal comparison format](../README.md#how-to-read-the-screen) applies, with three additional outcomes.

- **TIME** means a response timed out. RAM identifies the next check, which can be one past the last check if the timeout happened after the last check.
- **BLOCKED** means a prerequisite failed. The drive reports the sense key and code, or `$FF` followed by 1 for a busy bus, 2 for no answer or 3 for a wrong phase. `$AD00` indicates an unfinished ADPCM write. `$AD01` means the playback period could not be established.
- **NONE** means the Arcade Card identification bytes did not match. These seven records are excluded from the totals.

## Results in RAM

Use the [eight-byte record layout](../README.md#results-in-the-ram). Wait for the finished state. There are 62 positions even without the Arcade Card. Record `n` starts at `$2210 + 8 × (n − 1)`.

| State | Meaning |
|---:|---|
| 0 | Did not run |
| 1 | Pass |
| 2 | Comparison failed |
| 3 | TIME |
| 4 | NONE |
| 5 | BLOCKED. Bytes 4–5 hold the error code, low byte first. EXP is unused. |

## The disc

[disc.py](disc.py) defines the tracks. All starts are LBAs.

| Track | Start | Contents |
|---|---:|---|
| 1 | 0 | Audio, silence |
| 2 | 3590 | Program, numbered sectors 4102–5125 and 13490–13505, `$08` fill at 11782–12037 |
| 3 | 14915 | Audio, silence |
| 4 | 15817 | Audio, silence. Index 02 at 17317 and index 03 at 18067 |
| 5 | 24817 | Audio, silence |
| 6 | 54817 | Audio, levels and simple signals |
| 7 | 57967 | The same, with pre-emphasis |
| 8 | 61117 | Audio, silence. Its pregap starts at 60967 |
| 9 | 62317 | Audio, silence, with an ISRC code |
| 10 | 63217 | Audio, silence |
| 11 | 64512 | Numbered sectors 64512–66559 and 68592–68607. Other data sectors contain zeros. |
| End | 68758 | |

## Building

`make` needs PCEAS and `isolink`, from [HuC](https://github.com/pce-devel/huc), and Python 3.6 or later.
