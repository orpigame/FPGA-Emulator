# Philips VG5000 on FPGA

Emulation of the **Philips VG5000** home computer (1984) on a Digilent
**Basys 3** board (AMD Artix-7 XC7A35T). Developer: **D. Laurens**.

The machine is entirely described in VHDL: a **Z80** processor (T80 core), the
**Thomson EF9345** display processor (branch `vdu`), the memory, a PS/2
keyboard, the sound output and a serial link that replaces the tape recorder.
The picture is produced in XGA 1024 x 768 at 60 Hz on a VGA monitor.

> **ROMs not included.** The VG5000 system ROM and the EF9345 character ROMs
> are **not distributed** in this repository. The project cannot be rebuilt
> without them. See [ROMs not included](#roms-not-included) below.

## Contents

```
VG5000/
  sources/
    Top_Level.vhd          Top level of the VG5000
    AddressDecoder.vhd     Memory and I/O address decoding
    VHDL core/
      ClockGen.VHD         Clock generation (MMCM): 130 MHz and 32 MHz
      RAM0.VHD, RAM1.VHD   System RAM
      define.vhd           Common constants
      EF9345/              EF9345 display processor (same core as branch vdu)
      T80/                 Z80-compatible processor (T80 core)
      PS2/                 PS/2 keyboard interface and VG5000 keyboard matrix
      UART/                Serial link for tape loading (I/O ports $E0 to $E3)
  CmodA7_Master.xdc        Pin constraints for the Basys 3
  SIMU/Top_level_Tb.vhd    Simulation test bench
  Top_Level_tb_behav.wcfg  Simulation waveform configuration
bitstream/
  VG5000.bit               Ready-to-load bitstream for the Basys 3
```

## ROMs not included

The following files contain copyrighted ROM contents. They are **not
distributed** and are ignored by Git (`.gitignore`). To rebuild the project,
provide them yourself at these locations, with these entities:

| File | Entity | Ports | Content |
|---|---|---|---|
| `VG5000/sources/VHDL core/ROM_VG5000.VHD` | `ROM` | `CLK`, `ADDR[13:0]`, `DO[7:0]` | VG5000 system ROM (16 KB) |
| `VG5000/sources/VHDL core/EF9345/ROMCHAR0.VHD` | `ROMCHAR0` | `CLK`, `ADDR[10:0]`, `DO[7:0]` | EF9345 character sets G0 and G10 |
| `VG5000/sources/VHDL core/EF9345/ROMCHAR1.VHD` | `ROMCHAR1` | `CLK`, `ADDR[8:0]`, `DATA[7:0]` | EF9345 character sets G11 and G20, G10 mask |

All reads are synchronous (one clock cycle of latency).

## Building

1. Create an AMD Vivado project for the part **xc7a35tcpg236-1**.
2. Add all the VHDL files of `VG5000/sources` (including `VHDL core`), plus the
   three ROM files listed above.
3. Add the constraints file `VG5000/CmodA7_Master.xdc`.
4. Set `Top_Level` as the top module, then generate the bitstream.

## Using the bitstream

Load `bitstream/VG5000.bit` with the Vivado Hardware Manager. The connections
of the board are described in the presentation of the repository (branch
`main`):

* VGA monitor on the VGA connector;
* PS/2 keyboard through a PS/2 Pmod module on JC1 to JC6;
* buzzer between JA1 and ground (JA5);
* **reset: the VG5000 has its own two-key reset on the keyboard (Ctrl + Esc)**;
  the push buttons of the board are not used;
* programs in tape format (`.k7`) loaded from a PC with **K7TapeRecorder**
  over the micro-USB serial link (`CLOAD` on the VG5000).

## Third-party code

The Z80 processor (`VG5000/sources/VHDL core/T80/`) is the **T80** core by
Daniel Wallner, maintained by MikeJ (fpgaarcade.com). Its source files keep
their original headers. As required by its license for redistribution in
synthesized form (the bitstream of this branch), its notice is reproduced
here:

```
Copyright (c) 2001-2002 Daniel Wallner (jesus@opencores.org)

All rights reserved

Redistribution and use in source and synthezised forms, with or without
modification, are permitted provided that the following conditions are met:

Redistributions of source code must retain the above copyright notice,
this list of conditions and the following disclaimer.

Redistributions in synthesized form must reproduce the above copyright
notice, this list of conditions and the following disclaimer in the
documentation and/or other materials provided with the distribution.

Neither the name of the author nor the names of other contributors may
be used to endorse or promote products derived from this software without
specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO,
THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE AUTHOR OR CONTRIBUTORS BE
LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR
CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF
SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS
INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN
CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE)
ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE
POSSIBILITY OF SUCH DAMAGE.
```

## License

Copyright D. Laurens, except the third-party code above, which keeps its own
license. See `LICENSE` (CERN-OHL-S v2).
