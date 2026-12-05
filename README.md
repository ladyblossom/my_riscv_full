# MNE303 P1 — Small RISC-V Processor (RTL to GDS)

**32-bit Single-Cycle RISC-V Processor — FPGA Prototyping and ASIC Physical Implementation**

## Project Overview

This project implements a 32-bit, single-cycle RISC-V processor supporting a 15-instruction subset of RV32I:

- **Arithmetic and logical:** ADD, SUB, AND, OR, XOR, SLT
- **Immediate operations:** ADDI, ANDI, ORI
- **Memory operations:** LW, SW
- **Control flow:** BEQ, BNE, JAL
- **Upper immediate:** LUI

The processor was developed in Verilog and taken through functional simulation, FPGA implementation using AMD Vivado, and ASIC physical implementation using LibreLane and the IHP SG13G2 process design kit.

 
**Academic Year:** 2026–2027  

## Project Structure

| Directory | Description |
|---|---|
| `rtl/` | Processor RTL modules |
| `tb/` | Verilog testbenches |
| `firmware/` | Assembly programs, machine code and listings |
| `scripts/` | Simulation and development helper scripts |
| `sim/waves/` | Simulation waveforms (VCD) |
| `fpga/` | FPGA constraints, Vivado project, reports and bitstream |
| `asic/` | ASIC configuration, physical design results and reports |
| `docs/` | Architecture, verification and implementation documentation |

## Quick Start — Simulation

Run these commands from the project root in Ubuntu/WSL:

```bash
cd ~/my_riscv_full

# Run all testbenches
python3 run_sim.py

# Run with detailed simulator output
python3 run_sim.py -v

# Open the processor waveform
gtkwave sim/waves/tb_riscv.vcd
```

Rebuild machine code after modifying an assembly program:

```bash
python3 scripts/assemble.py firmware/program.s
python3 scripts/rv_model.py firmware/program.hex
```

## FPGA Implementation

The processor was implemented for the **Digilent Zybo Z7-10** using AMD Vivado.

The repository includes:
- Vivado project (`.xpr`)
- FPGA RTL sources and XDC constraints
- Generated FPGA bitstream (`.bit`)
- Synthesis and implementation reports
- Timing, utilization, power and DRC reports

## ASIC Implementation

The ASIC flow uses:

- **RTL synthesis:** Yosys
- **Physical design flow:** LibreLane
- **Process design kit:** IHP SG13G2

The repository includes:
- ASIC configuration files
- Final GDS layout
- Timing reports across fast, typical and slow corners
- Setup and hold timing results
- DRC and LVS reports
- Area and power reports
- Final layout screenshots

## Documentation

- `docs/architecture.md` — Processor architecture, instruction encodings and memory map
- `docs/verification.md` — Verification methodology, testbenches and simulation results
- `docs/implementation.md` — FPGA and ASIC implementation results

## Final Deliverables

The repository contains the RTL source code, testbenches, simulation waveforms, firmware, FPGA implementation files, ASIC physical design results, reports and layout evidence.

**Note:** Reported implementation metrics are tool-generated estimates and results, not measurements from fabricated silicon.