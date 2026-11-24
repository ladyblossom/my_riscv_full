#!/usr/bin/env bash
# clean.sh - delete generated simulation files (compiled programs and waveforms)
set -e
cd "$(dirname "$0")/.."
rm -rf sim/build
rm -f sim.out ./*.out sim/waves/*.vcd
echo "Removed sim/build, *.out and sim/waves/*.vcd"
