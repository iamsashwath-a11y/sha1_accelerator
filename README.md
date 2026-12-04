# SHA-1 Hardware Accelerator

A Verilog SHA-1 accelerator with a memory-mapped register interface. The project includes RTL, simulation testbenches, a generic Yosys synthesis script, and selected physical-design outputs from an OpenLane run using the SKY130 `sky130_fd_sc_hd` standard-cell library.

This is an educational case study, not a production cryptographic design. SHA-1 is deprecated for applications that require collision resistance. The hardware processes one already-padded 512-bit message block; the host is responsible for message padding and for supplying additional blocks.

## Design overview

`sha1_accelerator.v` provides the host register interface and `sha1_core.v` implements the SHA-1 compression rounds. A host writes a 512-bit block as sixteen 32-bit words, starts the core, polls the ready status, then reads the 160-bit digest as five 32-bit words.

| Address | Register | Access | Purpose |
|---|---|---|---|
| `0x00` | `CTRL` | Write | Bit 0 starts a hash operation |
| `0x04` | `STATUS` | Read | Bit 0 indicates ready |
| `0x10`–`0x4C` | `DATA_IN[0:15]` | Write | Sixteen words form one 512-bit block |
| `0x50`–`0x60` | `DIGEST_OUT[0:4]` | Read | Five words form the 160-bit digest |

## Repository layout

```text
rtl/                         Synthesizable Verilog source
sim/                         Testbenches and saved waveform
synthesis/                   Yosys script and synthesis report
physical_design/              Final GDS, screenshots, selected OpenLane reports
  screenshots/
  reports/                     Metrics and final signoff reports
README.md
.gitignore
```

![Full-chip layout](physical_design/screenshots/full_layout.png)

## Functional simulation

With Icarus Verilog installed, run from the repository root:

```bash
iverilog -g2012 -o /tmp/sha1_accelerator_sim rtl/sha1_core.v rtl/sha1_accelerator.v sim/tb_sha1_accelerator.v
vvp /tmp/sha1_accelerator_sim
```

The testbench checks the SHA-1 digest for `abc` against the NIST reference value. The saved waveform is `sim/waveforms/sha1_accel_wave.vcd`; open it with Surfer or GTKWave.

## Generic synthesis

With Yosys installed, run:

```bash
cd synthesis
yosys -s synth.ys
```

This script maps the RTL to generic logic cells; it is not the SKY130 physical implementation.

## Physical-design results

The archived layout and selected reports are from OpenLane run `RUN_2026.10.24_09.13.43`, configured for SKY130, `sky130_fd_sc_hd`, and a 10 ns clock target (100 MHz).

| Metric | Reported value |
|---|---:|
| Synthesized cell count | 6,982 |
| Core area | 613,701.088 µm² (0.6137 mm²) |
| Die area | 0.64 mm² |
| Typical-corner estimated power | 39.1 mW |
| Final signoff worst setup slack | +2.56 ns |
| Final signoff worst hold slack | +0.29 ns |
| Magic DRC violations | 0 |
| LVS | Clean |
| Antenna check | 26 pin and 25 net violations reported |

Power is a tool estimate based on the run's activity assumptions, not a measurement from a fabricated chip. The raw `metrics.csv` WNS field is -15.04 ns, which differs from the final signoff summary's positive worst setup slack. See `physical_design/reports/README.md`; investigate this discrepancy before making a timing-closure claim.

The repository contains the final GDS and selected reports, not the complete OpenLane/PDK installation or all run inputs. Reproducing the physical run requires the matching design configuration and SKY130 PDK setup.

## Limitations

- The core handles one pre-padded 512-bit block per operation; padding and multi-block message handling are host responsibilities.
- The host polls `STATUS`; there is no interrupt output.
- SHA-1 should not be selected for new systems requiring collision resistance.
