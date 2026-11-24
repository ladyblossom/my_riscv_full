// tb_control_unit.v - self-checking testbench for control_unit.v
// Checks the decode of all 15 supported instructions and that unsupported
// encodings produce NOP controls (no write, no branch, no jump) plus `illegal`.
// Words come from scripts/assemble.py; expected control values come from the
// architecture table in docs/architecture.md.
`timescale 1ns/1ps
module tb_control_unit;

    reg  [31:0] instr;
    wire        reg_write, alu_src, mem_write, branch_eq, branch_ne, jump, illegal;
    wire [1:0]  wb_sel;
    wire [3:0]  alu_ctrl;
    integer errors;
    integer tests;

    control_unit dut (
        .instr(instr), .reg_write(reg_write), .alu_src(alu_src),
        .mem_write(mem_write), .branch_eq(branch_eq), .branch_ne(branch_ne),
        .jump(jump), .wb_sel(wb_sel), .alu_ctrl(alu_ctrl), .illegal(illegal)
    );

    task check;
        input [8*32-1:0] name;
        input [31:0]     word;
        input e_reg_write, e_alu_src, e_mem_write, e_branch_eq, e_branch_ne, e_jump;
        input [1:0]      e_wb_sel;
        input [3:0]      e_alu_ctrl;
        input            e_illegal;
        begin
            instr = word;
            #1;
            tests = tests + 1;
            if ({reg_write, alu_src, mem_write, branch_eq, branch_ne, jump, wb_sel, alu_ctrl, illegal} !==
                {e_reg_write, e_alu_src, e_mem_write, e_branch_eq, e_branch_ne, e_jump, e_wb_sel, e_alu_ctrl, e_illegal}) begin
                errors = errors + 1;
                $display("FAIL: %0s instr=%h", name, word);
                $display("      got      rw=%b src=%b mw=%b beq=%b bne=%b jmp=%b wb=%0d alu=%0d ill=%b",
                         reg_write, alu_src, mem_write, branch_eq, branch_ne, jump, wb_sel, alu_ctrl, illegal);
                $display("      expected rw=%b src=%b mw=%b beq=%b bne=%b jmp=%b wb=%0d alu=%0d ill=%b",
                         e_reg_write, e_alu_src, e_mem_write, e_branch_eq, e_branch_ne, e_jump, e_wb_sel, e_alu_ctrl, e_illegal);
            end else begin
                $display("PASS: %0s", name);
            end
        end
    endtask

    initial begin
        $dumpfile("sim/waves/tb_control_unit.vcd");
        $dumpvars(0, tb_control_unit);
        errors = 0; tests = 0;

        //     name                    instr          rw    src   mw    beq   bne   jmp   wb     alu    ill
        check("ADD", 32'h002081B3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b0);
        check("SUB", 32'h402081B3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd1, 1'b0);
        check("AND", 32'h0020F1B3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd2, 1'b0);
        check("OR", 32'h0020E1B3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd3, 1'b0);
        check("XOR", 32'h0020C1B3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd4, 1'b0);
        check("SLT", 32'h0020A1B3, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd5, 1'b0);
        check("ADDI", 32'h00708193, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b0);
        check("ANDI", 32'h0070F193, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd2, 1'b0);
        check("ORI", 32'h0070E193, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd3, 1'b0);
        check("LW", 32'h0040A183, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 2'd1, 4'd0, 1'b0);
        check("SW", 32'h0030A223, 1'b0, 1'b1, 1'b1, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b0);
        check("BEQ", 32'h00208463, 1'b0, 1'b0, 1'b0, 1'b1, 1'b0, 1'b0, 2'd0, 4'd1, 1'b0);
        check("BNE", 32'h00209463, 1'b0, 1'b0, 1'b0, 1'b0, 1'b1, 1'b0, 2'd0, 4'd1, 1'b0);
        check("JAL", 32'h008000EF, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b1, 2'd2, 4'd0, 1'b0);
        check("LUI", 32'h123451B7, 1'b1, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd3, 4'd0, 1'b0);
        check("sll  (R-type funct3=001)", 32'h00209FB3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("mul  (funct7=0000001)", 32'h02209FB3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("sub with funct3=111", 32'h4020F1B3, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("lb   (load funct3=000)", 32'h00000F83, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("sb   (store funct3=000)", 32'h00100823, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("slti (op-imm funct3=010)", 32'h0050AF93, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("xori (op-imm funct3=100)", 32'h0050C193, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("blt  (branch funct3=100)", 32'h0020C463, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("jalr (opcode 1100111)", 32'h000080E7, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("auipc (opcode 0010111)", 32'h00001097, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("ecall (opcode 1110011)", 32'h00000073, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("all-zero word", 32'h00000000, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);
        check("all-ones word", 32'hFFFFFFFF, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 1'b0, 2'd0, 4'd0, 1'b1);

        $display("--------------------------------------");
        $display("Tests run: %0d   Errors: %0d", tests, errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
