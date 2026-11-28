# ColecoVision on FPGA

Emulation of the **ColecoVision** games console (Coleco, 1982) on a Digilent
**Basys 3** board (AMD Artix-7 XC7A35T). Developer: **D. Laurens**.

The console is entirely described in VHDL: a **Z80** processor, the
**Texas Instruments TMS9928A** video display processor (VDP) with its 16 KB of
video memory, the **SN76489** sound generator, the BIOS, the 1 KB of RAM and
a 32 KB cartridge memory. A PS/2 keyboard replaces the controller, and the
cartridges are loaded from a PC over the serial link. The picture is produced
in VGA 640 x 480 at 60 Hz on a VGA monitor.

> **BIOS not included.** The ColecoVision BIOS ROM is **not distributed** in
> this repository, nor any cartridge. The project cannot be rebuilt without the
> BIOS. See [ROM not included](#rom-not-included) below.

## Documentation

The operation and timing of the TMS9928A VDP are described in detail
(architecture, clocks, VGA timing and screen layout, CPU interface and
read-ahead buffer, video memory tables, display modes including the
undocumented ones, line computation, sprites, early clock, fifth-sprite and
coincidence flags, palette, frame interrupt, differences from the original
chip, verification), on the documentation website:
https://orpigame.github.io/FPGA-Emulator/colecovision/
(branch `gh-pages`, folder `colecovision/`).

## Contents

```
Colecovision/
  sources/
    Top_Level.vhd                Top level of the ColecoVision
    ClockGen.vhd                 Clock generation (MMCM): 100 MHz -> 50 MHz
    Configuration_Cartridge.vhd  Cartridge loader: serial link -> cartridge memory
    CART.VHD                     32 KB cartridge memory (empty, loaded at run time)
    RAM.VHD                      1 KB system RAM
  CmodA7_Master.xdc              Pin and clock constraints for the Basys 3
  SIMU/Top_level_Tb.vhd          Simulation test bench
  SIMU/Top_Level_tb_behav.wcfg   Simulation waveform configuration
VHDL core/
  TMS9928A/                      TMS9928A VDP (VGA output), video RAM, line buffer
  T80/                           Z80 processor (Daniel Wallner, see below)
  SN76489/SN76489.vhd            SN76489 sound generator
  PS2/                           PS/2 keyboard interface and controller emulation
  UART/                          Serial receiver used by the cartridge loader
  define.vhd                     Common constants
bitstream/
  Colecovision.bit               Ready-to-load bitstream for the Basys 3
```

## Features

* **Z80 CPU** at 3.57 MHz (50 MHz / 14), with one wait state on every M1
  cycle, as on the original board.
* **Memory map**: BIOS $0000-$1FFF (8 KB), RAM $6000-$7FFF (1 KB, mirrored),
  cartridge $8000-$FFFF (32 KB). I/O ports: $80-$9F and $C0-$DF controller
  mode, $A0-$BF VDP, $E0-$FF sound (write) and controller (read).
* **TMS9928A VDP**: registers R0 to R7 and status register, two-byte address
  protocol with read-ahead buffer; Graphic I, Graphic II, multicolour and text
  modes, plus the undocumented combinations; 32 sprites, four per line,
  8 x 8 or 16 x 16, magnified or not, with the early clock bit, the
  fifth-sprite flag and the coincidence flag; frame interrupt on the Z80 NMI.
  Each TMS dot becomes 2 x 2 VGA pixels: the 256 x 192 picture is shown as a
  centred 512 x 384 window, surrounded by the backdrop colour and a white
  frame.
* **SN76489 sound generator** on I/O ports $E0-$FF, output on one pin for a
  buzzer.
* **PS/2 keyboard** used as the controller (joystick, two fire buttons and
  keypad).
* **Cartridge loading over the USB serial link**: the cartridge image
  (`.ROM` or `.BIN`) is sent from the PC with **K7TapeRecorder** (branch
  `main`, `tools/K7TapeRecorder/`).

## Target board: Digilent Basys 3

| Item | Characteristics |
|---|---|
| FPGA | AMD (Xilinx) **Artix-7 XC7A35T-1CPG236C** |
| Board clock | 100 MHz oscillator (pin W5) |
| Internal clocks | 50 MHz system clock (MMCM); 25 MHz VGA pixel clock for the VDP; 3.57 MHz for the Z80 |
| Memory used | 8 KB BIOS, 1 KB RAM, 32 KB cartridge, 16 KB video RAM and the line buffer, all in block RAM |
| Power and programming | Micro-USB port, which also provides the serial link with the PC |
| Development tool | AMD Vivado 2024.1 |

The constraints file keeps the name `CmodA7_Master.xdc`, but its pins are
those of the **Basys 3**.

## Connections

| Connector | Board pin | FPGA pin | Signal | Function |
|---|---|---|---|---|
| Pmod **JC** | JC1 | K17 | `Ps2_Data` | PS/2 keyboard data |
| Pmod **JC** | JC3 | N17 | `Ps2_Clk` | PS/2 keyboard clock |
| Pmod **JC** | JC5 / JC6 | — | GND / VCC 3.3 V | PS/2 module supply |
| Pmod **JA** | JA1 | J1 | `Tone` | Buzzer |
| Pmod **JA** | JA5 or JA11 | — | GND | Buzzer ground |
| **BTNC** push button (centre) | — | U18 | `Reset` | Reset |
| **VGA** | — | see below | `rgb`, `VGA_HSYNC`, `VGA_VSYNC` | Monitor |
| **Micro-USB** (USB-UART bridge) | — | B18 | RX | Cartridge loading from the PC |
| Clock | — | W5 | `Clk` | 100 MHz |

### Controller (PS/2 keyboard on Pmod JC)

The keyboard is connected through a **PS/2 Pmod module** plugged into pins
**JC1 to JC6**, with the FPGA internal pull-ups enabled on both lines. It
emulates controller 1:

| Controller | PC key |
|---|---|
| Joystick | Arrow keys |
| Left fire button | Z or W |
| Right fire button | A or Q |
| Keypad 0, 1, 3, 5, 7, 9 | Numeric keypad 0, 1, 3, 5, 7, 9 |
| Keypad `*` and `#` | Numeric keypad `*` and `/` |
| Extra codes $8 and $4 | E and R |

Z/W and A/Q make the controller usable with both AZERTY and QWERTY
keyboards. Keys 2, 4, 6 and 8 of the numeric keypad send the same scan codes
as the arrows, and therefore move the joystick.

### Reset

The **centre push button (BTNC)** resets the clock manager: the whole console
is held in reset until the clock is locked again, then restarts on the BIOS.

### VGA output

The picture is **VGA, 640 x 480 at 60 Hz** (25 MHz pixel clock, 31.25 kHz
line rate, negative sync pulses).

| Signal | FPGA pins |
|---|---|
| Red (4 bits) | G19, H19, J19, N19 |
| Green (4 bits) | J17, H17, G17, D17 |
| Blue (4 bits) | N18, L18, K18, J18 |
| Horizontal sync | P19 |
| Vertical sync | R19 |

The VDP produces 4 bits per component: the 16 colours of the TMS9928A
palette.

### Cartridge loading (micro-USB)

The micro-USB port includes a USB-UART bridge. Its receive line (pin B18)
goes to a small UART, **115,200 baud, 8 data bits, no parity, 2 stop bits**,
which writes the received bytes into the cartridge memory:

1. Without a cartridge, the console starts on the BIOS screen, which asks to
   insert a cartridge.
2. With **K7TapeRecorder**, open the cartridge image (`.ROM` or `.BIN`) and
   send it. Its first byte ($55 or $AA, the header of every ColecoVision
   cartridge) holds the Z80 in reset and starts the writing at $8000.
3. When no byte has been received for 5 ms, the transfer is over: the VDP is
   reset and the Z80 restarts. The BIOS finds the cartridge and starts the
   game.

## ROM not included

The ColecoVision BIOS contains copyrighted code. It is **not distributed** and
is ignored by Git (`.gitignore`), as are cartridge images. To rebuild the
project, provide it yourself at this location, with this entity:

| File | Entity | Ports | Content |
|---|---|---|---|
| `Colecovision/sources/ROM.VHD` | `ROM` | `CLK`, `ADDR[12:0]`, `DO[7:0]` | ColecoVision BIOS, $0000-$1FFF (8 KB) |

The read is synchronous (one clock cycle of latency, clocked by the Z80
clock). The cartridge memory (`CART.VHD`), the system RAM and the video RAM
are published: they contain no data.

## Building

1. Create an AMD Vivado project for the part **xc7a35tcpg236-1**.
2. Add all the VHDL files of `Colecovision/sources` and `VHDL core`, plus the
   BIOS file listed above.
3. Add the constraints file `Colecovision/CmodA7_Master.xdc`. Besides the
   pins, it declares the generated clocks `vdp_clk` (VDP pixel clock) and
   `cpu_clk` (Z80 clock), so that all the paths between clock domains are
   timed.
4. Set `Top_Level` as the top module, then generate the bitstream.

## Using the bitstream

Load `bitstream/Colecovision.bit` with the Vivado Hardware Manager, with the
VGA monitor, the PS/2 keyboard and the buzzer connected as described above.
Then send a cartridge image from the PC with **K7TapeRecorder**.

## Third-party code

`VHDL core/T80/` is the T80 Z80 core by Daniel Wallner (OpenCores), in the
version maintained by MikeJ (FPGAArcade). It is distributed under a
**BSD-style license**: redistribution in source and synthesized forms is
permitted provided the copyright notice and the conditions are kept. Its
headers and license notice are kept unchanged.

## License

Copyright D. Laurens, except the third-party code above, which keeps its own
license. See `LICENSE` (CERN-OHL-S v2).
