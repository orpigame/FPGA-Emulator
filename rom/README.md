# Character ROMs (not included)

This folder must contain the two character ROM entities used by
`rtl/CharactersDecoder.vhd`. They hold the original Thomson character sets and
are therefore **not distributed**; Git ignores them (`.gitignore`).

| File | Entity | Size | Ports | Content |
|---|---|---|---|---|
| `ROMCHAR0.VHD` | `ROMCHAR0` | 2048 x 8 | `CLK`, `ADDR[10:0]`, `DO[7:0]` | G0 set (`$000`-`$4FF`) and G10 set (`$500`-`$77F`) |
| `ROMCHAR1.VHD` | `ROMCHAR1` | 512 x 8 | `CLK`, `ADDR[8:0]`, `DATA[7:0]` | G11 set (`$000`-`$13F`), G20 set (`$140`-`$18F`) and the G10 reconstruction mask (`$190`) |

Each character occupies 10 consecutive bytes (one per scan line), and reads are
synchronous (one clock cycle of latency). Generate these files from your own
dump of the EF9345 character ROM, for example as block RAMs initialised with
`INIT_xx` attributes.
