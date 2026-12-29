# Hardware guide

Start with [the data paths](https://github.com/drhelius/turbo-tests/wiki/System) to follow a scroll write from the CPU to the screen. [Clocks and edges](https://github.com/drhelius/turbo-tests/wiki/Clocks) defines the timing notation. For a trace, go straight to the [display timing tables](https://github.com/drhelius/turbo-tests/wiki/Timing-tables).

The chapters describe the hardware exercised by Turbo Tests. The [test guides](../README.md#tests) give the programs, numbered checks and pass criteria. For a released build, read the test guides at its tag. Wiki chapters can be newer.

## Reading order

### System and CPU

- [Working with the PC Engine](https://github.com/drhelius/turbo-tests/wiki/System)
- [Clocks, dots and access edges](https://github.com/drhelius/turbo-tests/wiki/Clocks)
- [HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions)
- [Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus)
- [CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access)

### Timer and interrupts

- [Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer)
- [Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts)
- [When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing)
- [Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges)

### Video memory and color

- [HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports)
- [HuC6270 register reference](https://github.com/drhelius/turbo-tests/wiki/VDC-registers)
- [Tile maps and plane selection](https://github.com/drhelius/turbo-tests/wiki/Tiles)
- [Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data)
- [HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette)

### Display timing

- [Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock)
- [Horizontal timing and sync](https://github.com/drhelius/turbo-tests/wiki/Horizontal)
- [Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical)
- [Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches)
- [Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster)
- [Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines)

### Building the picture

- [Scroll writes and split screens](https://github.com/drhelius/turbo-tests/wiki/Scroll)
- [Changing a tile during display](https://github.com/drhelius/turbo-tests/wiki/Live-VRAM)
- [Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites)
- [Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision)
- [Palette accesses during display](https://github.com/drhelius/turbo-tests/wiki/Palette-timing)

### Sharing VRAM

- [VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots)
- [CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits)
- [VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA)
- [Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB)
- [Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races)

### SuperGrafx

- [Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx)
- [Window boundaries and line timing](https://github.com/drhelius/turbo-tests/wiki/Windows)
- [Combining two pictures](https://github.com/drhelius/turbo-tests/wiki/Priority)

### CD-ROM and Arcade Card

- [Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface)
- [Command and data phases](https://github.com/drhelius/turbo-tests/wiki/CD-bus)
- [Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data)
- [Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio)
- [Taking the bus from a command](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions)
- [Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode)
- [ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory)
- [Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback)
- [Transferring sectors to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA)
- [Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card)

### Reference

- [Display timing tables](https://github.com/drhelius/turbo-tests/wiki/Timing-tables)

## Timing notation

| Symbol | Meaning |
|---|---|
| Clock | One master clock. A fast CPU cycle takes 3 clocks and a slow one takes 12. |
| D | Nominal master clocks per dot, normally 4, 3 or 2 |
| B(n), K(n), P(n) | Start of dot n, VDC control edge and pixel edge |
| U(n), V(n) | Start of palette processing and color output in the VCE model |
| L, E | Start and end of the VDC horizontal display period |
| z | End of one CPU access including extra cycles and waits |
| Last z | Latest access end that still affects the specified event |
| Line, row | Sync interval and picture row. They can diverge when sync cuts a display. |

## Register and event lookup

| Device | Registers or event | Chapter |
|---|---|---|
| HuC6280 | MPR0–7, retained I/O bits | [Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) |
| HuC6280 | SET, decimal mode, BRK | [HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) |
| HuC6280 | CSL, CSH, block reads and writes | [CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) |
| HuC6280 | `$0C00–$0C01` | [Registers](https://github.com/drhelius/turbo-tests/wiki/Timer#registers) · [Read and write deadlines](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) |
| HuC6280 | `$1402–$1403`, pending requests | [Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) |
| HuC6270 | `$0000–$0003`, MAWR, MARR, VWR, VRR | [HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [Status flags](https://github.com/drhelius/turbo-tests/wiki/VDC-ports#status) |
| HuC6270 | CR, MWR, DCR | [HuC6270 register reference](https://github.com/drhelius/turbo-tests/wiki/VDC-registers) |
| HuC6270 | HSR, HDR, VSR, VDR, VCR | [Horizontal timing](https://github.com/drhelius/turbo-tests/wiki/Horizontal) · [Vertical timing](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [Write deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) |
| HuC6270 | RCR, vertical blank | [Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) |
| HuC6270 | BXR, BYR | [Scroll writes and split screens](https://github.com/drhelius/turbo-tests/wiki/Scroll) |
| HuC6270 | SOUR, DESR, LENR | [VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) |
| HuC6270 | DVSSR, SAT completion | [Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) |
| HuC6260 | `$0400`, bit 2 | [Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) |
| HuC6260 | `$0400`, DCC | [Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) |
| HuC6260 | `$0402–$0405`, color entries | [HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) |
| HuC6202 | `$0008–$0009`, priority | [Combining two pictures](https://github.com/drhelius/turbo-tests/wiki/Priority) |
| HuC6202 | `$000A–$000D`, window widths | [Window boundaries and line timing](https://github.com/drhelius/turbo-tests/wiki/Windows) |
| HuC6202 | `$000E`, ST0–ST2 routing | [Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) |
| CD unit | `$1800–$1808`, IRQ2, ACK and automatic ACK | [Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface) |
| ADPCM | `$1808–$180A`, `$180C–$180D`, `$180F` bit 7 | [ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) |
| ADPCM | `$180B`, DMA | [Transferring sectors to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) |
| ADPCM | `$180E`, playback rate | [Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) |
| Arcade Card | `$1A00–$1A3F`, `$1AE0–$1AE5` | [Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) |

## By test program

| Guide | Hardware chapters |
|---|---|
| [cpu](../cpu/README.md) | [HuC6280 instructions and flags](https://github.com/drhelius/turbo-tests/wiki/Instructions) · [Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [CPU bus timing and block transfers](https://github.com/drhelius/turbo-tests/wiki/Access) |
| [timer](../timer/README.md) | [Counter, reload and stop](https://github.com/drhelius/turbo-tests/wiki/Timer) · [Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) |
| [bus](../bus/README.md) | [Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) · [HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) |
| [interrupts](../interrupts/README.md) | [Interrupt sources, masks and priority](https://github.com/drhelius/turbo-tests/wiki/Interrupts) · [When the CPU takes an interrupt](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing) · [Reading and clearing a timer request](https://github.com/drhelius/turbo-tests/wiki/Timer-edges) · [CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) |
| [vdc](../vdc/README.md) | [HuC6270 ports and VRAM buffering](https://github.com/drhelius/turbo-tests/wiki/VDC-ports) · [HuC6270 register reference](https://github.com/drhelius/turbo-tests/wiki/VDC-registers) · [Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) |
| [vce](../vce/README.md) | [HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [Clocks, dots and access edges](https://github.com/drhelius/turbo-tests/wiki/Clocks) · [Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) |
| [raster](../raster/README.md) | [Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) · [Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [Display timing tables](https://github.com/drhelius/turbo-tests/wiki/Timing-tables) · [VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) |
| [geometry](../geometry/README.md) | [Horizontal timing and sync](https://github.com/drhelius/turbo-tests/wiki/Horizontal) · [Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) · [Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) · [Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) |
| [vram](../vram/README.md) | [CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) |
| [dma](../dma/README.md) | [VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) |
| [satb](../satb/README.md) | [Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [Competing transfers and register writes](https://github.com/drhelius/turbo-tests/wiki/Transfer-races) |
| [sprites](../sprites/README.md) | [Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [Sprite patterns and attributes](https://github.com/drhelius/turbo-tests/wiki/Sprite-data) · [Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) |
| [visual](../visual/README.md) | [Transferring the sprite table](https://github.com/drhelius/turbo-tests/wiki/SATB) · [Scroll writes and split screens](https://github.com/drhelius/turbo-tests/wiki/Scroll) · [Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) · [Palette accesses during display](https://github.com/drhelius/turbo-tests/wiki/Palette-timing) · [Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [Changing a tile during display](https://github.com/drhelius/turbo-tests/wiki/Live-VRAM) · [HuC6260 palette ports and color output](https://github.com/drhelius/turbo-tests/wiki/Palette) · [VRAM copies and word timing](https://github.com/drhelius/turbo-tests/wiki/VRAM-DMA) · [Raster and vertical blank interrupts](https://github.com/drhelius/turbo-tests/wiki/Raster) |
| [visual-maps](../visual-maps/README.md) | [Tile maps and plane selection](https://github.com/drhelius/turbo-tests/wiki/Tiles) · [Display register deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches) |
| [vpc](../vpc/README.md) | [Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [Window boundaries and line timing](https://github.com/drhelius/turbo-tests/wiki/Windows) · [Address mapping and I/O reads](https://github.com/drhelius/turbo-tests/wiki/Bus) |
| [dual](../dual/README.md) | [Two VDCs and the HuC6202](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx) · [CPU stalls and the busy flag](https://github.com/drhelius/turbo-tests/wiki/Waits) · [VRAM slots and burst mode](https://github.com/drhelius/turbo-tests/wiki/Slots) · [Pixel priority and collision](https://github.com/drhelius/turbo-tests/wiki/Collision) |
| [visual-sgx](../visual-sgx/README.md) | [Window boundaries and line timing](https://github.com/drhelius/turbo-tests/wiki/Windows) · [Combining two pictures](https://github.com/drhelius/turbo-tests/wiki/Priority) · [Sprite selection and overflow](https://github.com/drhelius/turbo-tests/wiki/Sprites) · [Horizontal timing and sync](https://github.com/drhelius/turbo-tests/wiki/Horizontal) · [Changing the dot clock](https://github.com/drhelius/turbo-tests/wiki/Dot-clock) · [Frame length and display rows](https://github.com/drhelius/turbo-tests/wiki/Vertical) · [Short lines and interrupted displays](https://github.com/drhelius/turbo-tests/wiki/Cut-lines) |
| [cdrom](../cdrom) | [Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface) |
| [Registers](../cdrom/registers.md) | [Disc layout, registers and IRQ2](https://github.com/drhelius/turbo-tests/wiki/CD-interface) · [Command and data phases](https://github.com/drhelius/turbo-tests/wiki/CD-bus) |
| [ADPCM memory](../cdrom/memory.md) | [ADPCM pointers, length and flags](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) |
| [ADPCM playback](../cdrom/playback.md) | [Playback rate and length changes](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) |
| [ADPCM transfer](../cdrom/transfer.md) | [Transferring sectors to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) |
| [Commands](../cdrom/commands.md) | [Command and data phases](https://github.com/drhelius/turbo-tests/wiki/CD-bus) · [Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [Taking the bus from a command](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) |
| [Data](../cdrom/data.md) | [Reading sectors and meeting deadlines](https://github.com/drhelius/turbo-tests/wiki/CD-data) |
| [CD audio](../cdrom/audio.md) | [Playing, pausing and repeating CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) · [Taking the bus from a command](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) |
| [Sound, subcode](../cdrom/sound.md) | [Subcode, position and audio samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) |
| [Arcade Card](../cdrom/card.md) | [Arcade Card ports and arithmetic](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) |

<details>
<summary>Previous system guide</summary>

<a id="1-introduction"></a>**[1 Introduction](https://github.com/drhelius/turbo-tests/wiki/System)**

<a id="2-the-chips"></a>**[2 The chips](https://github.com/drhelius/turbo-tests/wiki/System)**

<a id="21-pc-engine"></a>[2.1 PC Engine](https://github.com/drhelius/turbo-tests/wiki/System)

<a id="22-supergrafx"></a>[2.2 SuperGrafx](https://github.com/drhelius/turbo-tests/wiki/SuperGrafx)

<a id="3-lines-rows-and-layers"></a>**[3 Lines, rows and layers](https://github.com/drhelius/turbo-tests/wiki/Clocks)**

<a id="4-measuring-time"></a>**[4 Measuring time](https://github.com/drhelius/turbo-tests/wiki/Clocks)**

<a id="41-one-clock-for-everything"></a>[4.1 One clock for everything](https://github.com/drhelius/turbo-tests/wiki/Clocks)

<a id="42-cpu-cycles-and-dots"></a>[4.2 CPU cycles and dots](https://github.com/drhelius/turbo-tests/wiki/Clocks)

<a id="43-the-parts-of-a-dot"></a>[4.3 The parts of a dot](https://github.com/drhelius/turbo-tests/wiki/Clocks)

<a id="44-characters"></a>[4.4 Characters](https://github.com/drhelius/turbo-tests/wiki/Horizontal)

<a id="45-other-conventions"></a>[4.5 Other conventions](https://github.com/drhelius/turbo-tests/wiki/Clocks)

<a id="5-one-line"></a>**[5 One line](https://github.com/drhelius/turbo-tests/wiki/Horizontal)**

<a id="6-one-frame"></a>**[6 One frame](https://github.com/drhelius/turbo-tests/wiki/Vertical)**

<a id="61-the-lines-of-a-frame"></a>[6.1 The lines of a frame](https://github.com/drhelius/turbo-tests/wiki/Vertical)

<a id="62-the-parts-of-a-frame"></a>[6.2 The parts of a frame](https://github.com/drhelius/turbo-tests/wiki/Vertical)

<a id="7-the-cpu-and-the-video-chips"></a>**[7 The CPU and the video chips](https://github.com/drhelius/turbo-tests/wiki/Access)**

<a id="71-the-memory-map"></a>[7.1 The memory map](https://github.com/drhelius/turbo-tests/wiki/Bus)

<a id="72-two-speeds"></a>[7.2 Two speeds](https://github.com/drhelius/turbo-tests/wiki/Access)

<a id="73-when-does-an-instruction-touch-the-memory"></a>[7.3 When does an instruction touch the memory?](https://github.com/drhelius/turbo-tests/wiki/Access)

<a id="74-the-extra-cycle"></a>[7.4 The extra cycle](https://github.com/drhelius/turbo-tests/wiki/Access)

<a id="75-block-transfers"></a>[7.5 Block transfers](https://github.com/drhelius/turbo-tests/wiki/Access#block-transfers)

<a id="76-the-end-of-an-access"></a>[7.6 The end of an access](https://github.com/drhelius/turbo-tests/wiki/Access)

<a id="77-deadlines"></a>[7.7 Deadlines](https://github.com/drhelius/turbo-tests/wiki/Latches#reading-a-deadline)

<a id="8-interrupts"></a>**[8 Interrupts](https://github.com/drhelius/turbo-tests/wiki/Interrupts)**

<a id="81-sources-mask-and-requests"></a>[8.1 Sources, mask and requests](https://github.com/drhelius/turbo-tests/wiki/Interrupts)

<a id="82-the-interrupts-of-the-vdc"></a>[8.2 The interrupts of the VDC](https://github.com/drhelius/turbo-tests/wiki/Interrupts)

<a id="83-the-moment-of-the-decision"></a>[8.3 The moment of the decision](https://github.com/drhelius/turbo-tests/wiki/IRQ-timing)

<a id="84-the-switches-act-one-instruction-later"></a>[8.4 The switches act one instruction later](https://github.com/drhelius/turbo-tests/wiki/Interrupts)

<a id="85-several-requests-and-requests-that-disappear"></a>[8.5 Several requests, and requests that disappear](https://github.com/drhelius/turbo-tests/wiki/Interrupts)

<a id="9-the-timer"></a>**[9 The timer](https://github.com/drhelius/turbo-tests/wiki/Timer)**

<a id="91-how-it-works"></a>[9.1 How it works](https://github.com/drhelius/turbo-tests/wiki/Timer)

<a id="92-the-first-period"></a>[9.2 The first period](https://github.com/drhelius/turbo-tests/wiki/Timer-edges)

<a id="93-starting-and-stopping"></a>[9.3 Starting and stopping](https://github.com/drhelius/turbo-tests/wiki/Timer)

<a id="10-the-rest-of-the-hardware-page"></a>**[10 The rest of the hardware page](https://github.com/drhelius/turbo-tests/wiki/Bus)**

<a id="11-the-journey-of-a-pixel"></a>**[11 The journey of a pixel](https://github.com/drhelius/turbo-tests/wiki/System)**

<a id="12-a-complete-example-a-split-screen"></a>**[12 A complete example: a split screen](https://github.com/drhelius/turbo-tests/wiki/Scroll#a-split-at-row-32)**

<a id="13-clock-sheets"></a>**[13 Clock sheets](https://github.com/drhelius/turbo-tests/wiki/Timing-tables)**

<a id="131-displays"></a>[13.1 Displays](https://github.com/drhelius/turbo-tests/wiki/Timing-tables)

<a id="132-events-of-a-line"></a>[13.2 Events of a line](https://github.com/drhelius/turbo-tests/wiki/Timing-tables)

<a id="133-deadlines"></a>[13.3 Deadlines](https://github.com/drhelius/turbo-tests/wiki/Timing-tables#deadlines)

<a id="134-useful-distances"></a>[13.4 Useful distances](https://github.com/drhelius/turbo-tests/wiki/Timing-tables)

<a id="14-when-two-events-meet"></a>**[14 When two events meet](https://github.com/drhelius/turbo-tests/wiki/Timing-tables#simultaneous-events)**

<a id="15-unspecified-behavior"></a>**[15 Unspecified behavior](https://github.com/drhelius/turbo-tests/wiki/System)**

</details>
