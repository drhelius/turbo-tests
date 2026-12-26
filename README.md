# Turbo Tests

Test ROMs and technical documents for the hardware of the PC Engine, the TurboGrafx-16, the SuperGrafx and the CD-ROM unit.

Each ROM runs alone, without menus, and shows **PASS** in green or the number of the first check that fails in red. The README of each folder has a table with all the checks: what they do and the correct value. Each one links to the document that explains that part of the hardware. The three visual tests show a picture to compare with the one in their README.

## Documents

| Document | Contents |
|---|---|
| [The video hardware](docs/README.md) | How the chips work together, lines and frames, the CPU, the interrupts, the timer, and tables with all the times |
| [HuC6270](docs/huc6270.md) | The video display controller (VDC): background, sprites, VRAM and transfers |
| [HuC6260](docs/huc6260.md) | The video color encoder (VCE): palette, dot clock and frame length |
| [HuC6202](docs/huc6202.md) | The video priority controller (VPC) of the SuperGrafx: windows, priorities and two VDCs |
| [CD-ROM](docs/cdrom.md) | The CD-ROM unit: the drive, the timing of the disc, ADPCM and the Arcade Card |

## Tests

Start with tests 1–8 of [cpu](cpu). Check [timer](timer) before looking into failures in CPU tests 9–22, which use the timer. Then follow the order of the table. The later ROMs need more parts of the machine to work.

| Folder | ROM | What it tests |
|---|---|---|
| [cpu](cpu) | `cpu.pce` | Instructions of the HuC6280, their length, and the cycle of each access |
| [timer](timer) | `timer.pce` | The counter, the exact cycle of the request, starts and stops |
| [bus](bus) | `bus.pce` | Mirrors of the registers, bits that do not exist, and the I/O buffer |
| [interrupts](interrupts) | `interrupts.pce` | Order, masks, acknowledges, and the cycle in which the CPU decides |
| [vdc](vdc) | `vdc.pce` | The ports of the VDC, the read buffer and the status |
| [vce](vce) | `vce.pce` | The palette, lines, frames of 262, 263 and 264 lines, and changes of the dot clock |
| [raster](raster) | `raster.pce` | The raster and vertical blank interrupts, and their deadlines |
| [geometry](geometry) | `geometry.pce` | The registers of the display size, and lines and frames with strange sizes |
| [vram](vram) | `vram.pce` | How long the CPU waits for the VRAM in each mode, and when the modes change |
| [dma](dma) | `dma.pce` | VRAM to VRAM transfers: results, times, and changes while they run |
| [satb](satb) | `satb.pce` | The transfer of the sprite table |
| [sprites](sprites) | `sprites.pce` | Sprite sizes, edges of the picture, limits of a row, overflow and collisions |
| [visual](visual) | `visual.pce` | Visual test: one picture that needs many of these details at the same time |
| [visual-maps](visual-maps) | `visual-maps.pce` | Visual test: the same picture with all the map sizes and with the VRAM access mode 3 |
| [vpc](vpc) | `vpc.sgx` | SuperGrafx: the registers of the VPC, and the way to both VDCs |
| [dual](dual) | `dual.sgx` | SuperGrafx: two VDCs at the same time |
| [visual-sgx](visual-sgx) | `visual-sgx.sgx` | SuperGrafx visual test: one picture made with both VDCs, windows and priorities |
| [cdrom](cdrom) | `cdrom.cue` | CD-ROM: a disc with tests of the ADPCM, the drive, the CD audio, the subcode and the Arcade Card |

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

```
TURBO TESTS - RASTER

PC ENGINE        #    GOT   EXP
ROW TO ROW       PASS
FIRST AND LAST   01   $00   $04
FRAME LINES      SYNC
```

- **PASS**: all the checks of the test are correct.
- **A number**: the first check that is wrong. Look for it in the table of that test. The ROM continues with the rest of the checks. **GOT** is the value that the ROM found, and **EXP** the correct one. If the table has a range, EXP is the nearest value of it.
- **SYNC**: the ROM could not start a measurement in the exact cycle, or an interrupt comes again and again after its acknowledge. Look at [cpu](cpu) and [raster](raster) first.
- **NONE** as a value: the event did not come in the time that the test measures. Some checks expect this.
- **NO CHECKS**: the test ended without any check. It counts as a failure.

The values with `$` are hexadecimal. The other ones are decimal, and they are counts or CPU cycles at high speed. A range like `99–100` includes both ends. It is there because the CPU and the dots can start in different positions in each power-on.

If the screen says **THE ROM IS NOT COMPLETE**, the ROM failed its startup check. The flash card may have loaded only part of the file. Copy it again. If the message stays, check the ROM bank mapping.

In the visual tests, compare each numbered part with the reference picture. Red is always an error. Also look for missing shapes, gaps and changes between frames. In [visual-maps](visual-maps) only the number changes.

## Results in the RAM

A program can read the results at CPU address `$2200`, offset `$0200` in bank `$F8`. Wait for both `TURBOTST` and state 2 before reading the table. Use a time limit because a ROM may fail to start or finish.

The visual tests have no signature or result table. Wait for `$2209` to change from 1 to 2, then compare the picture. They also set the console type at `$220D`. A nonzero value at `$220E` means synchronization failed. Zero alone does not mean the picture is correct.

| Address | Size | Contents |
|---|---|---|
| `$2200` | 8 | The text `TURBOTST` |
| `$2208` | 1 | Version of this format, 1 |
| `$2209` | 1 | 1 while the tests run, 2 when they have finished |
| `$220A` | 1 | Number of tests that have started. At the end, all of them |
| `$220B` | 1 | Number of tests that did not pass |
| `$220C` | 1 | Test that is running, from 1. At the end, the last one |
| `$220D` | 1 | 1 if the console is a SuperGrafx |
| `$2210` | 8 for each test | The results of the tests, in the order of the screen |

Each result has: the state (0 not finished, 1 pass, 2 fail, 3 sync), the number of checks, the number of checks that failed, the first one that failed, from 1, the value found (2 bytes, low byte first) and the correct value (2 bytes). The two values are only valid in the state 2, if the number of checks is not 0.

## Building

The ROMs need [PCEAS](https://github.com/pce-devel/huc) from HuC, and the visual tests also need Python 3.6 or later. The disc needs Python and `isolink`, also from HuC. Type `make` in a folder to build its ROM, or `./build-all.sh` to build all of them. `./build-all.sh roms` also copies them to the folder `roms`, with the same categories as the zip of a release.

The common code is in [shared](shared). A new test is a line in the list of the ROM and a routine with its checks, so it is easy to add your own ones.

## License

[LICENSE](LICENSE)
