# FPGA-Emulator: home computers and a games console of the early 1980s on FPGA

Machines of the early 1980s, entirely described in VHDL, each running on a
single Digilent **Basys 3** board (AMD Artix-7 XC7A35T), with a VGA monitor,
a PS/2 keyboard, a buzzer and a serial link with a PC that replaces the tape
recorder. Developer: **D. Laurens**.

> **This repository has moved.** Each family of machines now has its own
> repository, with its sources, its ready-to-load bitstreams, its
> presentation, its documentation website and the **K7TapeRecorder** loading
> tool. This repository is kept as an index and is no longer updated.

| Repository | Machines | Main chips | Documentation website |
|---|---|---|---|
| [**Alice32-inside-FPGA**](https://github.com/orpigame/Alice32-inside-FPGA) | Matra Alice 32 | MC6803, Thomson **EF9345** | [EF9345 core](https://orpigame.github.io/Alice32-inside-FPGA/) |
| [**Alice4K-inside-FPGA**](https://github.com/orpigame/Alice4K-inside-FPGA) | Matra Alice (4 KB) | MC6803, **MC6847 VDG** | [Alice 4K and VDG](https://orpigame.github.io/Alice4K-inside-FPGA/) |
| [**VG5000-inside-FPGA**](https://github.com/orpigame/VG5000-inside-FPGA) | Philips VG5000 | Z80, Thomson **EF9345** | [EF9345 core](https://orpigame.github.io/VG5000-inside-FPGA/) |
| [**Dragon32-inside-FPGA**](https://github.com/orpigame/Dragon32-inside-FPGA) | Dragon 32 | 6809, **MC6883 SAM**, **MC6847 VDG** | [SAM and VDG](https://orpigame.github.io/Dragon32-inside-FPGA/) |
| [**VZ200-inside-FPGA**](https://github.com/orpigame/VZ200-inside-FPGA) | VTech VZ200 (Laser 200) | Z80, **MC6847 VDG** | [VZ200 and VDG](https://orpigame.github.io/VZ200-inside-FPGA/) |
| [**ColecoVision-inside-FPGA**](https://github.com/orpigame/ColecoVision-inside-FPGA) | ColecoVision | Z80, **TMS9928A**, SN76489 | [TMS9928A VDP](https://orpigame.github.io/ColecoVision-inside-FPGA/) |
| [**Hector-inside-FPGA**](https://github.com/orpigame/Hector-inside-FPGA) | Micronique Hector I, HR+, HRX, MX40, MX80 | Z80, Hector VDU, **SN76477** | [VDU](https://orpigame.github.io/Hector-inside-FPGA/) and [sound](https://orpigame.github.io/Hector-inside-FPGA/sound/) |

The branches of this repository (`alice`, `vg5000`, `dragon32`,
`colecovision`, `micronique`, `vdu`, `gh-pages`) hold the state of the project
before the split, on 29 November 2026.

## License

Copyright D. Laurens, except the third-party code, which keeps its own
license. See `LICENSE` (CERN-OHL-S v2).
