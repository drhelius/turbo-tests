# Turbo Tests

Test ROMs and a test disc for the PC Engine, TurboGrafx-16, SuperGrafx and CD-ROM unit.

[Hardware guide](docs/README.md)

Open a test folder to look up a screen label, the numbered comparisons and the code that runs them. The visual guides include reference pictures.

## Tests

Each program runs its tests automatically. Check [CPU results 1–8](cpu) first, then [timer](timer) before investigating CPU timing in 9–22. Continue down the table.

| Folder | ROM | What it tests |
|---|---|---|
| [cpu](cpu) | `cpu.pce` | HuC6280 instruction results, lengths and bus access cycles |
| [timer](timer) | `timer.pce` | Counter, reload, start, stop and request timing |
| [bus](bus) | `bus.pce` | Register mirrors, unused bits and the I/O buffer |
| [interrupts](interrupts) | `interrupts.pce` | Priority, masks, acknowledgments and CPU decisions |
| [vdc](vdc) | `vdc.pce` | VDC ports, read buffer and status flags |
| [vce](vce) | `vce.pce` | Palette access, dot clock changes and 262–264 line frames |
| [raster](raster) | `raster.pce` | Raster and vertical blank interrupt deadlines |
| [geometry](geometry) | `geometry.pce` | Display register deadlines, short lines and frame boundaries |
| [vram](vram) · VRAM WAITS | `vram.pce` | VRAM stalls, mode changes and busy timing |
| [dma](dma) · VRAM DMA | `dma.pce` | VRAM copy results, timing and register changes during a transfer |
| [satb](satb) | `satb.pce` | Sprite table transfers and completion flags |
| [sprites](sprites) | `sprites.pce` | Sprite dimensions, clipping, limits, overflow and collision |
| [visual](visual) | `visual.pce` | Ten visual checks of rendering and timing |
| [visual-maps](visual-maps) | `visual-maps.pce` | Map wrapping, tile planes and mid-frame changes |
| [vpc](vpc) | `vpc.sgx` | SuperGrafx VPC registers and port routing |
| [dual](dual) · TWO VDCS | `dual.sgx` | Two SuperGrafx VDCs operating together |
| [visual-sgx](visual-sgx) | `visual-sgx.sgx` | SuperGrafx windows, priority and combined display output |
| [cdrom](cdrom) | `cdrom.cue` | Drive commands, data, CD audio, subcode, ADPCM and Arcade Card |

The `.pce` ROMs also run on a SuperGrafx. Where the expected values differ, the tables give both. The `.sgx` ROMs require a SuperGrafx. The disc needs a CD-ROM unit with a System Card 3.0.

The zip of a release has a folder for each category:

| Folder | Contents |
|---|---|
| `cpu` | `cpu.pce`, `timer.pce`, `bus.pce`, `interrupts.pce` |
| `video` | `vdc.pce`, `vce.pce`, `raster.pce`, `geometry.pce`, `vram.pce`, `dma.pce`, `satb.pce`, `sprites.pce` |
| `visual` | `visual.pce`, `visual-maps.pce` |
| `supergrafx` | `vpc.sgx`, `dual.sgx`, `visual-sgx.sgx` |
| `cdrom` | `cdrom.cue`, `cdrom.bin` |

## How to read the screen

Find the on-screen name in the program’s guide. The number under `#` identifies the first failed check within that test. The final **N OF M** counts tests that passed, not individual comparisons. See the [disc guide](cdrom) for TIME, BLOCKED and expansion hardware.

```
TURBO TESTS - RASTER

PC ENGINE        #    GOT   EXP
ROW TO ROW       PASS
FIRST AND LAST   01   $00   $04
FRAME LINES      SYNC
```

- **PASS.** All the checks of the test are correct.
- **A number.** GOT is the observed value. EXP is the expected value or the nearest end of the accepted range. Later failures do not replace the first one.
- **SYNC.** The ROM could not start a measurement in the exact cycle, or an interrupt comes again and again after its acknowledgment. Look at [cpu](cpu) and [raster](raster) first.
- **NONE.** The observer did not locate the event in its timing window. The value in RAM is `$FFFF`. Some checks expect it.
- **NO CHECKS.** The test ended without any check. It counts as a failure.

A leading `$` marks hexadecimal. Other numbers are decimal. The test guide gives the units. A range like `99–100` includes both ends. The guide for each test explains its limits. A range can allow for CPU alignment, device timing or the resolution of a measurement.

**THIS ROM NEEDS A SUPERGRAFX** means the program did not find separate RAM at banks `$F8` and `$F9`. No test results are available.

If the screen says **THE ROM IS NOT COMPLETE**, the ROM failed its startup check. The flash card may have loaded only part of the file. Copy it again. If the message stays, check the ROM bank mapping.

In the visual tests, compare each numbered part with the reference picture. Red is always an error. Also look for missing shapes, gaps and changes between frames. In [visual-maps](visual-maps) only the number changes.

## Timing windows

The [instruction length routine](shared/length.asm) compares the code under test with an empty run. It counts how many NOPs fit before the timer interrupt. A timer interrupt that arrives before the code ends can also give NONE.

The [video timing routine](shared/run.asm) uses a raster interrupt as its reference. Cycle 0 begins at the first fast CPU boundary after the request, one to three master clocks later. A line takes 455 fast cycles. The routine repeats the measurement with a one-cycle shift to resolve odd and even times.

After the timed sequence, the observer has 8176 NOPs, about 16,352 cycles, to catch the interrupt. A request already pending when observation starts gives the earliest reportable cycle. An event beyond the observation window gives NONE. Failure to establish the raster reference gives SYNC.

## Results in the RAM

The following format applies to cartridges with numbered checks. The [disc](cdrom#results-in-ram) uses the same layout with different state codes and fixed record positions.

Read the result block at CPU address `$2200`, offset `$0200` in bank `$F8`. On a warm reset the previous result can still be present. Observe state 1 for the new run before accepting `TURBOTST` with state 2. Set a timeout in case startup fails.

**Visual tests.** These have no signature or result table. Wait for `$2209` to change from 1 to 2, then compare the picture. They also set the console type at `$220D`.

In `visual` and `visual-sgx`, a nonzero value at `$220E` means synchronization failed. `visual-maps` does not use this byte. Zero alone does not mean the picture is correct.

| Address | Size | Contents |
|---|---|---|
| `$2200` | 8 | The text `TURBOTST` |
| `$2208` | 1 | Version of this format, 1 |
| `$2209` | 1 | 1 while the tests run, 2 when they have finished |
| `$220A` | 1 | Number of tests that have started. At the end, all of them |
| `$220B` | 1 | Number of tests that did not pass |
| `$220C` | 1 | Test that is running, from 1. At the end, the last one |
| `$220D` | 1 | 1 if the console is a SuperGrafx |
| `$220F` | 1 | [VRAM WAITS](vram/README.md#how-write-sets-cpu-delay) only. Selected or fallback delay column |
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

The [shared routines](shared) handle setup, timing, comparisons and reporting.

## License

[LICENSE](LICENSE)
