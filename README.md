# MNE303 P1 - Small RISC-V Processor (RTL to GDS)

32-bit, single-cycle RISC-V processor implementing a 15-instruction RV32I subset
(ADD SUB AND OR XOR SLT, ADDI ANDI ORI, LW SW, BEQ BNE JAL, LUI), taken through
simulation, FPGA prototyping (Vivado) and ASIC implementation (Yosys + OpenLane,
SkyWater SKY130).

Course: MNE303 Digital IC Design. Deadline 13 Dec 2026, presentation 15 Dec 2026.

## Quick start (Ubuntu / WSL, from the project root)

```bash
cd ~/my_riscv
python3 run_sim.py          # compile + run all testbenches, prints PASS/FAIL
python3 run_sim.py -v       # same, with the full simulator output
gtkwave sim/waves/tb_riscv.vcd &
```

Rebuild the machine code after editing an assembly file:

```bash
python3 scripts/assemble.py firmware/program.s     # writes program.hex and program.lst
python3 scripts/rv_model.py firmware/program.hex   # independent reference-model result
```

## Layout

| Folder | Content |
|---|---|
| `rtl/` | synthesizable Verilog-2001 (compiled with `iverilog -g2012`) |
| `tb/` | self-checking testbenches |
| `firmware/` | assembly (`.s`), machine code (`.hex`), listings (`.lst`) |
| `scripts/` | assembler, reference model, helper shell scripts |
| `sim/waves/` | VCD waveforms written by the testbenches |
| `constraints/`, `fpga/` | FPGA constraints and Vivado flow |
| `openlane/`, `asic/` | ASIC flow configuration and results |
| `docs/` | architecture, verification and implementation documents |

## Documentation

- `docs/architecture.md` - architecture, instruction encodings, memory map
- `docs/verification.md` - verification plan and measured results
- `docs/implementation.md` - FPGA and ASIC implementation results

Only results produced by running the tools are recorded as results.
