// tb_imm_gen.v - self-checking testbench for imm_gen.v
// Instruction words were produced by scripts/assemble.py (or its field encoders);
// expected immediates were computed independently from the RISC-V specification.
`timescale 1ns/1ps
module tb_imm_gen;

    reg  [31:0] instr;
    wire [31:0] imm;
    integer errors;
    integer tests;

    imm_gen dut (.instr(instr), .imm(imm));

    task check;
        input [8*40-1:0] name;
        input [31:0]     word;
        input [31:0]     expected;
        begin
            instr = word;
            #1;
            tests = tests + 1;
            if (imm !== expected) begin
                errors = errors + 1;
                $display("FAIL: %0s instr=%h got=%h expected=%h", name, word, imm, expected);
            end else begin
                $display("PASS: %0s imm=%h", name, imm);
            end
        end
    endtask

    initial begin
        $dumpfile("sim/waves/tb_imm_gen.vcd");
        $dumpvars(0, tb_imm_gen);
        errors = 0; tests = 0;

        check("I-type addi imm=5", 32'h00500093, 32'h00000005);
        check("I-type addi imm=-1", 32'hFFF00093, 32'hFFFFFFFF);
        check("I-type addi imm=2047", 32'h7FF00093, 32'h000007FF);
        check("I-type addi imm=-2048", 32'h80000093, 32'hFFFFF800);
        check("I-type andi imm=15", 32'h00F17093, 32'h0000000F);
        check("I-type ori imm=-2", 32'hFFE16093, 32'hFFFFFFFE);
        check("I-type lw imm=8", 32'h00802283, 32'h00000008);
        check("I-type lw imm=-4", 32'hFFC12283, 32'hFFFFFFFC);
        check("S-type sw imm=0", 32'h00102023, 32'h00000000);
        check("S-type sw imm=-4", 32'hFE102E23, 32'hFFFFFFFC);
        check("S-type sw imm=2047", 32'h7E102FA3, 32'h000007FF);
        check("S-type sw imm=-2048", 32'h80102023, 32'hFFFFF800);
        check("S-type sw imm=256", 32'h10102023, 32'h00000100);
        check("S-type sw imm=677", 32'h2A1022A3, 32'h000002A5);
        check("B-type beq offset=8", 32'h00208463, 32'h00000008);
        check("B-type beq offset=-8", 32'hFE208CE3, 32'hFFFFFFF8);
        check("B-type beq offset=4094", 32'h7E208FE3, 32'h00000FFE);
        check("B-type beq offset=-4096", 32'h80208063, 32'hFFFFF000);
        check("B-type beq offset=2048", 32'h002080E3, 32'h00000800);
        check("B-type beq offset=-2048", 32'h802080E3, 32'hFFFFF800);
        check("B-type beq offset=124", 32'h06208E63, 32'h0000007C);
        check("B-type beq offset=2726", 32'h2A2083E3, 32'h00000AA6);
        check("B-type bne offset=-8", 32'hFE209CE3, 32'hFFFFFFF8);
        check("U-type lui imm20=0x12345", 32'h123450B7, 32'h12345000);
        check("U-type lui imm20=0xFFFFF", 32'hFFFFF0B7, 32'hFFFFF000);
        check("U-type lui imm20=0x00000", 32'h000000B7, 32'h00000000);
        check("U-type lui imm20=0x80000", 32'h800000B7, 32'h80000000);
        check("J-type jal offset=8", 32'h008000EF, 32'h00000008);
        check("J-type jal offset=-8", 32'hFF9FF0EF, 32'hFFFFFFF8);
        check("J-type jal offset=1048574", 32'h7FFFF0EF, 32'h000FFFFE);
        check("J-type jal offset=-1048576", 32'h800000EF, 32'hFFF00000);
        check("J-type jal offset=2048", 32'h001000EF, 32'h00000800);
        check("J-type jal offset=4096", 32'h000010EF, 32'h00001000);
        check("J-type jal offset=2046", 32'h7FE000EF, 32'h000007FE);
        check("J-type jal offset=-2050", 32'hFFEFF0EF, 32'hFFFFF7FE);
        check("R-type add (no immediate)", 32'h002081B3, 32'h00000000);
        check("unknown opcode 0x7F", 32'hFFFFFFFF, 32'h00000000);

        $display("--------------------------------------");
        $display("Tests run: %0d   Errors: %0d", tests, errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
