// tb_alu.v - self-checking testbench for alu.v
`timescale 1ns/1ps
module tb_alu;

    reg  [31:0] a, b;
    reg  [3:0]  alu_ctrl; // ALU control code
    wire [31:0] result;
    wire        zero;

    integer errors; // count of failed tests
    integer tests; // count of tests run

    alu dut (.a(a), .b(b), .alu_ctrl(alu_ctrl), .result(result), .zero(zero)); // Instantiate the ALU module under test (dut)

    // Apply inputs, wait, compare result and zero flag with expected values.
    task check;
        input [8*24-1:0] name; // name of the test, max 24 chars
        input [3:0]      ctrl; // ALU control code
        input [31:0]     in_a;
        input [31:0]     in_b;
        input [31:0]     expected; // expected result of the operation
        begin
            a = in_a; b = in_b; alu_ctrl = ctrl;
            #1;
            tests = tests + 1;
            if (result !== expected || zero !== (expected == 32'd0)) begin // check both result and zero flag
                errors = errors + 1;
                $display("FAIL: %0s a=%h b=%h got=%h zero=%b expected=%h", // display failure message
                         name, in_a, in_b, result, zero, expected);
            end else begin
                $display("PASS: %0s result=%h", name, result);
            end
        end
    endtask

    initial begin
        $dumpfile("sim/waves/tb_alu.vcd"); // dump waveform to file for viewing in GTKWave
        $dumpvars(0, tb_alu); // dump all variables in this module and below
        errors = 0; tests = 0;

        check("ADD positive",       4'd0, 32'd10,         32'd20,        32'd30); // 10 + 20 = 30
        check("ADD wraparound",     4'd0, 32'hFFFFFFFF,   32'd1,         32'd0); // 0xFFFFFFFF + 1 = 0 (wraparound)
        check("SUB positive",       4'd1, 32'd30,         32'd12,        32'd18); // 30 - 12 = 18
        check("SUB negative result",4'd1, 32'd5,          32'd10,        32'hFFFFFFFB);       // 5 - 10 = -5 (0xFFFFFFFB)
        check("SUB equal (zero)",   4'd1, 32'd7,          32'd7,         32'd0);  // 7 - 7 = 0
        check("AND",                4'd2, 32'hFF00FF00,   32'h0FF00FF0,  32'h0F000F00);
        check("OR",                 4'd3, 32'hFF00FF00,   32'h0FF00FF0,  32'hFFF0FFF0);
        check("XOR",                4'd4, 32'hFF00FF00,   32'h0FF00FF0,  32'hF0F0F0F0);
        check("SLT pos a<b",        4'd5, 32'd3,          32'd9,         32'd1);
        check("SLT pos a>b",        4'd5, 32'd9,          32'd3,         32'd0);
        check("SLT equal",          4'd5, 32'd4,          32'd4,         32'd0);
        check("SLT neg < pos",      4'd5, 32'hFFFFFFFF,   32'd1,         32'd1);
        check("SLT pos < neg",      4'd5, 32'd1,          32'hFFFFFFFF,  32'd0);
        check("SLT neg < neg",      4'd5, 32'hFFFFFFF0,   32'hFFFFFFFF,  32'd1);
        check("Invalid ctrl -> 0",  4'd15,32'h12345678,   32'h9ABCDEF0,  32'd0);

        $display("--------------------------------------");
        $display("Tests run: %0d   Errors: %0d", tests, errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
