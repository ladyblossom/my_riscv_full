# Makefile - convenience wrappers (needs the `make` program; everything also works
# with plain python3 / bash commands, see README.md).
# Written with .RECIPEPREFIX so commands start with ">" instead of a TAB character.
.RECIPEPREFIX = >
.PHONY: test firmware wave clean

test:
> python3 run_sim.py

firmware:
> python3 scripts/assemble.py firmware/program.s
> python3 scripts/assemble.py firmware/test_isa.s
> python3 scripts/assemble.py firmware/test_mem.s

wave:
> gtkwave sim/waves/tb_riscv.vcd &

clean:
> bash scripts/clean.sh
