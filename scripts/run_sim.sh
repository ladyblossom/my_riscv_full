#!/usr/bin/env bash
# run_sim.sh - run one or all testbenches (arguments are passed to run_sim.py)
#   bash scripts/run_sim.sh            all testbenches
#   bash scripts/run_sim.sh tb_alu     one testbench
set -e
cd "$(dirname "$0")/.."
python3 run_sim.py "$@"
