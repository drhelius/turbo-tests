# Turbo Tests

Turbo Tests checks how the PC Engine, TurboGrafx-16, SuperGrafx and CD-ROM unit behave. Run the programs on a console to see the results on screen. You can run the same files on an emulator or FPGA and compare the results, from instruction flags to the timing of a single pixel.

The [PC Engine hardware guide](https://github.com/drhelius/turbo-tests/wiki) explains how the machine works. Each program below has its own guide to the experiment, the values it compares and what a failure can tell you.

These tests were created to improve the accuracy of the [Geargrafx](https://github.com/drhelius/Geargrafx) emulator.

## Tests

The programs with numbered comparisons run their checks automatically. The three visual programs draw a picture for you to compare with the reference in each guide.

If you are bringing up a new system, start with tests 1–8 in `cpu.pce`. Then run `timer.pce`. CPU tests 9–22 use the timer, so a timer fault can make several instructions appear to take the wrong number of cycles. Continue down the table as each test passes. The later tests depend on more parts of the system.

Use the normal CPU speed settings and leave the hardware sprite limit enabled. The baseline measurements come from a CoreGrafx, with separate results from a SuperGrafx and a PC Engine Duo. The PC Engine expectations also apply to the TurboGrafx-16 in these programs. They do not represent a separate set of measurements on that console.

For a specific failure, open the program named on the screen. Match the row label first, then the comparison number under `#`. Use the guide from the same release as the program.

| Folder | ROM | Tests | What it tests |
|---|---|---:|---|
| [cpu](cpu) | `cpu.pce` | 22 | HuC6280 instruction results, lengths and bus access cycles |
| [timer](timer) | `timer.pce` | 20 | Counter, reload, start, stop and request timing |
| [bus](bus) | `bus.pce` | 15 | Register mirrors, unused bits and the I/O buffer |
| [interrupts](interrupts) | `interrupts.pce` | 22 | Priority, masks, acknowledgments and CPU decisions |
| [vdc](vdc) | `vdc.pce` | 15 | VDC ports, read buffer and status flags |
| [vce](vce) | `vce.pce` | 16 | Palette access, dot clock changes and 262–264 line frames |
| [raster](raster) | `raster.pce` | 14 | Raster and vertical blank interrupt deadlines |
| [geometry](geometry) | `geometry.pce` | 20 | Display register deadlines, short lines and frame boundaries |
| [vram](vram) · VRAM WAITS | `vram.pce` | 22 | VRAM stalls, mode changes and busy timing |
| [dma](dma) · VRAM DMA | `dma.pce` | 22 | VRAM copy results, timing and register changes during a transfer |
| [satb](satb) | `satb.pce` | 18 | Sprite table transfers and completion flags |
| [sprites](sprites) | `sprites.pce` | 22 | Sprite dimensions, clipping, limits, overflow and collision |
| [visual](visual) | `visual.pce` | 10 | Ten visual checks of rendering and timing |
| [visual-maps](visual-maps) | `visual-maps.pce` | 11 | Map wrapping, tile planes and mid-frame changes |
| [vpc](vpc) | `vpc.sgx` | 12 | SuperGrafx VPC registers and port routing |
| [dual](dual) · TWO VDCS | `dual.sgx` | 18 | Two SuperGrafx VDCs operating together |
| [visual-sgx](visual-sgx) | `visual-sgx.sgx` | 8 | SuperGrafx windows, priority and combined display output |
| [cdrom](cdrom) | `cdrom.cue` | 55 or 62 | Drive commands, data, CD audio, subcode, ADPCM and Arcade Card |

The `.pce` ROMs also run on a SuperGrafx. Where the expected values differ, the tables give both. The `.sgx` ROMs require a SuperGrafx. The disc needs a CD-ROM unit with a System Card 3.0. Detecting an Arcade Card adds seven tests to the standard 55. For the visual ROMs the count refers to numbered parts of the picture or states to compare by eye.

The release archive groups files by system and purpose. Keep the two disc files together and load the cue sheet.

| Folder | Contents |
|---|---|
| `cpu` | `cpu.pce`, `timer.pce`, `bus.pce`, `interrupts.pce` |
| `video` | `vdc.pce`, `vce.pce`, `raster.pce`, `geometry.pce`, `vram.pce`, `dma.pce`, `satb.pce`, `sprites.pce` |
| `visual` | `visual.pce`, `visual-maps.pce` |
| `supergrafx` | `vpc.sgx`, `dual.sgx`, `visual-sgx.sgx` |
| `cdrom` | `cdrom.cue`, `cdrom.bin` |

## How to read the screen

A single row can include several comparisons. If a comparison fails, the screen keeps the first failure in that row. The total **N OF M** counts rows that passed. The CD guide also explains TIME, BLOCKED and groups that need expansion hardware.

```
TURBO TESTS - RASTER

PC ENGINE        #    GOT   EXP
ROW TO ROW       PASS
FIRST AND LAST   01   $00   $04
FRAME LINES      SYNC
```

The display controller can raise a **raster interrupt** when its row counter matches a value chosen by the program. The raster flag records that match.

Here `FIRST AND LAST` failed check 1. The ROM asked whether the first display row could set the raster flag. It expected bit 2 (`$04`) and read `$00`. This tells you which flag was missing. The next row has no timing result at all because the ROM could not establish its reference.

- **PASS** means every comparison in the row succeeded.
- **A number** identifies the comparison. GOT is the observed value. EXP is the expected value or the nearest end of the accepted range. The ROM continues checking the row. Later failures do not replace the first one.
- **SYNC** means the reference interrupt never arrived, came at the wrong interval or kept repeating after acknowledgment. Check CPU timing and the raster interrupt first.
- **NONE** means the event was outside the observation window or never arrived. The value in RAM is `$FFFF`. Some checks expect it.
- **NO CHECKS** means the test ended without making a comparison. It counts as a failure.

A leading `$` marks hexadecimal. Other numbers are decimal. A range like `99–100` includes both ends. The program guides give the units and explain where CPU alignment, device timing or measurement precision affect the result.

**THIS ROM NEEDS A SUPERGRAFX** means the program did not find separate RAM at banks `$F8` and `$F9`. No test results are available.

If the screen says **THE ROM IS NOT COMPLETE**, the ROM failed its startup check. The flash card may have loaded only part of the file. Copy it again. If the message stays, check the ROM bank mapping.

Some ROMs have results that depend on the timing of the console. They show one or two more values under the list when the tests finish. These are not tests and never fail. Include them when you share your results.

- **ALIGNMENT** shows how the CPU accesses line up with the video dots. It can change each time the console is turned on, and some correct results move by one CPU cycle with it. In the usual timing, A, B and C put the first fast CPU boundary one, two or three master clocks after the raster request. The ROM identifies the alignment with the busy flag of the VDC. A question mark means that the synchronization failed or that the pattern was none of the three. On consoles that show `+` in the DMA test, this letter can differ from the one beside LENR IN COPY. It appears in `dma`, `dual`, `geometry`, `raster`, `satb`, `sprites`, `vce` and `vram`.
- **DELAY** is the CPU DELAY of the program guides, the number of additional master clocks that the CPU takes to continue after a VRAM wait. It appears in `vram`, which [explains it](vram/README.md#choosing-the-cpu-delay-column), and in `dual`. The tests of `dual` need a delay of 1. A question mark there means that the measurement was not valid.

In the visual tests, compare each numbered part with the reference picture. Red is always an error. Also look for missing shapes, gaps and changes between frames. In `visual-maps` only the number changes. It runs from 1 to 11.

## Timing windows

The CPU and display use the same master clock. A fast CPU cycle lasts three master clocks, and a slow one lasts twelve. A time on the results screen only makes sense once you know where the program started counting.

The instruction length routine in `shared/length.asm` compares the code under test with an empty run. It counts how many two-cycle `NOP` instructions fit before the timer interrupt. Longer code leaves room for fewer `NOP` instructions. A timer interrupt that arrives before the code ends can also give NONE.

The video timing routine in `shared/run.asm` uses the raster interrupt for a chosen row as its reference. The request comes near the end of the preceding line. Cycle 0 begins at the first fast CPU boundary after the request, one to three master clocks later.

A line takes 455 fast cycles. `RUN` starts a sequence at a chosen cycle, 164 or later. `TIME` runs it twice and delays entry into the second sequence of `NOP` instructions by one cycle to resolve odd and even times.

The hardware guide measures positions on a scanline in master clocks from the start of horizontal sync. That signal marks the start of each physical line. To convert a fast CPU cycle `t` from the normal 256-pixel raster setup, start at the request at clock 1230. Add the alignment `a` of 1, 2 or 3 clocks and three clocks per cycle. Subtract 1365 for each line crossed.

For example, the first raster test starts its code at cycle 200. This is clock `1230 + a + 600 − 1365` of the next line, or 466–468. Cycle 90 is too early to start a sequence with `RUN`. To reach it, start from the preceding row and count to `455 + 90 = 545`.

The usual 352- and 512-pixel setups start from 1260 and 1272 instead. In `timer.pce` the time origin is the end of the timer start write.

After the timed video sequence, the CPU runs up to 8176 `NOP` instructions, about 16,352 cycles, while waiting for the interrupt. A request already pending when observation starts gives the earliest reportable cycle. An event beyond the observation window gives NONE. Failure to establish the raster reference gives SYNC.

## Reading results from RAM

Cartridges with numbered checks store their results in a block of RAM. The block begins with a header. Its signature is the eight characters `TURBOTST`. The run state at `$2209` changes from 1 while the program is running to 2 when it finishes. Each test has a separate record after the header.

The disc uses the same layout with different state codes and fixed record positions.

Read the result block at CPU address `$2200`, offset `$0200` in bank `$F8`. On a warm reset the previous result can still be present. Wait for state 1 before accepting the signature and state 2 as a new result. Set a timeout in case startup fails.

The three visual ROMs have no signature or result table. Wait for `$2209` to change from 1 to 2, then compare the picture. They also set the console type at `$220D`.

In `visual` and `visual-sgx`, a nonzero value at `$220E` means synchronization failed. `visual-maps` does not use this byte. Its current number is at `$220C`. Zero alone does not mean the picture is correct.

| Address | Size | Contents |
|---|---|---|
| `$2200` | 8 | The text `TURBOTST` |
| `$2208` | 1 | Version of this format, 1 |
| `$2209` | 1 | 1 while the tests run, 2 when they have finished |
| `$220A` | 1 | Number of tests that have started. At the end, all of them |
| `$220B` | 1 | Number of tests that did not pass |
| `$220C` | 1 | Test that is running, from 1. At the end, the last one |
| `$220D` | 1 | 1 if the console is a SuperGrafx |
| `$220E` | 1 | ALIGNMENT, in the ROMs that show it. 1 for A, 2 for B, 3 for C, 0 if unknown |
| `$220F` | 1 | DELAY in master clocks, in the ROMs that show it. In VRAM WAITS, the selected or fallback column. In TWO VDCS, `$FF` if unknown |
| `$2210` | 8 for each test | The results of the tests, in the order of the screen |

Each test occupies eight bytes. The two words are little-endian. For cartridges, interpret them only on a comparison failure with at least one check. The disc also stores a BLOCKED code in GOT.

| Byte offset | Meaning |
|---|---|
| 0 | State. 0 unfinished, 1 pass, 2 fail, 3 synchronization failure |
| 1 | Check count |
| 2 | Failed check count |
| 3 | First failed check, starting at 1 |
| 4–5 | GOT |
| 6–7 | EXP |

## Building

Install [PCEAS](https://github.com/pce-devel/huc) from HuC. The visual tests and disc need Python 3.6 or later. The disc also needs `isolink` from HuC.

Run `make` in a program directory or `./build-all.sh` at the repository root. Use `./build-all.sh roms` to collect the output in the release directory layout under `roms`.

The [shared routines](shared) handle setup, timing, comparisons and reporting. To add a numbered cartridge test, put a `TEST` entry in the ROM’s list before `TESTS_END` and write the routine that makes its comparisons.

## License

[LICENSE](LICENSE)
