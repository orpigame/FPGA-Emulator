# Matra Alice 32 on FPGA

Emulation of the **Matra Alice 32** home computer (1984) on a Digilent
**Basys 3** board (AMD Artix-7 XC7A35T). Developer: **D. Laurens**.

The machine is entirely described in VHDL: a Motorola **MC6803**-compatible
microcontroller, the **Thomson EF9345** display processor (branch `vdu`), the
memory, a PS/2 keyboard, the sound output and a serial link that replaces the
tape recorder. The picture is produced in XGA 1024 x 768 at 60 Hz on a VGA
monitor.

> **ROMs not included.** The Alice system ROMs and the EF9345 character ROMs
> are **not distributed** in this repository. The project cannot be rebuilt
> without them. See [ROMs not included](#roms-not-included) below.

## Contents

```
Alice32K/
  sources/
    Top_Level.vhd          Top level of the Alice 32
    AddressDecoder.vhd     Memory and I/O address decoding
    ClockGen.VHD           Clock generation (MMCM): 130 MHz for the EF9345
    CPU_Internal_Clock.vhd Processor clock
    RAM_ALICE32K.VHD       System RAM
    define.vhd             Common constants
  CmodA7_Master.xdc        Pin constraints for the Basys 3
  SIMU/Top_level_Tb.vhd    Simulation test bench
  Top_Level_behav.wcfg     Simulation waveform configuration
VHDL core/
  EF9345/                  EF9345 display processor (same core as branch vdu)
  MC6800/                  MC6803-compatible microcontroller (CPU, timer,
                           I/O ports, serial interface, internal RAM)
  PS2/                     PS/2 keyboard interface and Alice keyboard matrix
bitstream/
  Alice32.bit              Ready-to-load bitstream for the Basys 3
```

## ROMs not included

The following files contain copyrighted ROM contents. They are **not
distributed** and are ignored by Git (`.gitignore`). To rebuild the project,
provide them yourself at these locations, with these entities:

| File | Entity | Ports | Content |
|---|---|---|---|
| `Alice32K/sources/ROM_ALICE32K.VHD` | `ROM` | `CLK`, `ADDR[13:0]`, `DO[7:0]` | Alice 32 system ROM (16 KB) |
| `Alice32K/sources/ROM_MONITOR32.VHD` | `ROM_MONITOR` | `CLK`, `ADDR[8:0]`, `DATA[7:0]` | Monitor ROM (512 bytes) |
| `VHDL core/EF9345/ROMCHAR0.VHD` | `ROMCHAR0` | `CLK`, `ADDR[10:0]`, `DO[7:0]` | EF9345 character sets G0 and G10 |
| `VHDL core/EF9345/ROMCHAR1.VHD` | `ROMCHAR1` | `CLK`, `ADDR[8:0]`, `DATA[7:0]` | EF9345 character sets G11 and G20, G10 mask |

All reads are synchronous (one clock cycle of latency).

## Building

1. Create an AMD Vivado project for the part **xc7a35tcpg236-1**.
2. Add all the VHDL files of `Alice32K/sources` and `VHDL core`, plus the four
   ROM files listed above.
3. Add the constraints file `Alice32K/CmodA7_Master.xdc`.
4. Set `Top_Level` as the top module, then generate the bitstream.

## Using the bitstream

Load `bitstream/Alice32.bit` with the Vivado Hardware Manager. The connections
of the board are described in the presentation of the repository (branch
`main`):

* VGA monitor on the VGA connector;
* PS/2 keyboard through a PS/2 Pmod module on JC1 to JC6;
* buzzer between JA1 and ground (JA5);
* **reset: centre push button BTNC**;
* programs in tape format (`.k7`) loaded from a PC with **K7TapeRecorder**
  over the micro-USB serial link (`CLOAD` or `CLOADM` on the Alice).

## Third-party code

`VHDL core/MC6800/cpu01.vhd` is derived from the 6801 core by John E. Kent
(OpenCores, 2002), distributed under the **GNU General Public License**. Its
header and license notice are kept unchanged.

## License

Copyright D. Laurens, except the third-party code above, which keeps its own
license. See `LICENSE` (CERN-OHL-S v2).
