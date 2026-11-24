#!/usr/bin/env bash
# run_all_tests.sh - rebuild the firmware hex files, then run every testbench
set -e
cd "$(dirname "$0")/.."
python3 scripts/assemble.py firmware/program.s
python3 scripts/assemble.py firmware/test_isa.s
python3 scripts/assemble.py firmware/test_mem.s
python3 run_sim.py "$@"
