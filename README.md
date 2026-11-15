# EF9345 VHDL core (VDU)

A VHDL implementation of the **Thomson EF9345** semi-graphic display processor,
for AMD (Xilinx) 7-series FPGAs. Developer: **D. Laurens**.

The EF9345 was used in the Philips VG5000, the Matra Alice 32/90 and the
Minitel. This core reproduces the externally observable behaviour of the
original chip (AS/DS bus protocol, registers R0 to R7, status flags, command
sequencing), while its internal architecture has been redesigned for FPGA
technology. It drives the Matra Alice 32 (branch `alice`) and Philips VG5000
(branch `vg5000`) emulations of this repository.

> **Character ROMs not included.** The two ROMs holding the original Thomson
> character sets (`ROMCHAR0`, `ROMCHAR1`) are not distributed in this
> repository. See [ROMs not included](#roms-not-included) below.

## Documentation

The operation and timing of the core are described in detail (architecture,
130 MHz clocking, XGA timing, VRAM, CPU interface, command engine, display
pipelines, character generator, list of fixes):

* online, as a website: https://orpigame.github.io/FPGA-Emulator/ (branch `gh-pages`);
* as a PDF: `doc/EF9345 core - operation.pdf`.

## Features

* Video output: XGA, 1024 x 768 at 60 Hz (65 MHz pixel clock, 48.36 kHz line
  rate).
* Both EF9345 display modes:
  * 40 x 25 characters, each character cell expanded to 24 pixels (3 x 8);
  * 80 x 25 characters, each character cell expanded to 12 pixels (2 x 6).
* Both modes produce a 960 x 750 active area (each character is displayed over
  30 scan lines), which preserves the original aspect ratio.
* Character sets G0, G10, G11, G20 and G21, user-defined G'0, G'10 and G'11 sets,
  bichrome and quadrichrome characters, double height and double width,
  underline, blink, conceal, reverse video, hardware cursor.
* Service row, YOR hardware vertical scrolling, PAT/MAT/TGS/DOR/ROR registers,
  insert (overlay) output.
* Both processor buses: Motorola (Alice, MC6803) and Intel (VG5000, Z80).
* Simultaneous CPU and video accesses to the VRAM, thanks to dual-port block
  RAMs.

## Supported commands

| Command | Description |
|---|---|
| IND | Indirect register access |
| VSM / VRM | VBLANK masking set / reset (status bit S2) |
| CLF / CLG | Clear page, 24-bit / 16-bit format |
| KRF / KRG | Character read or write, 24-bit / 16-bit format (40 columns) |
| KRL | Character read or write, 12-bit format (80 columns) |
| OCT | Private memory byte read or write |
| MVB / MVD / MVT | Single, double and triple buffer move |
| INY | Increment Y |
| NOP | No operation |

Not implemented: **KRC**, **KRV**, **KRE**, **EXP** and **CMP**. They are not
known to be used by existing Alice, VG5000 or common EF9345 software.

## Differences from the original chip

* The VRAM is limited to **8 KB** instead of 16 KB.
* The core requires a **130 MHz** clock, imposed by the XGA video pipeline.
* The video output is VGA-style (separate RGB and active-low H/V sync) instead
  of the original television timing.
* The display uses a filtered copy of the MAT register, which takes a new value
  only after 63 µs of stability: short spurious MAT writes made by the VG5000
  ROM no longer show in the margins of the XGA picture.

## Repository layout

```
rtl/
  EF9345.vhd             Top level
  EF9345_Controller.vhd  Video controller and command processor
  CharactersDecoder.vhd  Character generator and attributes
  EF9345_Defines.vhd     Constants (timings, registers, commands, colours)
  VRAM.vhd               Dual-port VRAM (2 x BRAM_TDP_MACRO + 3 line RAMs)
  RAM64X8.vhd            64 x 8 distributed RAM (RAM64X2S primitives)
rom/
  README.md              The character ROMs to provide (not included)
doc/
  EF9345 core - operation.pdf   Detailed description of the core
```

## Top-level interface

| Port | Dir | Description |
|---|---|---|
| `Clk` | in | 130 MHz clock |
| `CS_n` | in | Chip select, active low |
| `AS` | in | Address strobe (latched on the falling edge) |
| `DS` | in | Data strobe |
| `RW` | in | Read/write (`'1'` = read) |
| `Data_In[7:0]` | in | Multiplexed AD bus, CPU to EF9345 |
| `Data_Out[7:0]` | out | Multiplexed AD bus, EF9345 to CPU |
| `RED`, `GREEN`, `BLUE` | out | Pixel colour, one bit per component |
| `H_Sync_n`, `V_Sync_n` | out | Horizontal and vertical sync, active low |
| `Overlay` | out | Insert (overlay) signal, pin I of the EF9345 |
| `HP` | out | 32.5 MHz clock output |

As on the original chip, the EF9345 is selected when the auto-selection nibble
ASN equals `2` and `CS_n` is low on the falling edge of `AS`.

## ROMs not included

The character generator needs two ROMs containing the original Thomson
character sets. They are **not distributed** in this repository and are
ignored by Git (`.gitignore`). Two entities must be provided in the `work`
library (see `rom/README.md`):

| Entity | File | Size | Ports | Content |
|---|---|---|---|---|
| `ROMCHAR0` | `ROMCHAR0.VHD` | 2048 x 8 | `CLK`, `ADDR[10:0]`, `DO[7:0]` | G0 (`$000`-`$4FF`) and G10 (`$500`-`$77F`) |
| `ROMCHAR1` | `ROMCHAR1.VHD` | 512 x 8 | `CLK`, `ADDR[8:0]`, `DATA[7:0]` | G11 (`$000`-`$13F`), G20 (`$140`-`$18F`) and the G10 reconstruction mask (`$190`) |

Each character is stored as 10 consecutive bytes, one per scan line; reads are
synchronous.

## Requirements

* AMD Vivado, 7-series device (developed on an Artix-7 XC7A35T).
* Libraries `UNISIM` and `UNIMACRO` (`BRAM_TDP_MACRO`, `RAM64X2S`).

## License

Copyright D. Laurens.

This source describes Open Hardware and is licensed under the
**CERN-OHL-S v2** (see `LICENSE`).
