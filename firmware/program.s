# program.s - FPGA demo: LED counter 1..10, then stop with 10 (0x0A) on the LEDs
#
# x1 = counter, x2 = LED address (0x100), x3 = limit (10)
# Each loop iteration is 4 instructions, so with the processor clock enable
# at N Hz the LED value changes N/4 times per second.
        addi x1, x0, 0            # counter = 0
        addi x2, x0, 0x100        # x2 = address of the LED register
        addi x3, x0, 10           # x3 = final count
loop:   addi x1, x1, 1            # counter = counter + 1
        sw   x1, 0(x2)            # LED register = counter
        sw   x1, 0(x0)            # also keep a copy in data memory word 0
        bne  x1, x3, loop         # repeat until counter == 10
        lw   x5, 0(x0)            # read the copy back (exercises LW)
        sw   x5, 0(x2)            # LED register = 10 (0x0A), final result
done:   jal  x0, done             # stop here forever
