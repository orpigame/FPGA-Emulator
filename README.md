# Dragon 32 on FPGA

Emulation of the **Dragon 32** home computer (Dragon Data, 1982) on a Digilent
**Basys 3** board (AMD Artix-7 XC7A35T). Developer: **D. Laurens**.

The machine is entirely described in VHDL: a Motorola **6809** processor, the
**MC6883 SAM** (address multiplexer and clock generator), the **MC6847 VDG**
(video display generator), two **MC6821 PIAs**, the 32 KB of RAM, a PS/2
keyboard, a **USB mouse used as the joystick**, the sound output and a serial
link that replaces the tape recorder. The picture is produced in VGA
640 x 480 at 60 Hz on a VGA monitor.

> **ROMs not included.** The Dragon 32 system ROM, the debug monitor ROM and
> the MC6847 character ROM are **not distributed** in this repository. The
> project cannot be rebuilt without them. See
> [ROMs not included](#roms-not-included) below.

## Documentation

The operation and timing of the SAM and of the VDG are described in detail
(architecture, clocks, E clock and R0/R1 speeds, VGA timing, display modes,
video address counter, sync detection, look-ahead on the video address,
interrupts, differences from the original machine, verification), on the
documentation website: https://orpigame.github.io/FPGA-Emulator/dragon32/
(branch `gh-pages`, folder `dragon32/`).

## Contents

```
Dragon32/
  sources/
    Top_Level.vhd          Top level of the Dragon 32
    SAM.vhd                MC6883 SAM: E clock, video counter, S2..S0 decoding
    AddressDecoder.vhd     Memory and I/O address decoding
    ClockGen.vhd           Clock generation (MMCM): 100 MHz -> 50 MHz
    RAM.VHD                32 KB dual-port RAM (video port + CPU port)
  CmodA7_Master.xdc        Pin and clock constraints for the Basys 3
  SIMU/Top_level_Tb.vhd    Simulation test bench
  SIMU/*.wcfg              Simulation waveform configurations
VHDL core/
  MC6809/cpu09.vhd         6809 processor (John E. Kent, see below)
  MC6821/PIA_MC6821.vhd    MC6821 PIA
  MC6847/                  MC6847 VDG (VGA output)
  PS2/                     PS/2 keyboard interface and Dragon keyboard matrix
  UART/                    Serial link used for tape loading
  Mouse_Controller.vhd     PS/2 mouse receiver (3- or 4-byte packets)
  define.vhd               Common constants
bitstream/
  Dragon32.bit             Ready-to-load bitstream for the Basys 3
```

## Features

* **6809 CPU** at 0.89 MHz, or 1.79 MHz with the SAM speed-up pokes:
  address-dependent speed (`POKE 65495,0`, R0) and full fast speed
  (`POKE 65497,0`, R1), with the video behaviour of the original machine in
  R1 mode.
* **SAM MC6883**: video modes V2..V0, video page F6..F0 (512-byte steps),
  speed bits R1/R0, S2..S0 decoding of the type 0 memory map. The SAM keeps
  its own copy of the video counter and follows the DA0 output of the VDG, as
  on the original board.
* **VDG MC6847**: all modes — alphanumeric with reverse video, semigraphics 4
  and 6, CG1, RG1, CG2, RG2, CG3, RG3, CG6 and RG6 — with both colour sets
  (CSS). Each VDG dot becomes 2 x 2 VGA pixels: the 256 x 192 picture is shown
  as a centred 512 x 384 window, with the border colour of the mode.
* **Video interrupts**: HS (line, 15.6 kHz) on PIA0 CA1 and FS (field) on
  PIA0 CB1.
* **PS/2 keyboard** translated into the Dragon keyboard matrix.
* **USB mouse** used as the right joystick (see [Mouse](#mouse)).
* **Sound**: 6-bit DAC and single-bit sound, output on one pin for a buzzer.
* **Tape loading over the USB serial link**: the tape routines of the system
  ROM are redirected to a small UART, and `.CAS` files are sent from the PC
  with **K7TapeRecorder** (branch `main`, `tools/K7TapeRecorder/`).

## Target board: Digilent Basys 3

| Item | Characteristics |
|---|---|
| FPGA | AMD (Xilinx) **Artix-7 XC7A35T-1CPG236C** |
| Board clock | 100 MHz oscillator (pin W5) |
| Internal clocks | 50 MHz system clock (MMCM); 25 MHz VGA pixel clock; E = 0.89 / 1.79 MHz for the CPU |
| Memory used | 32 KB RAM, 16 KB system ROM and the character ROM, all in block RAM |
| Power and programming | Micro-USB port, which also provides the serial link with the PC |
| Development tool | AMD Vivado 2024.1 |

The constraints file keeps the name `CmodA7_Master.xdc`, but its pins are
those of the **Basys 3**.

## Connections

| Connector | Board pin | FPGA pin | Signal | Function |
|---|---|---|---|---|
| **USB host** (USB HID) | — | C17 / B17 | `SCLK_Mouse` / `Dout_Mouse` | USB mouse, seen as a PS/2 mouse |
| Pmod **JC** | JC1 | K17 | `Ps2_Data` | PS/2 keyboard data |
| Pmod **JC** | JC3 | N17 | `Ps2_Clk` | PS/2 keyboard clock |
| Pmod **JC** | JC5 / JC6 | — | GND / VCC 3.3 V | PS/2 module supply |
| Pmod **JA** | JA1 | J1 | `Tone` | Buzzer |
| Pmod **JA** | JA5 or JA11 | — | GND | Buzzer ground |
| **SW0** switch | — | V17 | `sw0` | Sound on (1) / off (0) |
| **SW1** switch | — | V16 | `sw1` | Joystick (mouse) on (1) / off (0) |
| **BTNC** push button (centre) | — | U18 | `Reset` | Reset |
| **VGA** | — | see below | `rgb`, `VGA_HSYNC_n`, `VGA_VSYNC_n` | Monitor |
| **Micro-USB** (USB-UART bridge) | — | A18 / B18 | TX / RX | Tape loading from the PC |
| Clock | — | W5 | `Clk` | 100 MHz |

### PS/2 keyboard (Pmod JC)

The keyboard is connected through a **PS/2 Pmod module** plugged into pins
**JC1 to JC6**, with the FPGA internal pull-ups enabled on both lines. Special
keys of the Dragon:

| Dragon key | PC key |
|---|---|
| BREAK | Esc |
| CLEAR | Backspace |
| ENTER | Enter |
| Arrows | Arrow keys |
| SHIFT | Left or right Shift |

### Reset

The **centre push button (BTNC)** resets the clock manager: the whole machine
is held in reset until the clock is locked again, then restarts.

### VGA output

The picture is **VGA, 640 x 480 at 60 Hz** (25 MHz pixel clock, 31.25 kHz
line rate, negative sync pulses).

| Signal | FPGA pins |
|---|---|
| Red (4 bits) | G19, H19, J19, **N19** |
| Green (4 bits) | J17, H17, G17, **D17** |
| Blue (4 bits) | N18, L18, K18, **J18** |
| Horizontal sync | P19 |
| Vertical sync | R19 |

The VDG produces one bit per colour: it is carried by the most significant
bit of each component (in bold). The three other bits are held at 1, so a
component that is off is at 7/15 of full scale.

### Serial link (micro-USB)

The micro-USB port includes a USB-UART bridge, used to replace the tape
recorder. The UART sits at **$FFEC-$FFEF** (command, status, receive,
transmit). Settings: **115,200 baud, 8 data bits, no parity, 2 stop bits**.
Before each byte, the machine sends the request `$AA`, and K7TapeRecorder
answers with the next byte: no byte is lost. Set the latency timer of the
USB serial port to 1 ms on the PC (see branch `main`).

* Pin A18: transmit (FPGA to PC).
* Pin B18: receive (PC to FPGA).

## Mouse

A **USB mouse** is plugged into the **USB host connector** of the Basys 3.
The board microcontroller presents it to the FPGA as a PS/2 mouse, on pins
C17 (clock) and B17 (data). `Mouse_Controller.vhd` receives the packets
(3 bytes, or 4 for wheel mice) and checks the start bits and the parity; a
1 ms timeout resynchronises the reception between two packets.

The mouse **replaces the right joystick** of the Dragon:

* **Position.** The Dragon reads a joystick axis by comparing the output of
  its 6-bit DAC (PIA1 PA7..PA2) with the axis voltage; the result is read on
  PA7 of PIA0. In the FPGA, each axis is a 6-bit value (0 to 63, centre 32 at
  reset): every mouse packet adds the movement divided by 4, clamped between
  0 and 63. The comparator output is computed from this value for the axis
  selected by the analogue multiplexer (MUXA, MUXB = CA2, CB2 of PIA0). The
  BASIC `JOYSTK(0)` and `JOYSTK(1)` functions therefore return the mouse
  position, moving up decreasing the vertical value as with a real joystick.
* **Buttons.** The left button is the fire button of the right joystick, the
  right button the fire button of the left joystick.
* **Switch SW1** turns the joystick input on; with SW1 off, the comparator
  always answers 1.

## ROMs not included

The following files contain copyrighted ROM contents. They are **not
distributed** and are ignored by Git (`.gitignore`). To rebuild the project,
provide them yourself at these locations, with these entities:

| File | Entity | Ports | Content |
|---|---|---|---|
| `Dragon32/sources/ROM.VHD` | `ROM` | `CLK`, `ADDR[13:0]`, `DO[7:0]` | Dragon 32 system ROM, $8000-$BFFF (16 KB), with the tape routines redirected to the UART |
| `Dragon32/sources/ROM_MONITOR.VHD` | `ROM_MONITOR` | `A[7:0]`, `O[7:0]` | Debug monitor at $C000 (256 bytes, cartridge area) |
| `VHDL core/MC6847/VDU_ROM.VHD` | `VDU_ROM` | `CLK`, `ADDR[8:0]`, `DATA[7:0]` | MC6847 character generator: 64 characters x 8 rows |

Reads of `ROM` and `VDU_ROM` are synchronous (one clock cycle of latency);
`ROM_MONITOR` is asynchronous. The monitor is not needed to start the BASIC:
if you do not have it, an entity returning `$FF` is enough.

The system ROM used by the bitstream is the original Dragon 32 ROM, modified
in four places ($B946-$B948, $BDAE-$BDC7, $BDE7-$BDFA, $BE12-$BE1E) so that
the tape routines exchange bytes with the UART instead of the cassette
interface.

## Building

1. Create an AMD Vivado project for the part **xc7a35tcpg236-1**.
2. Add all the VHDL files of `Dragon32/sources` and `VHDL core`, plus the
   three ROM files listed above.
3. Add the constraints file `Dragon32/CmodA7_Master.xdc`. Besides the pins, it
   declares the generated clocks `vga_clk` (VDG pixel clock) and `cpu_clk`
   (E clock), so that all the paths between clock domains are timed.
4. Set `Top_Level` as the top module, then generate the bitstream.

## Using the bitstream

Load `bitstream/Dragon32.bit` with the Vivado Hardware Manager, with the VGA
monitor, the PS/2 keyboard, the USB mouse and the buzzer connected as
described above. Set **SW0** to hear the sound and **SW1** to use the mouse as
the joystick. Programs in tape format (`.CAS`) are loaded from the PC with
**K7TapeRecorder** (`CLOAD` or `CLOADM` on the Dragon).

## Third-party code

`VHDL core/MC6809/cpu09.vhd` is the 6809 core by John E. Kent (OpenCores,
System09 project), distributed under the **GNU General Public License**,
version 3 or later. Its header and license notice are kept unchanged.

## License

Copyright D. Laurens, except the third-party code above, which keeps its own
license. See `LICENSE` (CERN-OHL-S v2).
