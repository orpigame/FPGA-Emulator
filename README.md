# Matra Alice 32, Philips VG5000, Dragon 32, ColecoVision and Micronique Hector emulation on FPGA

## The project

This project brings back machines of the early 1980s: eight home computers
and a games console. Two French computers are built around the same display
processor, the **Thomson EF9345**:

* the **Matra Alice 32**, based on a Motorola **MC6803** microcontroller;
* the **Philips VG5000**, based on a **Z80**.

The third one, the **Dragon 32** (Dragon Data, 1982), is built around the
Motorola chip set of its time: a **6809** processor, the **MC6883 SAM**
(address multiplexer and clock generator) and the **MC6847 VDG** (video
display generator).

The fourth one, the **ColecoVision** (Coleco, 1982), is a games console built
around a **Z80**, the **Texas Instruments TMS9928A** video display processor
and the **SN76489** sound generator.

Finally, the French **Micronique Hector** range adds five computers: the
**Hector I**, **HR+**, **HRX**, **MX40** and **MX80**, built around a **Z80**,
a video controller made of standard logic on the original boards, and the
**Texas Instruments SN76477** complex sound generator.

Each machine is entirely described in VHDL and runs on a single FPGA board.
The EF9345 is a VHDL core written for this project: it reproduces the behaviour
of the original chip (AS/DS bus, registers R0 to R7, commands, character
attributes) and produces an **XGA 1024 x 768 at 60 Hz** picture, which can be
shown on any VGA monitor. The SAM and the VDG of the Dragon 32 are also VHDL
cores written for this project; the VDG produces a **VGA 640 x 480 at 60 Hz**
picture. The TMS9928A of the ColecoVision is a VHDL core written for this
project too, with a **VGA 640 x 480 at 60 Hz** picture, and so is the video
controller (VDU) shared by the five Hector machines, which adapts to every
Hector display mode on a **VGA 640 x 480 at 60 Hz** picture.

Around the processor and the display circuit, each machine has:

* its original ROM and its RAM, in the FPGA internal memory;
* a PS/2 keyboard, translated into the keyboard matrix of the machine;
* a buzzer for sound;
* a serial link with a PC, which replaces the tape recorder: programs in tape
  format (`.k7` or `.cas`) are sent from the PC.

The Dragon 32 also uses a **USB mouse as its joystick**. On the ColecoVision,
the PS/2 keyboard plays the part of the **controller**, and the serial link
loads the **cartridge** (`.rom` or `.bin` image). The Hector machines model
their **SN76477** sound generator from the original schematic, and emulate
their two joysticks on the keyboard.

## Repository branches

| Branch | Content |
|---|---|
| `main` | This presentation, the screenshots and the **K7TapeRecorder** tape loading tool (`tools/K7TapeRecorder/`) |
| `vdu` | The **EF9345** VHDL core and its documentation |
| `alice` | The **Matra Alice 32** project: VHDL sources, constraints, simulation and ready-to-load bitstream (`Alice32.bit`) |
| `vg5000` | The **Philips VG5000** project: VHDL sources, constraints, simulation and ready-to-load bitstream (`VG5000.bit`) |
| `dragon32` | The **Dragon 32** project: VHDL sources (6809, SAM, VDG, PIAs, mouse), constraints, simulation, ready-to-load bitstream (`Dragon32.bit`) |
| `colecovision` | The **ColecoVision** project: VHDL sources (Z80, TMS9928A, SN76489, cartridge loader), constraints, simulation, ready-to-load bitstream (`Colecovision.bit`) |
| `micronique` | The **Micronique Hector** projects (Hector I, HR+, HRX, MX40, MX80): VHDL sources (Z80, shared VDU, SN76477 sound generator), constraints, simulation, ready-to-load bitstreams (`Hector1.bit`, `HectorHRplus.bit`, `HectorHRX.bit`, `HectorMX40.bit`, `HectorMX80.bit`) |
| `gh-pages` | The documentation as a website, published with GitHub Pages: the **EF9345 core** (https://orpigame.github.io/FPGA-Emulator/), the **Dragon 32 SAM and VDG** (https://orpigame.github.io/FPGA-Emulator/dragon32/) the **ColecoVision TMS9928A VDP** (https://orpigame.github.io/FPGA-Emulator/colecovision/) the **Micronique VDU** (https://orpigame.github.io/FPGA-Emulator/micronique/) and the **Hector sound generator** (https://orpigame.github.io/FPGA-Emulator/micronique/sound/) |

> **ROMs not included.** The system ROMs of the computers (including the
> Hector ROMs), the ColecoVision BIOS, the EF9345 character ROMs and the MC6847
> character ROM contain
> copyrighted data: they
> are **not distributed** in this repository. Each branch lists the ROM files to
> provide, with their entity names and ports, in its own README.

## Project history

Developer: **D. Laurens**.

The project started more than ten years ago, in 2015, and grew in several
stages, separated by interruptions of months and sometimes years.

* **2015: the EF9345 core.** The first files date from March 2015; the video
  memory and the character generator follow in May 2015. The challenge was
  real: no public VHDL description of the EF9345 existed, so the circuit had
  to be rebuilt from the Thomson datasheet and from the behaviour of the
  original machines, while moving from a 625-line television picture to a
  modern VGA monitor.
* **2016: the Philips VG5000.** The first complete machine is built around
  the core: address decoding in January 2016, top level in May 2016, with a
  Z80, a PS/2 keyboard, sound and tape loading through a serial link.
* **2016 - 2018: the Micronique Hector range.** The Hector I starts in November
  2016, reusing the Z80, the PS/2 keyboard and the serial link of the earlier
  machines. In January 2017 comes a single video controller designed to serve
  every Hector, then the HR+, HRX, MX40 and MX80 follow until January 2018,
  with their bank switching and ROM pages and their tape routines patched for
  the serial link. With no original machine to compare with, the SN76477
  sound generator is left aside.
* **The long pauses.** The project was then set aside several times, for months
  and sometimes years. Each restart meant going back into a design whose
  details had faded with time.
* **2025: the Dragon 32.** In April 2025, a third machine joins the project:
  the Dragon 32, built around a 6809 core, a custom MC6883 SAM and an MC6847
  VDG whose first VHDL version dated back to November 2014. A PS/2 mouse
  receiver, used as the joystick, follows in November 2025.
* **2025: the ColecoVision.** In spring 2025, the project takes on its first
  games console: the ColecoVision, built around a Z80. Its two dedicated
  circuits are written for the project: the SN76489 sound generator in March
  2025 and the TMS9928A video display processor in May 2025; the cartridge
  loader over the serial link follows in June 2025.
* **Early 2026: the Matra Alice 32.** A second machine joins the project in
  January and February 2026: the Alice 32, built around an MC6803, reuses the
  same EF9345 core.
* **November 2026: review and validation.** The core is checked against the
  datasheet and the SGS-Thomson application note, and a series of fixes
  follows: double height, CLF and CLG commands, blinking, memory banks, bus
  timing with both the Motorola and the Intel processor buses, insert output,
  Busy flag and status reading, display of the MAT register. Each fix is
  validated by dedicated test programs run on the machines and by simulation
  benches of the complete core, then checked again with the original Alice and
  VG5000 software. At the end of the month, the Dragon 32 gets the same
  review: the SAM and the VDG are checked against the Motorola datasheets,
  then the display of reverse-video text, the video address sequencing, the
  CPU speed modes (R0 and R1) and the line repeats of the graphics modes are
  fixed, simulated and validated on the board. The ColecoVision follows: its
  TMS9928A is checked against the behaviour of the original chip, then the
  sprites, the frame interrupt, the status flags, the undocumented modes, the
  CPU interface and the palette are fixed, simulated and validated on the
  board.
* **29 November 2026: the Micronique Hector completed.** The range is
  finished with, above all, the sound: the SN76477 is modelled block by block
  from the Texas Instruments data sheet, with the component values read on the
  Hector HRX schematic, together with the 1-bit sound. A few bugs are fixed on
  the way (cassette loads that restarted the machine, solved by timing all the
  clock domains; frame interrupt; latch-free address decoders; arrow keys),
  then the five machines are validated on the board.

Today, the computers start their original BASIC or ROM, and the ColecoVision
runs its cartridges. The Alice, the VG5000 and the ColecoVision run the games
of the period, as shown at the end of this document.

## Target board: Digilent Basys 3

All four machines run on a Digilent **Basys 3** board.

| Item | Characteristics |
|---|---|
| FPGA | AMD (Xilinx) **Artix-7 XC7A35T-1CPG236C** |
| Resources | 33,280 logic cells, 1,800 Kb of block RAM (50 x 36 Kb BRAM), 90 DSP slices, 5 clock management tiles |
| Board clock | 100 MHz oscillator (pin W5) |
| Internal clocks | Alice and VG5000: 130 MHz for the EF9345 (XGA output), 32 MHz for the processor side; Dragon 32: 50 MHz (VGA pixel clock 25 MHz, E clock 0.89 / 1.79 MHz); ColecoVision: 50 MHz (VGA pixel clock 25 MHz, Z80 3.57 MHz). All generated by an MMCM |
| Power and programming | Micro-USB port, which also provides the serial link with the PC |
| Development tool | AMD Vivado |

## Connectors used

![Basys 3 board and project connections](docs/images/basys3_connections.png)

*Schematic view of the board (not to scale) with the buzzer, the PS/2 module,
the VGA monitor, the PC link and the reset button. The Dragon 32 also uses the
USB host connector (mouse) and the SW0 and SW1 switches, not shown here.*

### Summary

| Connector | Board pin | FPGA pin | Signal | Function |
|---|---|---|---|---|
| Pmod **JA** | JA1 | J1 | `TONE` | Buzzer |
| Pmod **JA** | JA5 or JA11 | — | GND | Buzzer ground |
| Pmod **JC** | JC1 | K17 | `Ps2_Data` | PS/2 keyboard data |
| Pmod **JC** | JC3 | N17 | `Ps2_Clk` | PS/2 keyboard clock |
| Pmod **JC** | JC5 / JC6 | — | GND / VCC 3.3 V | PS/2 module supply |
| **BTNC** push button (centre) | — | U18 | `Reset` | Reset, Matra Alice, Dragon 32, ColecoVision and Hector |
| **LD0** / **LD1** LEDs | — | U16 / E19 | `LED0` / `LED1` | Joystick activity / HR mode, Hector only |
| **USB host** (USB HID) | — | C17 / B17 | `SCLK_Mouse` / `Dout_Mouse` | USB mouse, Dragon 32 only |
| **SW0** switch | — | V17 | `sw0` | Sound on / off, Dragon 32 only |
| **SW1** switch | — | V16 | `sw1` | Joystick (mouse) on / off, Dragon 32 only |
| **VGA** | — | see below | `rgb`, `VGA_HSYNC_n`, `VGA_VSYNC_n` | Monitor |
| **Micro-USB** (USB-UART bridge) | — | A18 / B18 | TX / RX | Tape loading from the PC (cartridge loading on the ColecoVision, B18 only) |
| Clock | — | W5 | `Clk` | 100 MHz |

On the Basys 3 Pmod connectors, pins 1 to 6 form one row and pins 7 to 12 the
other; in each row, pin 5 (or 11) is ground and pin 6 (or 12) is 3.3 V.

### Buzzer (Pmod JA)

Sound is output on pin **JA1** (FPGA pin J1), at 3.3 V logic level. The buzzer
is connected between JA1 and a ground pin of the same connector (JA5 or JA11).
The processor drives this signal directly: on the Alice, bit 7 written to the
sound address; on the VG5000, bit 3 written to I/O ports $A0 to $BF. On the
Dragon 32, it carries the single-bit sound and the 6-bit sound DAC of PIA1;
switch SW0 turns it on. On the ColecoVision, it carries the output of the
SN76489 sound generator (I/O ports $E0 to $FF).

On the Alice, pins JA2 to JA4 are also connected to bits 0 to 2 of port 2 of
the MC6803. They are not used on the VG5000.

### PS/2 keyboard (Pmod JC)

The keyboard is connected through a **PS/2 Pmod module** (mini-DIN socket to
I/O pins), plugged into pins **JC1 to JC6**:

| Module pin | Board pin | FPGA pin | Signal |
|---|---|---|---|
| 1 | JC1 | K17 | Data (`Ps2_Data`) |
| 3 | JC3 | N17 | Clock (`Ps2_Clk`) |
| 5 | JC5 | — | Ground |
| 6 | JC6 | — | 3.3 V |

The FPGA internal pull-up resistors are enabled on both lines. The PS/2
keyboard is translated into the keyboard matrix of each machine. On the
ColecoVision, it emulates controller 1: the arrows move the joystick, Z (or W)
and A (or Q) are the left and right fire buttons, and the numeric keypad gives
the keypad of the controller (see the `colecovision` branch).

### Reset

* **Matra Alice**: the **centre push button (BTNC, pin U18)** resets the
  processor and the keyboard.
* **Philips VG5000**: the machine has its own reset mechanism, a two-key
  combination on the keyboard (**Ctrl + Esc** on the PS/2 keyboard), which
  drives the Z80 NMI interrupt for 103 µs. The push button is not used.
* **Dragon 32** and **ColecoVision**: the **centre push button (BTNC)** resets
  the clock manager; the whole machine is held in reset until the clock is
  locked again.

The other buttons (BTNU, BTND, BTNL and BTNR) are not used.

### USB mouse (Dragon 32)

On the Dragon 32, a **USB mouse** is plugged into the **USB host connector** of
the board. The board microcontroller presents it to the FPGA as a PS/2 mouse
(pins C17 and B17). The mouse replaces the right joystick: its movements set
the position read by `JOYSTK(0)` and `JOYSTK(1)`, and its two buttons are the
fire buttons. Switch SW1 turns the joystick input on.

### VGA output

The VGA connector of the board takes a monitor directly. The picture is
**XGA, 1024 x 768 at 60 Hz** (65 MHz pixel clock, 48.36 kHz line rate,
negative sync pulses).

| Signal | FPGA pins |
|---|---|
| Red (4 bits) | G19, H19, J19, **N19** |
| Green (4 bits) | J17, H17, G17, **D17** |
| Blue (4 bits) | N18, L18, K18, **J18** |
| Horizontal sync | P19 |
| Vertical sync | R19 |

The EF9345 produces only one bit per colour (8 colours): it is carried by the
most significant bit of each component (in bold).

The Dragon 32 uses the same pins with a **VGA 640 x 480 at 60 Hz** picture
(25 MHz pixel clock, 31.25 kHz line rate, negative sync pulses). Its VDG also
produces one bit per colour, on the most significant bit of each component;
the three other bits are held at 1.

The ColecoVision also uses a **VGA 640 x 480 at 60 Hz** picture. Its
TMS9928A produces 4 bits per component, for the 16 colours of the original
palette.

### Serial link (micro-USB)

The micro-USB port of the board includes a USB-UART bridge. The project uses
it to replace the tape recorder: a program in tape format (`.k7`) is sent from
the PC with the **K7Tape** tool, then loaded with the `CLOAD` command of the
machine.

* Pin A18: transmit (FPGA to PC).
* Pin B18: receive (PC to FPGA).

On the Alice, these two lines are bits 3 and 4 of port 2 of the MC6803 (the
microcontroller's internal serial interface). On the VG5000, they are connected
to a small UART (I/O ports $E0 to $E3). On the Dragon 32, they are connected to
a small UART at addresses $FFEC to $FFEF, and the tape routines of the system
ROM are redirected to it; programs in `.CAS` format are loaded with `CLOAD` or
`CLOADM`. On the ColecoVision, the receive line goes to a small UART that
fills the cartridge memory: K7TapeRecorder sends the cartridge image, the Z80
is held in reset during the transfer, then restarts and the BIOS starts the
game.

## Tape loading software: K7TapeRecorder

**K7TapeRecorder** is a Windows application written by D. Laurens (in Delphi).
The executable is in `tools/K7TapeRecorder/K7TapeRecorder.exe`.
It replaces the tape recorder for **all of his FPGA computer emulations**, not
only the Alice, the VG5000 and the Dragon 32: the PC plays the part of the
cassette, and the programs travel over the USB serial link of the board.

### Supported machines

| Machine | File format |
|---|---|
| Matra Alice | `.K7` |
| Tandy MC-10 | `.C10` |
| Philips VG5000 | `.K7` |
| Micronique Hector | `.K7` |
| VTech VZ200 / VZ300 | `.VZ` |
| Dragon 32 | `.CAS` |
| ColecoVision | `.BIN`, `.ROM` (cartridge images) |

The machine is chosen with the file type of the open dialog.

### How it works

![K7TapeRecorder window](docs/images/k7taperecorder.png)

*K7TapeRecorder ready to send the Alice tape `crocky_alice.k7` on COM9: one
line per file of the tape, with the information read in its header; each
click on Next file sends the next one.*

The window has three menus: **File**, **Port COM** and **About**.

1. **Port COM**: select the serial port of the board. The menu lists the
   ports present on the PC.
2. **File > Open**: choose a tape file. The tool analyses it, splits it into
   blocks (header block, then data blocks) and lists them in the window.
3. On the emulated machine, start the load command (`CLOAD` or `CLOADM`).
4. Click **Next file** to send each block. A progress bar follows the
   transfer.
5. **File > Save** does the opposite: it receives a program saved by the
   machine (`CSAVE`) and writes it to a file on the PC.
6. **File > Analyze** shows the content of a tape file without sending it, and
   can split a multi-block tape into separate files.

The transfer is protected by a byte-level handshake: the machine requests
each byte by sending `$AA`, and the tool sends the next byte only when it
receives this request. No byte is lost, whatever the speed of the emulated
machine and of its loading routine.

Serial settings: **115,200 baud, 8 data bits, no parity, 2 stop bits**.

### Serial port setting on the PC: latency timer

The USB-UART bridge of the Basys 3 (FTDI) buffers the received data and only
forwards it to the PC after a delay, the **latency timer**, which is 16 ms by
default. Since K7TapeRecorder waits for the `$AA` request before each byte,
every byte pays this delay, and the transfer becomes very slow.

Set the latency timer to **1 ms**:

1. Open the **Device Manager**, then **Ports (COM & LPT)**.
2. Open the properties of the **USB Serial Port (COMx)** of the board.
3. In **Port Settings**, click **Advanced...**.
4. In **BM Options**, set **Latency Timer (msec)** to **1**, then confirm.

The setting is stored by Windows for this COM port and only has to be done
once.

## Matra Alice 32

### Start-up screen

![Alice 32: start-up screen](docs/images/alice_1_startup.jpg)

*Alice 32 start-up screen: MICROCOLOR BASIC 1.0.*

### Games

![Alice 32: Crocky](docs/images/alice_2_crocky.jpg)

*Crocky (Loriciels, 1984).*

![Alice 32: Fringale](docs/images/alice_3_fringale.jpg)

*Fringale.*

![Alice 32: Galaxion](docs/images/alice_4_galaxion.jpg)

*Galaxion (Loriciels).*

![Alice 32: La Chenille infernale](docs/images/alice_5_la_chenille_infernale.jpg)

*La Chenille infernale (Loriciels).*

## Philips VG5000

### Start-up screen

![VG5000: start-up screen](docs/images/vg5000_1_startup.jpg)

*VG5000 start-up screen: VG 5000 BASIC version 1.1.*

### Games

![VG5000: Brick Buster](docs/images/vg5000_2_brick_buster.jpg)

*Brick Buster.*

![VG5000: L'Abeille](docs/images/vg5000_3_l_abeille.jpg)

*L'Abeille.*

![VG5000: Lala Prologue](docs/images/vg5000_4_lala_prologue.jpg)

*Lala Prologue.*

![VG5000: Machaon](docs/images/vg5000_5_machaon.jpg)

*Machaon.*

## Dragon 32

The Dragon 32 project (branch `dragon32`) reproduces the original board around
its Motorola chips:

* a **6809** processor, at 0.89 MHz or 1.79 MHz with the SAM speed-up pokes;
* the **MC6883 SAM**, which generates the E clock, decodes the memory map and
  keeps the video address counter, following the DA0 output of the VDG as on
  the original machine;
* the **MC6847 VDG** in all its modes (text with reverse video, semigraphics 4
  and 6, the eight graphics modes from CG1 to RG6), each VDG dot shown as
  2 x 2 VGA pixels in a centred 512 x 384 window;
* two **MC6821 PIAs**, 32 KB of RAM, a PS/2 keyboard, a USB mouse used as the
  joystick, the sound DAC and tape loading over the serial link.

The operation and timing of the SAM and the VDG are described on the
documentation website: https://orpigame.github.io/FPGA-Emulator/dragon32/.

## ColecoVision

The ColecoVision project (branch `colecovision`) reproduces the console
around its three main chips:

* a **Z80** processor at 3.57 MHz, with the 8 KB BIOS, 1 KB of RAM and a
  32 KB cartridge memory loaded over the serial link;
* the **TMS9928A** video display processor with its 16 KB of video memory:
  Graphic I, Graphic II, multicolour and text modes, the undocumented
  combinations, 32 sprites with four per line, magnification, the early clock
  bit and the fifth-sprite and coincidence flags, each TMS dot shown as
  2 x 2 VGA pixels in a centred 512 x 384 window;
* the **SN76489** sound generator, and a PS/2 keyboard used as the controller.

The operation and timing of the TMS9928A are described on the documentation
website: https://orpigame.github.io/FPGA-Emulator/colecovision/.

### Start-up screen

![ColecoVision: start-up screen](docs/images/colecovision_1_startup.jpg)

*ColecoVision start-up screen without a cartridge: the BIOS asks to insert
one. The game is then sent from the PC with K7TapeRecorder.*

### Games

![ColecoVision: Donkey Kong](docs/images/colecovision_2_donkey_kong.jpg)

*Donkey Kong (Coleco, 1982).*

![ColecoVision: Zaxxon](docs/images/colecovision_3_zaxxon.jpg)

*Zaxxon (Coleco, 1982).*

![ColecoVision: BurgerTime](docs/images/colecovision_4_burgertime.jpg)

*BurgerTime (Coleco, 1984).*

![ColecoVision: Galaxian](docs/images/colecovision_5_galaxian.jpg)

*Galaxian (Atarisoft, 1983).*

![ColecoVision: Popeye](docs/images/colecovision_6_popeye.jpg)

*Popeye (Parker Brothers, 1983).*

## Micronique Hector

The Micronique projects (branch `micronique`) reproduce the five computers of
the Hector range, which share the same building blocks:

* a **Z80** processor at 1.786 MHz in low resolution or 5 MHz in high
  resolution, switched with the display mode as on the original machines;
* a single **video controller (VDU)** for the five machines: low resolution
  112 x 77 (Hector I), high resolution 240 x 224 (HR+, HRX, MX40, MX80) and
  80 columns 480 x 224 (MX80), four colours set by two colour registers,
  half-tone, in a centred window of a VGA 640 x 480 picture;
* the memory map of each machine: two video memories on the HR+, paged program
  RAM on the HRX, three ROM pages on the MX40 and MX80;
* the **Texas Instruments SN76477** sound generator, whose 16 control bits
  switch its resistors and capacitors exactly as on the Hector schematic, and
  the 1-bit sound, on a passive buzzer;
* a PS/2 keyboard translated into the Hector keyboard matrix, with the two
  joysticks, their fire buttons and potentiometers, and tape loading over the
  serial link with K7TapeRecorder (`.K7` tapes).

The operation of the video controller, machine by machine, is described on the
documentation website: https://orpigame.github.io/FPGA-Emulator/micronique/,
and the SN76477 sound generator on
https://orpigame.github.io/FPGA-Emulator/micronique/sound/.
