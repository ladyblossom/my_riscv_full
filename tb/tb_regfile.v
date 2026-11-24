// tb_regfile.v - self-checking testbench for regfile.v
`timescale 1ns/1ps
module tb_regfile;

    reg         clk, rst, we;
    reg  [4:0]  rs1_addr, rs2_addr, rd_addr;
    reg  [31:0] rd_data;
    wire [31:0] rs1_data, rs2_data;
    integer errors;
    integer tests;
    integer i;

    regfile dut (
        .clk(clk), .rst(rst), .we(we),
        .rs1_addr(rs1_addr), .rs2_addr(rs2_addr), .rd_addr(rd_addr),
        .rd_data(rd_data), .rs1_data(rs1_data), .rs2_data(rs2_data)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    task check;
        input [8*40-1:0] name;
        input [31:0]     got;
        input [31:0]     expected;
        begin
            tests = tests + 1;
            if (got !== expected) begin
                errors = errors + 1;
                $display("FAIL: %0s got=%h expected=%h", name, got, expected);
            end else begin
                $display("PASS: %0s = %h", name, got);
            end
        end
    endtask

    // Write one register: drive inputs away from the clock edge, then wait for the edge.
    task write_reg;
        input [4:0]  addr;
        input [31:0] data;
        begin
            @(negedge clk);
            we = 1'b1; rd_addr = addr; rd_data = data;
            @(negedge clk);
            we = 1'b0;
        end
    endtask

    initial begin
        $dumpfile("sim/waves/tb_regfile.vcd");
        $dumpvars(0, tb_regfile);
        errors = 0; tests = 0;
        we = 1'b0; rd_addr = 5'd0; rd_data = 32'd0; rs1_addr = 5'd0; rs2_addr = 5'd0;

        // ---- reset clears every register ------------------------------
        rst = 1'b1;
        repeat (2) @(posedge clk);
        @(negedge clk) rst = 1'b0;
        rs1_addr = 5'd1;  rs2_addr = 5'd31; #1;
        check("reset: x1 = 0",  rs1_data, 32'd0);
        check("reset: x31 = 0", rs2_data, 32'd0);

        // ---- basic write / read, two independent read ports -----------
        write_reg(5'd5,  32'hDEADBEEF);
        write_reg(5'd17, 32'h12345678);
        rs1_addr = 5'd5; rs2_addr = 5'd17; #1;
        check("write x5, read port 1",  rs1_data, 32'hDEADBEEF);
        check("write x17, read port 2", rs2_data, 32'h12345678);
        rs1_addr = 5'd17; rs2_addr = 5'd5; #1;
        check("swap ports: port 1 reads x17", rs1_data, 32'h12345678);
        check("swap ports: port 2 reads x5",  rs2_data, 32'hDEADBEEF);

        // ---- x0 always reads 0, writes ignored ------------------------
        write_reg(5'd0, 32'hFFFFFFFF);
        rs1_addr = 5'd0; rs2_addr = 5'd0; #1;
        check("x0 write ignored (port 1)", rs1_data, 32'd0);
        check("x0 write ignored (port 2)", rs2_data, 32'd0);

        // ---- we = 0 must not write ------------------------------------
        @(negedge clk);
        we = 1'b0; rd_addr = 5'd5; rd_data = 32'hAAAAAAAA;
        @(negedge clk);
        rs1_addr = 5'd5; #1;
        check("we=0: x5 unchanged", rs1_data, 32'hDEADBEEF);

        // ---- read during write returns the OLD value ------------------
        @(negedge clk);
        we = 1'b1; rd_addr = 5'd5; rd_data = 32'h0BADF00D;
        rs1_addr = 5'd5; #1;
        check("read during write = old value", rs1_data, 32'hDEADBEEF);
        @(negedge clk);
        we = 1'b0; #1;
        check("after the edge = new value", rs1_data, 32'h0BADF00D);

        // ---- every register x1..x31 stores its own value --------------
        for (i = 1; i < 32; i = i + 1)
            write_reg(i[4:0], 32'h1000 + i);
        for (i = 1; i < 32; i = i + 1) begin
            rs1_addr = i[4:0]; #1;
            if (rs1_data !== 32'h1000 + i) begin
                errors = errors + 1;
                $display("FAIL: x%0d got=%h expected=%h", i, rs1_data, 32'h1000 + i);
            end
        end
        tests = tests + 1;
        $display("INFO: checked all 31 registers hold distinct values");

        // ---- reset in the middle clears again -------------------------
        @(negedge clk) rst = 1'b1;
        @(negedge clk) rst = 1'b0;
        rs1_addr = 5'd5;  rs2_addr = 5'd31; #1;
        check("second reset: x5 = 0",  rs1_data, 32'd0);
        check("second reset: x31 = 0", rs2_data, 32'd0);

        $display("--------------------------------------");
        $display("Tests run: %0d   Errors: %0d", tests, errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
