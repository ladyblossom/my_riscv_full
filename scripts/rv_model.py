#!/usr/bin/env python3
"""
rv_model.py - golden reference model (instruction-set simulator) for the P1 CPU.

It decodes the machine code in a .hex file INDEPENDENTLY of the Verilog RTL
(it follows the RISC-V spec, not the RTL source), runs the program and prints
the final registers, data memory and LED value. The expected values in
tb/tb_riscv.v were taken from this model.

Usage (from the project root):
    python3 scripts/rv_model.py firmware/test_isa.hex
"""
import sys
from pathlib import Path

MASK = 0xFFFFFFFF
LED_ADDR = 0x100


def sext(value, bits):
    sign = 1 << (bits - 1)
    return (value ^ sign) - sign


def run(words, max_steps=5000):
    regs = [0] * 32
    dmem = [0] * 64
    led, led_history = 0, []
    pc, illegal = 0, 0
    for _ in range(max_steps):
        instr = words[pc >> 2] if pc < 256 else 0x00000013
        op = instr & 0x7F
        rd, f3 = (instr >> 7) & 31, (instr >> 12) & 7
        rs1, rs2, f7 = (instr >> 15) & 31, (instr >> 20) & 31, instr >> 25
        a, b = regs[rs1], regs[rs2]
        imm_i = sext(instr >> 20, 12)
        imm_s = sext(((instr >> 25) << 5) | ((instr >> 7) & 31), 12)
        imm_b = sext((((instr >> 31) & 1) << 12) | (((instr >> 7) & 1) << 11)
                     | (((instr >> 25) & 0x3F) << 5) | (((instr >> 8) & 0xF) << 1), 13)
        imm_j = sext((((instr >> 31) & 1) << 20) | (((instr >> 12) & 0xFF) << 12)
                     | (((instr >> 20) & 1) << 11) | (((instr >> 21) & 0x3FF) << 1), 21)
        next_pc, wb = (pc + 4) & MASK, None
        sa, sb = sext(a, 32), sext(b, 32)

        if op == 0b0110011 and (f7, f3) == (0, 0):   wb = (a + b) & MASK
        elif op == 0b0110011 and (f7, f3) == (0x20, 0): wb = (a - b) & MASK
        elif op == 0b0110011 and (f7, f3) == (0, 7): wb = a & b
        elif op == 0b0110011 and (f7, f3) == (0, 6): wb = a | b
        elif op == 0b0110011 and (f7, f3) == (0, 4): wb = a ^ b
        elif op == 0b0110011 and (f7, f3) == (0, 2): wb = int(sa < sb)
        elif op == 0b0010011 and f3 == 0: wb = (a + imm_i) & MASK
        elif op == 0b0010011 and f3 == 7: wb = a & (imm_i & MASK)
        elif op == 0b0010011 and f3 == 6: wb = a | (imm_i & MASK)
        elif op == 0b0000011 and f3 == 2:
            addr = (a + imm_i) & MASK
            wb = dmem[addr >> 2] if addr < 256 and addr % 4 == 0 else 0
        elif op == 0b0100011 and f3 == 2:
            addr = (a + imm_s) & MASK
            if addr < 256 and addr % 4 == 0:
                dmem[addr >> 2] = b
            elif addr == LED_ADDR:
                led = b & 0xFF
                led_history.append(led)
        elif op == 0b1100011 and f3 == 0:
            if a == b: next_pc = (pc + imm_b) & MASK
        elif op == 0b1100011 and f3 == 1:
            if a != b: next_pc = (pc + imm_b) & MASK
        elif op == 0b1101111:
            wb, next_pc = (pc + 4) & MASK, (pc + imm_j) & MASK
        elif op == 0b0110111:
            wb = instr & 0xFFFFF000
        else:
            illegal += 1                       # treated as NOP
        if wb is not None and rd != 0:
            regs[rd] = wb
        if next_pc == pc:                      # jal x0, self -> finished
            break
        pc = next_pc & ~3
    return regs, dmem, led, led_history, pc, illegal


def main():
    words = [int(l, 16) for l in Path(sys.argv[1]).read_text().split()]
    regs, dmem, led, hist, pc, illegal = run(words)
    print(f"final pc = 0x{pc:02X}   illegal instructions seen = {illegal}")
    for i in range(1, 32):
        print(f"x{i:<2} = 0x{regs[i]:08X} ({sext(regs[i], 32)})")
    print("non-zero data memory words:",
          {f"mem[{i}]": f"0x{v:08X}" for i, v in enumerate(dmem) if v})
    print(f"LED = 0x{led:02X}   LED writes that changed value: "
          f"{[hex(h) for h in hist]}")


if __name__ == "__main__":
    main()
