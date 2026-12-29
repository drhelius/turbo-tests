# CD-ROM tests for the PC Engine

A game can ask the CD drive to [read a sector](https://github.com/drhelius/turbo-tests/wiki/CD-bus#command-sequence), send its contents straight to sound memory, or play an audio track. These operations share a set of registers, but they finish at different times. The drive can be playing audio long after it has returned success to the CPU. It can even finish an earlier command while the CPU is reading the reply to a new one.

This disc makes those differences visible. Data sectors carry their own numbers so the program can tell a late sector from a wrong one. Audio tracks change level at known positions so it can check which sector actually played. The disc also carries a stream of timing and track information called subcode. The program checks both the raw stream and the positions the drive reports in command replies.

The timing examples come from a Japanese PC Engine Duo. The tests allow for differences in drive response and clock rates. A range describes what the program accepts. It does not give a new clock frequency to use in an emulator.

## How the groups fit together

The first group checks how the CD unit tells the CPU that something happened. Several events share one interrupt line, IRQ2. A game waiting for data can also have a sound interrupt pending. Acknowledging either event must leave the other visible.

The next three groups follow compressed sound through the unit. The adaptive differential pulse-code modulation (ADPCM) decoder plays four bits at a time from its own memory. The CPU can fill that memory by hand, or the unit can transfer sectors into it directly. If playback and transfers both fail, check **READ POINTER** first. A misplaced read can make a correct transfer look like a write to the wrong address.

The drive tests follow a command from the first request for a byte to the release of the bus. Check **PHASES** if several drive operations fail, including transfers to ADPCM memory.

Once commands work, **POSITION** establishes how to locate a passage of CD audio. The sound tests use those positions to check the samples. The last group runs only if the program detects an Arcade Card, an expansion with its own memory and address registers.

The program stores one result per test in RAM. Automated readers can use the record numbers below. The test numbers in each guide start over at 1.

| Group | RAM records | What the program observes |
|---|---:|---|
| 1. [Registers](registers.md) | 1–5 | Interrupt flags, enables and IRQ2 |
| 2. [ADPCM memory](memory.md) | 6–14 | Read and write positions, length and flags |
| 3. [ADPCM playback](playback.md) | 15–24 | Playback rate, start, stop and changes while playing |
| 4. [ADPCM transfer](transfer.md) | 25–28 | Sector transfers, including during playback |
| 5. [Commands](commands.md) | 29–34 | Bus exchanges, track directory and command errors |
| 6. [Data](data.md) | 35–40 | Sector contents, counts and delivery times |
| 7. [CD audio](audio.md) | 41–47 | Position, pause, repeat and interrupted replies |
| 8. [Sound, subcode](sound.md) | 48–55 | Stereo samples, track times, indexes and flags |
| 9. [Arcade Card](card.md) | 56–62 | Address arithmetic, shifts, bank mapping and write timing |

## Running the disc

Open `cdrom.cue` with `cdrom.bin` beside it. Use System Card 3.0 and press RUN. Keep the volume low for the sound tests. For a CD-R, burn the cue sheet at low speed in one disc-at-once session. The track boundaries and index marks are part of the test.

The System Card loads the program. A solid red screen means all five attempts to load the remaining banks failed. **THE PROGRAM IS NOT COMPLETE** means a bank marker was wrong after loading. In that case the result signature is present but the run state is still 0.

The program then operates the CD unit directly. The groups run automatically, each on its own screen. On the Duo a run took a little over a minute. The totals follow the last group. If any tests fail, the screen alternates between the totals and the failed cases.

## Reading a result

Find the group and the test name on screen. The `#` column gives the first failed comparison **within that test**. GOT is the observed value and EXP is the expected value. For a range, EXP shows the nearer limit.

For example, **DATA / SECTOR TIME** with `#` 2, GOT 12 and EXP 13 means that only 12 of 16 intervals were in range. The table for check 2 gives the limits for both the intervals and their count.

Drive times use units of 1024 fast CPU cycles, about 0.143 ms. At 75 sectors per second, one sector takes about 93.2 units. ADPCM playback and transfer each measure how long it takes to play four bits at rate 0, about 0.5 ms. Their relative times use hundredths of that period.

- **TIME** means a response did not arrive in time. RAM identifies the next comparison, which can be one past the last one.
- **BLOCKED** means a prerequisite failed. For a drive error the high byte gives the error category (sense key) and the low byte gives the specific code. For example, `$052C` means key `$05` and code `$2C`. Local errors use the values below.
- **NONE** for the Arcade Card means its identification bytes did not match. The totals exclude its seven tests, leaving 55. In a decimal value column, NONE instead represents `$FFFF`.
- **NO CHECKS** means the test returned without making a comparison.

| Local error | What prevented the check |
|---|---|
| `$FF01` | The drive already owned the bus. |
| `$FF02` | The drive did not answer. |
| `$FF03` | The bus entered an unexpected phase. |
| `$FF04` | The reply had the wrong length. |
| `$AD00` | An ADPCM write did not finish. The program stops writing to ADPCM memory for the rest of the run. |
| `$AD01` | The program could not measure the playback period. |

## Reading results from RAM

Look for `TURBOTST` at `$2200` and format version 1 at `$2208`. Wait for `$2209` to change from 1 (running) to 2 (finished). Then `$220A` holds the total run and `$220B` the number that did not pass. During the run `$220C` identifies the current test. `$220D` is 1 on a SuperGrafx.

RAM record numbers run from 1 through 62 even without the Arcade Card. Record `n` starts at `$2210 + 8 × (n − 1)`. Bytes 0–3 hold the state, comparison count, failure count and first failed comparison. Bytes 4–5 hold GOT and bytes 6–7 hold EXP, low byte first.

| State | Meaning |
|---:|---|
| 0 | Did not run |
| 1 | Pass |
| 2 | Failed comparison or no checks |
| 3 | TIME |
| 4 | NONE |
| 5 | BLOCKED, with the error in GOT and EXP unused |

## Where to find each passage

A [logical block address](https://github.com/drhelius/turbo-tests/wiki/CD-interface#disc-addresses) (LBA) counts sectors from zero. The table gives each track's index 01, where its elapsed time starts. A pregap belongs to the upcoming track and has index 00. Absolute times in drive replies include an extra 150 sectors, so LBA 0 appears as 0 minutes, 2 seconds and 0 frames.

| Track | Start LBA | Contents |
|---|---:|---|
| 1 | 0 | Silence |
| 2 | 3590 | Program, numbered sectors 4102–5125 and 13490–13505, and ADPCM data filled with `$08` at 11782–12037 |
| 3 | 14915 | Silence |
| 4 | 15817 | Silence with index 02 at 17317 and index 03 at 18067 |
| 5 | 24817 | Silence for drive timing tests |
| 6 | 54817 | Known audio levels and test signals |
| 7 | 57967 | The same signals with the pre-emphasis flag |
| 8 | 61117 | Silence with a pregap starting at 60967 |
| 9 | 62317 | Silence with a recording identifier (ISRC) |
| 10 | 63217 | Silence |
| 11 | 64512 | Numbered sectors 64512–66559 and 68592–68607, with zeros elsewhere in the data |
| End | 68758 | First sector past the disc |

The disc also marks index 00 before tracks 2, 3, 4, 7, 8 and 11. Their pregaps start at LBAs 3365, 14765, 15667, 57817, 60967 and 64287 respectively.

To build the image, run `make` in the `cdrom` directory with `pceas` and `isolink` from HuC and Python 3.6 or later. `disc.py` places the program, numbered sectors and audio at the addresses above.
