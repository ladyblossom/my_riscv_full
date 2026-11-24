# test_mem.s - memory map, LED register and invalid-access tests
# (tb/tb_riscv.v, phase 2).  The data memory words are 0x00..0xFC,
# the LED register is at 0x100.
        addi x3,  x0, 13
        sw   x3,  0(x0)           # mem[0] = 13
        addi x1,  x0, 10
        lui  x20, 0x12345
        ori  x20, x20, 0x5A       # x20 = 0x1234505A
        sw   x20, 0x100(x0)       # LED register = low 8 bits = 0x5A
        addi x9,  x0, 0x155
        sw   x9,  0x100(x0)       # LED register = 0x55 (0x155 truncated to 8 bits)
# ---- invalid stores: must change neither memory nor the LED -----------
        sw   x1,  0x200(x0)       # address 0x200: outside every region
        sw   x1,  2(x0)           # misaligned address
        sw   x1,  0x104(x0)       # just above the LED register: invalid
# ---- last valid data word ---------------------------------------------
        sw   x1,  252(x0)         # address 0xFC -> mem[63] = 10
        lw   x4,  252(x0)         # x4 = 10
# ---- invalid loads must return 0 --------------------------------------
        addi x5,  x0, 77
        lw   x5,  0x200(x0)       # x5 = 0
        addi x6,  x0, 77
        lw   x6,  2(x0)           # misaligned: x6 = 0
        addi x7,  x0, 77
        lw   x7,  0x100(x0)       # LED register is write-only: x7 = 0
        lw   x8,  0(x0)           # x8 = 13 (mem[0] was not overwritten)
done:   jal  x0, done
