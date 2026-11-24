#!/usr/bin/env python3
"""
run_sim.py - compile and run every testbench with Icarus Verilog.

Run from anywhere:
    python3 run_sim.py              run all testbenches
    python3 run_sim.py tb_alu       run one testbench (several names allowed)
    python3 run_sim.py --list       list testbench names
    python3 run_sim.py -v           also show the full simulator output

What it does for each testbench:
  1. compile the needed RTL files + the testbench with `iverilog -g2012`
  2. run the compiled program with `vvp`
  3. read the output: the test passes only if it prints "ALL TESTS PASSED"
     and prints no line starting with "FAIL"
  4. the testbench writes a waveform to sim/waves/<name>.vcd
Exit status: 0 if every selected testbench passed, 1 otherwise.
"""
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent          # the project directory
BUILD = ROOT / "sim" / "build"
WAVES = ROOT / "sim" / "waves"

# testbench name -> RTL files it needs (relative to the project root)
TESTS = {
    "tb_alu":          ["rtl/alu.v"],
    "tb_imm_gen":      ["rtl/imm_gen.v"],
    "tb_regfile":      ["rtl/regfile.v"],
    "tb_control_unit": ["rtl/control_unit.v"],
    "tb_riscv":        ["rtl/alu.v", "rtl/imm_gen.v", "rtl/regfile.v",
                        "rtl/control_unit.v", "rtl/pc_unit.v", "rtl/instr_mem.v",
                        "rtl/data_mem.v", "rtl/riscv_core.v", "rtl/riscv_top.v"],
}


def run_one(name, verbose):
    sources = [str(ROOT / f) for f in TESTS[name]] + [str(ROOT / "tb" / f"{name}.v")]
    missing = [s for s in sources if not Path(s).is_file()]
    if missing:
        print(f"[FAIL] {name}: missing file(s): {', '.join(missing)}")
        return False

    out_file = BUILD / f"{name}.out"
    compile_cmd = ["iverilog", "-g2012", "-Wimplicit", "-o", str(out_file)] + sources
    try:
        comp = subprocess.run(compile_cmd, cwd=ROOT, capture_output=True, text=True)
    except FileNotFoundError:
        print("[FAIL] 'iverilog' was not found. Is Icarus Verilog installed in this terminal?")
        return False
    if comp.returncode != 0:
        print(f"[FAIL] {name}: COMPILE ERROR")
        print(comp.stdout + comp.stderr)
        return False
    if comp.stderr.strip():
        print(f"[warn] {name}: compiler warnings:\n{comp.stderr}")

    # cwd = project root so that $readmemh("firmware/...") and sim/waves/ paths work
    sim = subprocess.run(["vvp", str(out_file)], cwd=ROOT, capture_output=True, text=True)
    output = sim.stdout + sim.stderr
    lines = output.splitlines()
    failed_lines = [l for l in lines if l.lstrip().startswith("FAIL")]
    passed = (sim.returncode == 0 and "ALL TESTS PASSED" in output and not failed_lines)

    if verbose or not passed:
        print(output)
    summary = next((l for l in reversed(lines) if l.startswith("Tests run")), "")
    vcd = WAVES / f"{name}.vcd"
    wave_note = f"waveform: sim/waves/{name}.vcd" if vcd.is_file() else "no waveform written"
    print(f"[{'PASS' if passed else 'FAIL'}] {name:16s} {summary}  ({wave_note})")
    if not passed and not failed_lines and "ALL TESTS PASSED" not in output:
        print(f"        {name} never printed ALL TESTS PASSED (vvp exit code {sim.returncode})")
    return passed


def main(argv):
    verbose = "-v" in argv
    names = [a for a in argv if not a.startswith("-")]
    if "--list" in argv:
        print("\n".join(TESTS))
        return 0
    unknown = [n for n in names if n not in TESTS]
    if unknown:
        print(f"Unknown testbench(es): {', '.join(unknown)}. Use --list to see the names.")
        return 1
    BUILD.mkdir(parents=True, exist_ok=True)
    WAVES.mkdir(parents=True, exist_ok=True)
    selected = names or list(TESTS)
    results = [run_one(n, verbose) for n in selected]
    print("-" * 60)
    print(f"{sum(results)} of {len(results)} testbenches passed")
    if all(results):
        print("RESULT: ALL TESTBENCHES PASSED")
        return 0
    print("RESULT: SOME TESTBENCHES FAILED")
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
