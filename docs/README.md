# PC Engine hardware guide

The [complete book](https://github.com/drhelius/turbo-tests/wiki) follows a game from the HuCard to the screen. The first three chapters introduce the chips, the memory map and the common clock. The processor chapters locate reads, writes and interrupt decisions within instructions. The video chapters show how those timings affect the picture.

This index pairs each chapter with the programs that exercise it. For the numbered comparisons and the results on the screen, use the [test directory](../README.md#tests).

CD numbers refer to the groups in `cdrom.cue`. The other names are program folders.

## Part I. The machine

| Chapter | Programs |
|---|---|
| [1. Inside the PC Engine](https://github.com/drhelius/turbo-tests/wiki/System) | visual |
| [2. The CPU address space](https://github.com/drhelius/turbo-tests/wiki/Memory) | cpu, bus, vpc |
| [3. One clock, three ways to count](https://github.com/drhelius/turbo-tests/wiki/Clocks) | cpu, vce, raster |

## Part II. The HuC6280 processor

| Chapter | Programs |
|---|---|
| [4. Working with the HuC6280](https://github.com/drhelius/turbo-tests/wiki/Instructions) | cpu |
| [5. Reading and writing the hardware page](https://github.com/drhelius/turbo-tests/wiki/Bus) | bus |
| [6. The timing of a bus access](https://github.com/drhelius/turbo-tests/wiki/Access) | cpu, bus |
| [7. The timer](https://github.com/drhelius/turbo-tests/wiki/Timer) | timer |
| [8. From a request to a handler](https://github.com/drhelius/turbo-tests/wiki/Interrupts) | interrupts |
| [9. When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) | interrupts, cpu |
| [10. A timer period, clock by clock](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) | timer, bus, cpu |

## Part III. Building a picture

| Chapter | Programs |
|---|---|
| [11. Getting a word into video memory](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) | vdc |
| [12. The background map](https://github.com/drhelius/turbo-tests/wiki/Tiles) | visual-maps |
| [13. Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) | sprites, visual |
| [14. From a color number to the screen](https://github.com/drhelius/turbo-tests/wiki/Palette) | vce, visual |

## Part IV. The display in time

| Chapter | Programs |
|---|---|
| [15. One scanline](https://github.com/drhelius/turbo-tests/wiki/Horizontal) | geometry, raster |
| [16. One frame](https://github.com/drhelius/turbo-tests/wiki/Vertical) | geometry, vce |
| [17. Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) | raster |
| [18. When a register change takes effect](https://github.com/drhelius/turbo-tests/wiki/Latches) | geometry |
| [19. Moving the background](https://github.com/drhelius/turbo-tests/wiki/Scroll) | visual |
| [20. Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) | vce, visual-sgx |
| [21. When a display does not fit](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) | geometry, visual-sgx |

## Part V. Sharing video memory

| Chapter | Programs |
|---|---|
| [22. Who can use VRAM?](https://github.com/drhelius/turbo-tests/wiki/Slots) | vram |
| [23. How long the CPU waits](https://github.com/drhelius/turbo-tests/wiki/Waits) | vram, dual |
| [24. Changing a tile during display](https://github.com/drhelius/turbo-tests/wiki/Live-VRAM) | visual |
| [25. How many sprites fit on a row?](https://github.com/drhelius/turbo-tests/wiki/Sprites) | sprites, visual |
| [26. Sprite priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) | sprites, visual |
| [27. Writing colors during display](https://github.com/drhelius/turbo-tests/wiki/Palette-timing) | visual |

## Part VI. Transfers inside the display controller

| Chapter | Programs |
|---|---|
| [28. Copying words in VRAM](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) | dma |
| [29. Loading the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) | satb |
| [30. Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) | dma, satb |

## Part VII. SuperGrafx

| Chapter | Programs |
|---|---|
| [31. Two display controllers](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) | vpc, dual |
| [32. Dividing a line into windows](https://github.com/drhelius/turbo-tests/wiki/Windows) | vpc, visual-sgx |
| [33. Combining two pictures](https://github.com/drhelius/turbo-tests/wiki/Priority) | vpc, visual-sgx |

## Part VIII. The CD-ROM unit

| Chapter | Programs |
|---|---|
| [34. The disc and its interface](https://github.com/drhelius/turbo-tests/wiki/CD-interface) | CD 1 |
| [35. Sending a command](https://github.com/drhelius/turbo-tests/wiki/CD-bus) | CD 5 |
| [36. Reading sectors](https://github.com/drhelius/turbo-tests/wiki/CD-data) | CD 6 |
| [37. Playing CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) | CD 7 |
| [38. A second command on a busy bus](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) | CD 5, 7 |
| [39. Position and sound samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) | CD 8 |

## Part IX. ADPCM and the Arcade Card

| Chapter | Programs |
|---|---|
| [40. The ADPCM data port](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) | CD 2 |
| [41. Playing a sample](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) | CD 3 |
| [42. Moving data from disc to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) | CD 4 |
| [43. The Arcade Card](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) | CD 9 |

## Reference tables

| Chapter | Programs |
|---|---|
| [A. HuC6270 registers](https://github.com/drhelius/turbo-tests/wiki/VDC-registers) | vdc, geometry |
| [B. Display timing](https://github.com/drhelius/turbo-tests/wiki/Timing-tables) | raster, geometry, vram |
| [C. CD-ROM and ADPCM timing](https://github.com/drhelius/turbo-tests/wiki/CD-timing) | CD 2–4, 6–8 |

<details>
<summary>Bookmarks from the original system guide</summary>

<a id="1-introduction"></a><a id="2-the-chips"></a><a id="21-pc-engine"></a><a id="11-the-journey-of-a-pixel"></a><a id="15-unspecified-behavior"></a>[1. Inside the PC Engine](https://github.com/drhelius/turbo-tests/wiki/System) — Follow a letter from the program on a HuCard to a patch of color on the screen.

<a id="71-the-memory-map"></a>[2. The CPU address space](https://github.com/drhelius/turbo-tests/wiki/Memory) — Work out which byte a load reaches and how a program changes that mapping.

<a id="3-lines-rows-and-layers"></a><a id="4-measuring-time"></a><a id="41-one-clock-for-everything"></a><a id="42-cpu-cycles-and-dots"></a><a id="45-other-conventions"></a>[3. One clock, three ways to count](https://github.com/drhelius/turbo-tests/wiki/Clocks) — Put the CPU and the display on a common time scale.

<a id="10-the-rest-of-the-hardware-page"></a>[5. Reading and writing the hardware page](https://github.com/drhelius/turbo-tests/wiki/Bus) — Explain why two reads of a register can return different upper bits.

<a id="7-the-cpu-and-the-video-chips"></a><a id="72-two-speeds"></a><a id="73-when-does-an-instruction-touch-the-memory"></a><a id="74-the-extra-cycle"></a><a id="75-block-transfers"></a><a id="76-the-end-of-an-access"></a>[6. The timing of a bus access](https://github.com/drhelius/turbo-tests/wiki/Access) — Locate the read or write inside an instruction and count the cycles of a block transfer.

<a id="9-the-timer"></a><a id="91-how-it-works"></a><a id="93-starting-and-stopping"></a>[7. The timer](https://github.com/drhelius/turbo-tests/wiki/Timer) — Set a period, change it while the counter runs and predict what a stop will do.

<a id="8-interrupts"></a><a id="81-sources-mask-and-requests"></a><a id="82-the-interrupts-of-the-vdc"></a><a id="84-the-switches-act-one-instruction-later"></a><a id="85-several-requests-and-requests-that-disappear"></a>[8. From a request to a handler](https://github.com/drhelius/turbo-tests/wiki/Interrupts) — Identify which device needs service and clear its request without losing another.

<a id="83-the-moment-of-the-decision"></a>[9. When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) — Find the last instruction the CPU executes before entering a handler.

<a id="92-the-first-period"></a>[10. A timer period, clock by clock](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) — Separate underflow, the first visible request and the first write that clears it.

<a id="43-the-parts-of-a-dot"></a><a id="44-characters"></a><a id="5-one-line"></a>[15. One scanline](https://github.com/drhelius/turbo-tests/wiki/Horizontal) — Use the horizontal registers to place the picture within a line.

<a id="6-one-frame"></a><a id="61-the-lines-of-a-frame"></a><a id="62-the-parts-of-a-frame"></a>[16. One frame](https://github.com/drhelius/turbo-tests/wiki/Vertical) — Find the first and last visible rows and count the lines in a frame.

<a id="77-deadlines"></a>[18. When a register change takes effect](https://github.com/drhelius/turbo-tests/wiki/Latches) — Find the last write that can change the next display period.

<a id="12-a-complete-example-a-split-screen"></a>[19. Moving the background](https://github.com/drhelius/turbo-tests/wiki/Scroll) — Keep a score panel still while moving the playfield below it.

<a id="22-supergrafx"></a>[31. Two display controllers](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) — Route CPU writes to either VDC and service their shared interrupt.

<a id="13-clock-sheets"></a><a id="131-displays"></a><a id="132-events-of-a-line"></a><a id="133-deadlines"></a><a id="134-useful-distances"></a><a id="14-when-two-events-meet"></a>[B. Display timing](https://github.com/drhelius/turbo-tests/wiki/Timing-tables) — Event positions, CPU request limits and write deadlines at three common display widths.

</details>
