#!/usr/bin/env python3
"""
assemble.py - tiny assembler for the 15-instruction RV32I subset of MNE303 P1.

Usage (from the project root):
    python3 scripts/assemble.py firmware/program.s

Outputs:
    firmware/program.hex   64 lines, one 32-bit word (8 hex digits) per line,
                           padded with NOPs (addi x0,x0,0 = 00000013)
    firmware/program.lst   listing: address, machine code, source line

Supported syntax:
    label:                   labels (may share a line with an instruction)
    # comment                comments
    add/sub/and/or/xor/slt rd, rs1, rs2
    addi/andi/ori          rd, rs1, imm
    lw rd, imm(rs1)        sw rs2, imm(rs1)
    beq/bne rs1, rs2, label
    jal rd, label
    lui rd, imm20
    .word 0xXXXXXXXX       raw word (used for unsupported-instruction tests)
"""
import re
import sys
from pathlib import Path

NOP = 0x00000013
MEM_WORDS = 64

R_TYPE = {  # name: (funct7, funct3)
    "add": (0x00, 0b000), "sub": (0x20, 0b000), "and": (0x00, 0b111),
    "or":  (0x00, 0b110), "xor": (0x00, 0b100), "slt": (0x00, 0b010),
}
I_TYPE = {"addi": 0b000, "andi": 0b111, "ori": 0b110}
B_TYPE = {"beq": 0b000, "bne": 0b001}

OP_R, OP_I, OP_LOAD, OP_STORE = 0b0110011, 0b0010011, 0b0000011, 0b0100011
OP_BRANCH, OP_JAL, OP_LUI = 0b1100011, 0b1101111, 0b0110111


def reg(tok):
    m = re.fullmatch(r"x(\d+)", tok.strip())
    if not m or not 0 <= int(m.group(1)) <= 31:
        raise ValueError(f"bad register '{tok}'")
    return int(m.group(1))


def num(tok):
    return int(tok.strip(), 0)


def check_range(value, lo, hi, what):
    if not lo <= value <= hi:
        raise ValueError(f"{what} {value} out of range [{lo}, {hi}]")


def enc_r(f7, rs2, rs1, f3, rd, op):
    return (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_i(imm, rs1, f3, rd, op):
    check_range(imm, -2048, 2047, "I-type immediate")
    return ((imm & 0xFFF) << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | op


def enc_s(imm, rs2, rs1, f3, op):
    check_range(imm, -2048, 2047, "S-type immediate")
    return (((imm >> 5) & 0x7F) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) \
        | ((imm & 0x1F) << 7) | op


def enc_b(imm, rs2, rs1, f3, op):
    check_range(imm, -4096, 4094, "B-type offset")
    if imm % 2:
        raise ValueError("branch offset must be even")
    return (((imm >> 12) & 1) << 31) | (((imm >> 5) & 0x3F) << 25) | (rs2 << 20) \
        | (rs1 << 15) | (f3 << 12) | (((imm >> 1) & 0xF) << 8) \
        | (((imm >> 11) & 1) << 7) | op


def enc_u(imm20, rd, op):
    check_range(imm20, 0, 0xFFFFF, "U-type immediate")
    return (imm20 << 12) | (rd << 7) | op


def enc_j(imm, rd, op):
    check_range(imm, -(1 << 20), (1 << 20) - 2, "J-type offset")
    if imm % 2:
        raise ValueError("jump offset must be even")
    return (((imm >> 20) & 1) << 31) | (((imm >> 1) & 0x3FF) << 21) \
        | (((imm >> 11) & 1) << 20) | (((imm >> 12) & 0xFF) << 12) | (rd << 7) | op


def split_operands(text):
    return [t.strip() for t in text.split(",")] if text.strip() else []


def mem_operand(tok):
    m = re.fullmatch(r"(-?\w+)\((x\d+)\)", tok.strip())
    if not m:
        raise ValueError(f"bad memory operand '{tok}', expected imm(xN)")
    return num(m.group(1)), reg(m.group(2))


def assemble_instr(mnem, ops, pc, labels):
    if mnem in R_TYPE:
        f7, f3 = R_TYPE[mnem]
        return enc_r(f7, reg(ops[2]), reg(ops[1]), f3, reg(ops[0]), OP_R)
    if mnem in I_TYPE:
        return enc_i(num(ops[2]), reg(ops[1]), I_TYPE[mnem], reg(ops[0]), OP_I)
    if mnem == "lw":
        imm, rs1 = mem_operand(ops[1])
        return enc_i(imm, rs1, 0b010, reg(ops[0]), OP_LOAD)
    if mnem == "sw":
        imm, rs1 = mem_operand(ops[1])
        return enc_s(imm, reg(ops[0]), rs1, 0b010, OP_STORE)
    if mnem in B_TYPE:
        return enc_b(labels[ops[2]] - pc, reg(ops[1]), reg(ops[0]), B_TYPE[mnem], OP_BRANCH)
    if mnem == "jal":
        return enc_j(labels[ops[1]] - pc, reg(ops[0]), OP_JAL)
    if mnem == "lui":
        return enc_u(num(ops[1]), reg(ops[0]), OP_LUI)
    raise ValueError(f"unsupported mnemonic '{mnem}'")


def parse(lines):
    """Return list of (source_line, mnemonic, operand_text, pc) and label table."""
    items, labels, pc = [], {}, 0
    for raw in lines:
        text = raw.split("#")[0].strip()
        while True:
            m = re.match(r"^(\w+):\s*(.*)$", text)
            if not m:
                break
            labels[m.group(1)] = pc
            text = m.group(2)
        if not text:
            continue
        parts = text.split(None, 1)
        items.append((raw.rstrip(), parts[0].lower(), parts[1] if len(parts) > 1 else "", pc))
        pc += 4
    return items, labels


def assemble_file(path):
    items, labels = parse(Path(path).read_text().splitlines())
    if len(items) > MEM_WORDS:
        raise ValueError(f"program has {len(items)} instructions, memory holds {MEM_WORDS}")
    words = []
    for src, mnem, optext, pc in items:
        try:
            if mnem == ".word":
                words.append(int(optext.strip(), 0) & 0xFFFFFFFF)
            else:
                words.append(assemble_instr(mnem, split_operands(optext), pc, labels))
        except (ValueError, KeyError, IndexError) as exc:
            raise ValueError(f"{path}: '{src.strip()}': {exc}") from exc
    return items, labels, words


def main():
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    src = Path(sys.argv[1])
    try:
        items, labels, words = assemble_file(src)
    except ValueError as exc:
        print(f"ERROR: {exc}")
        return 1
    hex_path, lst_path = src.with_suffix(".hex"), src.with_suffix(".lst")
    padded = words + [NOP] * (MEM_WORDS - len(words))
    hex_path.write_text("".join(f"{w:08x}\n" for w in padded))
    with lst_path.open("w") as f:
        for (srcline, _, _, pc), w in zip(items, words):
            f.write(f"0x{pc:02X}  {w:08x}  {srcline.strip()}\n")
    print(f"{src}: {len(words)} instructions -> {hex_path} ({MEM_WORDS} words) and {lst_path}")
    for name, addr in labels.items():
        print(f"  label {name} = 0x{addr:02X}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
