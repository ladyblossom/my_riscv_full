# test_isa.s - self-check program for the testbench (tb/tb_riscv.v, phase 1)
# Exercises all 15 instructions except the LED/invalid-address cases (test_mem.s).
# Registers are reset to 0, so a register we never write still reads 0.
# Expected final register values are checked by the testbench.

# ---- operands ----------------------------------------------------------
        addi x1,  x0, 10          # x1  = 10
        addi x2,  x0, 3           # x2  = 3
# ---- R-type ------------------------------------------------------------
        add  x3,  x1, x2          # x3  = 13
        sub  x4,  x1, x2          # x4  = 7
        and  x5,  x1, x2          # x5  = 10 & 3  = 2
        or   x6,  x1, x2          # x6  = 10 | 3  = 11
        xor  x7,  x1, x2          # x7  = 10 ^ 3  = 9
        slt  x8,  x2, x1          # x8  = (3 < 10) = 1
# ---- signed SLT and negative ADDI -------------------------------------
        addi x9,  x0, -5          # x9  = -5 (0xFFFFFFFB)
        slt  x10, x9, x1          # x10 = (-5 < 10) = 1  (signed compare)
        slt  x11, x1, x9          # x11 = (10 < -5) = 0
# ---- I-type ------------------------------------------------------------
        addi x12, x1, 100         # x12 = 110
        andi x13, x1, 6           # x13 = 10 & 6 = 2
        ori  x14, x1, 5           # x14 = 10 | 5 = 15
# ---- LUI ---------------------------------------------------------------
        lui  x15, 0x12345         # x15 = 0x12345000
        lui  x16, 0xFFFFF         # x16 = 0xFFFFF000
# ---- writes to x0 must be ignored -------------------------------------
        addi x0,  x1, 7           # tries to write 17 into x0
        add  x17, x0, x1          # x17 = 0 + 10 = 10 (x0 still reads 0)
# ---- LW / SW -----------------------------------------------------------
        sw   x3,  0(x0)           # mem[0] = 13
        sw   x4,  4(x0)           # mem[1] = 7
        sw   x5,  8(x0)           # mem[2] = 2
        lw   x18, 0(x0)           # x18 = 13
        lw   x19, 4(x0)           # x19 = 7
        lw   x22, 8(x0)           # x22 = 2
        addi x20, x0, 16          # x20 = 16 (base register)
        sw   x6,  -4(x20)         # address 16-4 = 12 -> mem[3] = 11 (negative offset)
        lw   x21, 12(x0)          # x21 = 11
# ---- BEQ taken / not taken --------------------------------------------
        addi x23, x0, 0
        beq  x1,  x1, beq_t       # 10 == 10 -> taken, skips next instruction
        addi x23, x0, 99          # must be skipped
beq_t:  addi x23, x23, 1          # x23 = 1
        addi x24, x0, 0
        beq  x1,  x2, beq_n       # 10 != 3 -> not taken
        addi x24, x24, 5          # executed: x24 = 5
beq_n:  addi x24, x24, 1          # x24 = 6
# ---- BNE taken / not taken --------------------------------------------
        addi x25, x0, 0
        bne  x1,  x2, bne_t       # 10 != 3 -> taken
        addi x25, x0, 99          # must be skipped
bne_t:  addi x25, x25, 1          # x25 = 1
        addi x26, x0, 0
        bne  x1,  x1, bne_n       # 10 == 10 -> not taken
        addi x26, x26, 5          # executed: x26 = 5
bne_n:  addi x26, x26, 1          # x26 = 6
# ---- backward branch loop ---------------------------------------------
        addi x27, x0, 0           # counter
loop:   addi x27, x27, 1
        bne  x27, x2, loop        # loops until x27 == 3 (x2 = 3)
# ---- JAL and return address -------------------------------------------
        jal  x29, jal_t           # x29 = address of this jal + 4
        addi x30, x0, 99          # must be skipped
jal_t:  addi x30, x30, 1          # x30 = 1
# ---- unsupported instructions must act as NOPs ------------------------
        .word 0x00209FB3          # sll  x31, x1, x2   (unsupported R-type funct3)
        .word 0x02209FB3          # mul  x31, x1, x2   (funct7 = 0000001, unsupported)
        .word 0x00000F83          # lb   x31, 0(x0)    (unsupported load width)
        .word 0x00100823          # sb   x1, 16(x0)    (unsupported store width)
        .word 0x0050AF93          # slti x31, x1, 5    (unsupported OP-IMM funct3)
# ---- finished: spin here ----------------------------------------------
done:   jal  x0, done
