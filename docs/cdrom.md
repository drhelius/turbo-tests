# PC Engine CD-ROM unit

Start with the address of a sector on the disc. The chapters follow the command through the bus, then cover audio, compressed samples and the expansion card.

<a id="1-the-parts"></a><a id="2-the-registers"></a><a id="12-the-backup-memory"></a><a id="13-the-memory-of-the-programs"></a><a id="16-unspecified-behavior"></a>[34. The disc and its interface](https://github.com/drhelius/turbo-tests/wiki/CD-interface) — Convert a disc address and identify the source of a CD interrupt.

<a id="3-the-bus-of-the-drive"></a><a id="31-the-signals"></a><a id="32-one-byte"></a><a id="33-one-command"></a><a id="34-reset"></a><a id="4-the-commands"></a><a id="41-the-list"></a><a id="42-errors"></a><a id="48-de-contents-of-the-disc"></a>[35. Sending a command](https://github.com/drhelius/turbo-tests/wiki/CD-bus) — Follow a command, its data and the final reply through the drive handshake.

<a id="43-read"></a><a id="5-the-disc-turns"></a><a id="51-one-spiral"></a><a id="52-the-angle-decides"></a><a id="6-reading-data"></a><a id="61-the-first-sector"></a><a id="62-the-next-ones"></a><a id="63-a-late-sector"></a><a id="64-a-new-command-during-a-read"></a>[36. Reading sectors](https://github.com/drhelius/turbo-tests/wiki/CD-data) — Work out why a short delay can cost a complete turn of the disc.

<a id="44-d8-start-of-the-audio"></a><a id="45-d9-end-of-the-audio"></a><a id="46-da-pause"></a><a id="53-waiting-in-a-place"></a><a id="7-playing-audio"></a><a id="71-the-start"></a><a id="72-the-status-of-d8"></a><a id="73-the-end"></a><a id="74-the-repetition"></a><a id="54-movements"></a>[37. Playing CD audio](https://github.com/drhelius/turbo-tests/wiki/CD-audio) — Set the start and end of a passage and follow a pause or repeat.

<a id="49-a-command-that-is-abandoned"></a>[38. A second command on a busy bus](https://github.com/drhelius/turbo-tests/wiki/CD-interruptions) — Find out which operation continues and which reply the program receives.

<a id="47-dd-position"></a><a id="75-the-samples"></a><a id="8-the-subcode"></a>[39. Position and sound samples](https://github.com/drhelius/turbo-tests/wiki/Subcode) — Read the track and index, then match the reported position to the audio.

<a id="9-the-adpcm-memory"></a><a id="91-the-slots"></a><a id="92-the-registers"></a><a id="93-reading-and-writing"></a><a id="94-the-pointers"></a><a id="95-the-length-and-its-flags"></a>[40. The ADPCM data port](https://github.com/drhelius/turbo-tests/wiki/ADPCM-memory) — Follow two nibbles through the buffer and predict the length and flags.

<a id="10-playing-adpcm"></a><a id="101-the-speed"></a><a id="102-start-and-end"></a><a id="103-changes-during-the-playback"></a><a id="104-the-fader"></a>[41. Playing a sample](https://github.com/drhelius/turbo-tests/wiki/ADPCM-playback) — Start at the intended byte, change rate and stop between nibbles.

<a id="11-from-the-disc-to-the-adpcm-memory"></a>[42. Moving data from disc to ADPCM memory](https://github.com/drhelius/turbo-tests/wiki/ADPCM-DMA) — Transfer sectors while playback consumes samples.

<a id="14-the-arcade-card"></a><a id="141-the-ports"></a><a id="142-the-shifter"></a><a id="143-time"></a>[43. The Arcade Card](https://github.com/drhelius/turbo-tests/wiki/Arcade-Card) — Address expansion memory through four ports and use the shift and rotate registers.

<a id="15-clock-sheets"></a>[C. CD-ROM and ADPCM timing](https://github.com/drhelius/turbo-tests/wiki/CD-timing) — Compare sector, sample and ADPCM memory timings.

---

[Full hardware index](README.md)
