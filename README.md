# Micronique Hector computers on FPGA

Emulation of the five **Micronique Hector** home computers (France, 1980s) on
a Digilent **Basys 3** board (AMD Artix-7 XC7A35T): **Hector I**,
**Hector HR+**, **Hector HRX**, **Hector MX40** and **Hector MX80**.
Developer: **D. Laurens**.

Each machine is entirely described in VHDL: a **Z80** processor, the memory
map and bank switching of the machine, a single **video controller (VDU)**
shared by the five machines that adapts to every Hector display mode, the
**Texas Instruments SN76477** complex sound generator with its switched
components, the 1-bit sound, a PS/2 keyboard that also emulates the two
joysticks, and a serial link with the PC that replaces the tape recorder.
The picture is produced in VGA 640 x 480 at 60 Hz on a VGA monitor.

> **ROMs not included.** The Hector system ROMs (and the debug ROM of the
> Hector I) are **not distributed** in this repository. The projects cannot be
> rebuilt without them. See [ROMs not included](#roms-not-included) below.

## Documentation

The operation of the video controller (VDU) is described in detail, machine by
machine (VGA timing, the three display modes and their framing, video memory
layout and serialisation, vertical zoom, colour registers and half-tone,
border, use of the VDU by each machine, verification by simulation, timing
analysis, review and corrections), on the documentation website:
https://orpigame.github.io/FPGA-Emulator/micronique/
(branch `gh-pages`, folder `micronique/`).

The sound section is described on a second page (Hector wiring of the SN76477
read on the schematic, its 16 control bits and switched components, model of
the SLF, VCO, noise, mixer, envelopes and output stage, VHDL implementation,
1-bit sound and buzzer output, verification), with the simulated sounds to
listen to: https://orpigame.github.io/FPGA-Emulator/micronique/sound/
(branch `gh-pages`, folder `micronique/sound/`).

## Contents

```
Hector I/                        One folder per machine, same layout:
  source/
    Top_Level.vhd                Top level of the machine
    AddressDecoder.vhd           Memory map and I/O decoding
    RAM.VHD                      RAM (empty)
    VRAM.VHD                     Video RAM (empty, not on the Hector I)
  CmodA7_Master.xdc              Pin and clock constraints for the Basys 3
  SIMU/Top_level_Tb.vhd          Simulation test bench
Hector HRP/                      Hector HR+
Hector HRX/
Hector MX40/
Hector MX80/
VHDL core/                       Shared by the five machines
  VDU.vhd                        Video controller (BR, HR and 80-column modes)
  Basys3Converter.vhd            R, G, B + half-tone -> 12-bit VGA of the Basys 3
  SN76477/SN76477.vhd            SN76477 sound generator model
  SN76477/HectorSound.vhd        Hector sound section: control latches, switched
                                 components, 1-bit sound, buzzer output
  Z80/                           T80 Z80 processor (Daniel Wallner, see below)
  PS2/                           PS/2 keyboard, Hector keyboard matrix and joysticks
  UART/                          Serial link used for tape loading
  ClockGen.vhd                   Clock generation (MMCM): 100 MHz -> 50 MHz
  define.vhd                     Common constants
bitstream/
  Hector1.bit                    Ready-to-load bitstreams for the Basys 3,
  HectorHRplus.bit               one per machine
  HectorHRX.bit
  HectorMX40.bit
  HectorMX80.bit
```

## The five machines

| Machine | Display modes | Z80 | Memory map | Specific features |
|---|---|---|---|---|
| **Hector I** | BR (low resolution) 112 x 77, 4 colours | 1.786 MHz | ROM $0000-$0FFF, RAM $4000-$7FFF (video memory at $4000-$499F), debug ROM $8000-$81FF | — |
| **Hector HR+** | BR and HR (high resolution) 240 x 224, 4 colours | 1.786 MHz in BR, 5 MHz in HR | ROM $0000-$3FFF, BR video RAM $4000-$7FFF, RAM $8000-$BFFF, HR video RAM $C000-$FFFF | Two video memories; mode chosen by writes at $0800 / $0804 |
| **Hector HRX** | BR and HR | 1.786 / 5 MHz | as HR+, with $C000-$FFFF paged between video RAM and program RAM | 48 KB of user RAM; mode and page chosen by writes at $0800-$080C |
| **Hector MX40** | BR and HR | 1.786 / 5 MHz | as HRX | Three 16 KB ROM pages (BASIC 3X, system, ASSEMBLEX / MONITRIX) chosen by I/O ports $40, $41, $44 |
| **Hector MX80** | HR and 80 columns 480 x 224, 2 colours | 5 MHz | ROM pages $0000-$3FFF, RAM $4000-$BFFF, paged video RAM $C000-$FFFF | ROM pages on ports $40, $41, $42; 80 columns on ports $49 / $4B, HR on port $41 |

On every machine, the colour registers are at $1000 (A) and $1800 (B), the
keyboard at $3800-$3806, the joysticks at $3807 and the serial link at
$3001-$3003.

## Features

* **Z80 CPU** (T80 core) at 1.786 MHz or 5 MHz, generated from the 50 MHz
  clock and switched with the display mode, as on the original machines.
* **One video controller for all the machines** (`VHDL core/VDU.vhd`): BR
  mode 112 x 77 (zoom 4 x 5), HR mode 240 x 224 (zoom 2 x 2) and 80-column
  mode 480 x 224 (zoom 1 x 2), four colours chosen by the two colour
  registers, half-tone, centred window with a black border on a VGA
  640 x 480 picture at 60 Hz.
* **SN76477 sound generator**: the 16 control bits written at $2000 / $2800
  switch the chip's resistors and capacitors exactly as on the Hector
  schematic (SLF, VCO, noise and its filter, mixer, envelopes, attack and
  decay, one-shot), plus the **1-bit sound** of bit 7 of $1800. The output is a
  1-bit sigma-delta signal at 50 MHz for a passive buzzer.
* **Frame interrupt**: one interrupt per frame, from the VGA vertical sync
  (60 Hz instead of the original 50 Hz).
* **PS/2 keyboard** (French AZERTY layout) converted to the Hector keyboard
  matrix, with the two joysticks, their fire buttons and potentiometers
  emulated on the keyboard.
* **Tape loading over the USB serial link** with **K7TapeRecorder** (branch
  `main`, `tools/K7TapeRecorder/`), which reads Hector `.K7` tapes.

## Target board: Digilent Basys 3

| Item | Characteristics |
|---|---|
| FPGA | AMD (Xilinx) **Artix-7 XC7A35T-1CPG236C** |
| Board clock | 100 MHz oscillator (pin W5) |
| Internal clocks | 50 MHz system clock (MMCM); 25 MHz VGA pixel clock (VDU); 1.786 or 5 MHz for the Z80 |
| Memory used | ROMs, RAM and video RAM in block RAM |
| Power and programming | Micro-USB port, which also provides the serial link with the PC |
| Development tool | AMD Vivado 2024.1 |

The constraints files keep the name `CmodA7_Master.xdc`, but their pins are
those of the **Basys 3**. They also declare the two clocks generated by
flip-flops, `cpu_clk` (Z80) and `vga_clk` (VDU), so that all the paths between
clock domains are timed.

## Connections

| Connector | Board pin | FPGA pin | Signal | Function |
|---|---|---|---|---|
| Pmod **JC** | JC1 | K17 | `Ps2_Data` | PS/2 keyboard data |
| Pmod **JC** | JC3 | N17 | `Ps2_Clk` | PS/2 keyboard clock |
| Pmod **JC** | JC5 / JC6 | — | GND / VCC 3.3 V | PS/2 module supply |
| Pmod **JA** | JA1 | J1 | `Tone` | Passive buzzer (SN76477 and 1-bit sound) |
| Pmod **JA** | JA5 or JA11 | — | GND | Buzzer ground |
| **BTNC** push button (centre) | — | U18 | `Rst` | Reset |
| **LD0** | — | U16 | `LED` / `LED0` | Activity of joystick 0 |
| **LD1** | — | E19 | `LED1` | HR mode (not on the Hector I) |
| **VGA** | — | see below | `rgb`, `VGA_HSYNC_n`, `VGA_VSYNC_n` | Monitor |
| **Micro-USB** (USB-UART bridge) | — | B18 / A18 | RX / TX | Tape loading and saving from / to the PC |
| Clock | — | W5 | `Clk` | 100 MHz |

### Keyboard and joysticks (PS/2 keyboard on Pmod JC)

The keyboard is connected through a **PS/2 Pmod module** plugged into pins
**JC1 to JC6**, with the FPGA internal pull-ups enabled on both lines. The
keys are converted to the Hector keyboard matrix (French AZERTY layout). Some
keys have a special role:

| Hector function | PC key |
|---|---|
| BREAK (resets the machine) | Esc |
| SHIFT / CTRL | Shift / left Ctrl |
| Joystick 0: left, right, up, down | Arrow keys |
| Joystick 0: fire button | Right Ctrl |
| Joystick 0: potentiometer left / right | F1 / F2 |
| Joystick 1: left, right, up, down | Numeric keypad 4, 6, 8, 2 (Num Lock off) |
| Joystick 1: fire button | Numeric keypad Enter |
| Joystick 1: potentiometer left / right | F11 / F12 |

### Reset

The **centre push button (BTNC)**, or the **Esc** key, resets the clock
manager: the whole machine is held in reset until the clock is locked again,
then restarts on its ROM.

### VGA output

The picture is **VGA, 640 x 480 at 60 Hz** (25 MHz pixel clock, negative sync
pulses). The Hector picture is shown in a centred window (448 x 385 pixels in
BR, 480 x 448 in HR and 80 columns), surrounded by a black border and a yellow
area.

| Signal | FPGA pins |
|---|---|
| Red (4 bits) | G19, H19, J19, N19 |
| Green (4 bits) | J17, H17, G17, D17 |
| Blue (4 bits) | N18, L18, K18, J18 |
| Horizontal sync | P19 |
| Vertical sync | R19 |

The VDU produces one bit per component plus a half-tone signal: full level
drives the 4 bits of a component, half-tone only the two middle bits.

### Sound

The SN76477 output and the 1-bit sound are summed, high-pass filtered at
19 Hz (the coupling capacitors of the original loudspeaker), then turned into
a 1-bit pulse-density signal at 50 MHz on pin **JA1**. A **passive buzzer**
between JA1 and ground filters it by itself.

### Tape loading (micro-USB)

The micro-USB port includes a USB-UART bridge. Its lines (pins B18 and A18) go
to a small UART, **115,200 baud, 8 data bits, no parity, 2 stop bits**, seen by
the Z80 at $3001 (status), $3002 (received data) and $3003 (data to send). The
cassette routines of the ROMs are patched to use it (see below): the machine
asks for each byte by sending $AA, and the PC answers with the next byte of
the tape.

Loading a tape works as on the other machines of the project:

1. With **K7TapeRecorder**, select the serial port of the board
   (**Port COM**), then open the Hector tape (`.K7`) with **File > Open**.
2. On the Hector, start the tape load as on the original machine.
3. Click **Next file** to send the tape. A progress bar follows the transfer.

## ROMs not included

The Hector ROMs contain copyrighted code. They are **not distributed** and are
ignored by Git (`.gitignore`). To rebuild a machine, provide its ROM files at
these locations, with these entities:

| Machine | File | Entity | Ports | Content |
|---|---|---|---|---|
| Hector I | `Hector I/source/ROM.VHD` | `ROM` | `CLK`, `ADDR[11:0]`, `DATA[7:0]` | Hector I ROM, $0000-$0FFF (4 KB), with the tape patches |
| Hector I | `Hector I/source/ROM_DBG.VHD` | `ROM_DBG` | `CLK`, `ADDR[8:0]`, `DATA[7:0]` | Debug ROM, $8000-$81FF (512 bytes), holding the tape receive routine at $8077 |
| Hector HR+ | `Hector HRP/source/ROM.VHD` | `ROM` | `CLK`, `ADDR[13:0]`, `DO[7:0]` | Hector 2HR+ ROM (16 KB), with the tape patches |
| Hector HRX | `Hector HRX/source/ROM.VHD` | `ROM` | `CLK`, `ADDR[13:0]`, `DO[7:0]` | Hector HRX ROM (16 KB), with the tape patches |
| Hector MX40 | `Hector MX40/source/MX40C_PAGE0.VHD` … `PAGE2.VHD` | `MX40C_PAGE0` … `MX40C_PAGE2` | `CLK`, `ADDR[13:0]`, `DO[7:0]` | The three 16 KB ROM pages; page 1 with the tape patches |
| Hector MX80 | `Hector MX80/source/MX80C_PAGE0.VHD` … `PAGE2.VHD` | `MX80C_PAGE0` … `MX80C_PAGE2` | `CLK`, `ADDR[13:0]`, `DO[7:0]` | The three 16 KB ROM pages; page 1 with the tape patches |

The reads are synchronous (one clock cycle of latency). The RAM and video RAM
files are published: they contain no data.

### Tape patches

The original cassette routines time the tape signal bit by bit. They are
replaced by routines that exchange bytes with the UART:

* **receive**: write $AA to $3003, wait for bit 5 of $3001 (transmitter
  empty), wait for bit 7 of $3001 (byte received), read $3002;
* **send**: write the byte to $3003, wait for bit 5 of $3001.

| Machine | Address | Bytes | Role |
|---|---|---|---|
| Hector I | $034F, $039A | `C3 77 80` | JP $8077 (receive routine in the debug ROM) |
| Hector I | $03B1, $03F8 | `C9` | RET |
| Hector I | $03E4 | `79 32 03 30 3A 01 30 E6 20 FE 20 20 F7 C9` | Send routine |
| Hector HR+ | $034F, $039A | `C3 A7 3F` | JP $3FA7 |
| Hector HR+ | $3FA7 | `3E AA 32 03 30 3A 01 30 E6 20 FE 20 20 F7 3A 01 30 E6 80 FE 80 20 F7 3A 02 30 C9` | Receive routine |
| Hector HR+ | $03B1, $03F8 | `C9` | RET |
| Hector HR+ | $03E4 | `C3 D0 3F` | JP $3FD0 |
| Hector HR+ | $3FD0 | `79 32 03 30 3A 01 30 E6 20 FE 20 20 F7 C9` | Send routine |
| HRX, MX40 page 1, MX80 page 1 | $02AF | `3A 01 30 E6 80 FE 80 20 F7 3A 02 30 C9 32 03 30 3A 01 30 E6 20 FE 20 20 F7 C9 3E AA CD BC 02 C3 AF 02` | Receive, send and send-then-receive routines |
| HRX, MX40 page 1, MX80 page 1 | $02DC, $02EB | `CD C9 02 4F C9` | Read one byte through the UART |
| HRX, MX40 page 1, MX80 page 1 | $03B2 | `C9` | RET |
| HRX, MX40 page 1, MX80 page 1 | $03CF | `79 C3 BC 02` | Send one byte through the UART |

## Building

1. Create an AMD Vivado project for the part **xc7a35tcpg236-1**, one per
   machine.
2. Add the VHDL files of the machine folder (`source/`) and of `VHDL core`,
   plus the ROM files listed above.
3. Add the constraints file of the machine (`CmodA7_Master.xdc`).
4. Set `Top_Level` as the top module, then generate the bitstream.

## Using the bitstreams

Load the bitstream of the machine (`bitstream/Hector1.bit`,
`HectorHRplus.bit`, `HectorHRX.bit`, `HectorMX40.bit` or `HectorMX80.bit`) with
the Vivado Hardware Manager, with the VGA monitor, the PS/2 keyboard and the
buzzer connected as described above. Then load the programs from the PC with
**K7TapeRecorder**.

## Project history

The project started about ten years ago and was completed on
**29 November 2026**.

* **November 2016: the Hector I.** The first files of the emulation date from
  22 November 2016. The Hector I reuses the building blocks of the Matra Alice
  emulation of 2015: the T80 Z80 core, the PS/2 keyboard interface and the
  UART.
* **January 2017: one video controller for every Hector.** The VDU, written
  on 26 January 2017, was designed from the start to serve all the machines:
  the low-resolution mode of the Hector I, then the high-resolution mode and
  the 80 columns of the MX80, with the colour logic of the original 74LS153
  multiplexers.
* **2017 - January 2018: the whole range.** The Hector HR+, HRX, MX40 and MX80
  followed on the Basys 3, with their bank switching and ROM pages, the MMCM
  clock generator (January 2018) and the ROMs converted to block RAM. The
  cassette routines of the ROMs were patched to load the programs over the
  serial link with K7TapeRecorder. Without an original machine to compare
  with, the SN76477 sound generator was deliberately left aside.
* **29 November 2026: completion.** The project was finished with, above all,
  **the sound**: the SN76477 was modelled block by block from the Texas
  Instruments data sheet and the measured model of MAME, with the component
  values read on the "HECTOR HRX - AUDIO" schematic, together with the 1-bit
  sound and an output for a passive buzzer; it was verified in simulation,
  then on the board. A few bugs were fixed on the way:
  * the cassette loads that restarted the machine after loading: the clocks
    generated by flip-flops were not declared, so Vivado did not check the
    paths between the Z80 and the 50 MHz blocks; they are now declared and
    all paths are timed;
  * the frame interrupt, which fired seven times per frame instead of once;
  * the page and resolution registers, now clocked by the Z80 clock instead of
    a clock made by the bus decoding; the address decoders of the MX40 and
    MX80 without latches; the MX80 resolution only changed by an `OUT`;
  * the VDU half-tone, now applied only to the colour that carries it, and a
    black border of the same width in every mode;
  * the left and right arrow keys, which no longer drove the joystick.

## Third-party code

`VHDL core/Z80/` is the T80 Z80 core by Daniel Wallner (OpenCores), in the
version maintained by MikeJ (FPGAArcade). It is distributed under a
**BSD-style license**: redistribution in source and synthesized forms is
permitted provided the copyright notice and the conditions are kept. Its
headers and license notice are kept unchanged.

## License

Copyright D. Laurens, except the third-party code above, which keeps its own
license. See `LICENSE` (CERN-OHL-S v2).
