# demo_add.s - tiny program for the DigitalJS schematic: 10 + 3 = 13 on the LEDs
        addi x1, x0, 10           # x1 = 10
        addi x2, x0, 3            # x2 = 3
        add  x3, x1, x2           # x3 = 13  (the ADD we trace)
        addi x4, x0, 0x100        # x4 = LED address
        sw   x3, 0(x4)            # LED register = 13 (0x0D)
done:   jal  x0, done
