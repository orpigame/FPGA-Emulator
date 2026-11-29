# Documentation website

This branch holds the documentation website of the project, published with
GitHub Pages:

* **https://orpigame.github.io/FPGA-Emulator/**: the EF9345 core
  documentation. It describes the operation and timing of the EF9345 VHDL
  core: architecture, 130 MHz clocking, XGA timing, video memory, CPU
  interface, command engine, display pipelines, character generator and list
  of fixes.
* **https://orpigame.github.io/FPGA-Emulator/dragon32/**: the Dragon 32 SAM
  and VDG documentation. It describes the operation and timing of the MC6883
  SAM and MC6847 VDG VHDL implementations: architecture, clocks and CPU
  speeds, VGA timing, display modes, video address counter, sync detection,
  interrupts and list of fixes.
* **https://orpigame.github.io/FPGA-Emulator/colecovision/**: the ColecoVision
  TMS9928A VDP documentation. It describes the operation and timing of the
  TMS9928A VHDL implementation: architecture, clocks, VGA timing, CPU
  interface and read-ahead buffer, video memory tables, display modes, line
  computation, sprites, palette, frame interrupt, verification and list of
  fixes.
* **https://orpigame.github.io/FPGA-Emulator/micronique/**: the Micronique
  VDU documentation. It describes the video controller shared by the Hector I,
  HR+, HRX, MX40 and MX80: VGA timing, the three display modes and their
  framing, video memory layout and serialisation, vertical zoom, colour
  registers and half-tone, use of the VDU by each machine, verification,
  timing analysis and list of fixes.
* **https://orpigame.github.io/FPGA-Emulator/micronique/sound/**: the Hector
  sound generator documentation. It describes the SN76477 and the 1-bit sound
  of the Hector machines: wiring and control bits, model of the SLF, VCO,
  noise, mixer, envelopes and output stage, VHDL implementation, buzzer
  output, verification, with the simulated sounds to listen to.

Contents:

* `index.html` and `figures/`: the EF9345 core documentation;
* `dragon32/index.html` and `dragon32/figures/`: the Dragon 32 SAM and VDG
  documentation;
* `colecovision/index.html` and `colecovision/figures/`: the ColecoVision
  TMS9928A VDP documentation;
* `micronique/index.html` and `micronique/figures/`: the Micronique VDU
  documentation;
* `micronique/sound/index.html`, `micronique/sound/figures/` and
  `micronique/sound/audio/`: the Hector sound generator documentation.

The VHDL sources are in the `vdu` branch (EF9345 core, with the same
documentation as a PDF), in the `dragon32` branch (Dragon 32), in the
`colecovision` branch (ColecoVision) and in the `micronique` branch (Micronique
Hector).
