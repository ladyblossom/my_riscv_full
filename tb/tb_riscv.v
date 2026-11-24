// tb_riscv.v - self-checking system testbench for riscv_top
//
// Runs three programs on the same processor and checks the results:
//   phase 1  firmware/test_isa.hex : all 15 instructions, branches, JAL, x0,
//                                    unsupported instructions, clock enable, reset
//   phase 2  firmware/test_mem.hex : LED register, invalid memory accesses
//   phase 3  firmware/program.hex  : the FPGA demo program (LED counter)
// Expected values were computed independently by scripts/rv_model.py.
//
// Run from the project root (~/my_riscv) so the .hex paths resolve.
`timescale 1ns/1ps
module tb_riscv;

    // Addresses of the final "jal x0, done" spin loop in each program (see firmware/*.lst)
    localparam [31:0] ISA_DONE_PC  = 32'h000000D8;
    localparam [31:0] MEM_DONE_PC  = 32'h00000050;
    localparam [31:0] DEMO_DONE_PC = 32'h00000024;

    reg        clk, rst, en;
    wire [7:0] led_out;
    integer    errors, tests;
    integer    led_changes;
    integer    illegal_count;
    integer    cycles;
    reg [31:0] saved_pc;

    riscv_top #(.IMEM_FILE("firmware/test_isa.hex")) dut (
        .clk(clk), .rst(rst), .en(en), .led_out(led_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // count LED output changes
    always @(led_out) led_changes = led_changes + 1;

    // count executed unsupported instructions
    always @(posedge clk)
        if (en && !rst && dut.illegal_instr === 1'b1)
            illegal_count = illegal_count + 1;

    // ------------------------------------------------------------------
    // helper tasks
    // ------------------------------------------------------------------
    task check32;
        input [8*36-1:0] name;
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

    task check_reg;
        input [8*28-1:0] name;
        input integer    n;
        input [31:0]     expected;
        begin
            tests = tests + 1;
            if (dut.u_core.u_rf.regs[n] !== expected) begin
                errors = errors + 1;
                $display("FAIL: x%0d (%0s) got=%h expected=%h",
                         n, name, dut.u_core.u_rf.regs[n], expected);
            end else begin
                $display("PASS: x%0d (%0s) = %h", n, name, expected);
            end
        end
    endtask

    task check_dmem;
        input [8*28-1:0] name;
        input integer    idx;
        input [31:0]     expected;
        begin
            tests = tests + 1;
            if (dut.u_dmem.mem[idx] !== expected) begin
                errors = errors + 1;
                $display("FAIL: mem[%0d] (%0s) got=%h expected=%h",
                         idx, name, dut.u_dmem.mem[idx], expected);
            end else begin
                $display("PASS: mem[%0d] (%0s) = %h", idx, name, expected);
            end
        end
    endtask

    // after reset: PC = 0, x1..x31 = 0, LED = 0
    task check_reset_state;
        input [8*20-1:0] label;
        integer i;
        reg     bad;
        begin
            bad = 1'b0;
            for (i = 1; i < 32; i = i + 1)
                if (dut.u_core.u_rf.regs[i] !== 32'd0) bad = 1'b1;
            tests = tests + 1;
            if (dut.u_core.u_pc.pc !== 32'd0 || bad || led_out !== 8'd0) begin
                errors = errors + 1;
                $display("FAIL: %0s pc=%h regs_cleared=%b led=%h",
                         label, dut.u_core.u_pc.pc, !bad, led_out);
            end else begin
                $display("PASS: %0s -> PC=0, x1..x31=0, LED=0", label);
            end
        end
    endtask

    task load_program;
        input integer which;
        begin
            case (which)
                0:       $readmemh("firmware/test_isa.hex", dut.u_imem.mem);
                1:       $readmemh("firmware/test_mem.hex", dut.u_imem.mem);
                default: $readmemh("firmware/program.hex",  dut.u_imem.mem);
            endcase
        end
    endtask

    task apply_reset;
        input integer n_cycles;
        begin
            @(negedge clk);
            rst = 1'b1;
            repeat (n_cycles) @(posedge clk);
            #1;
        end
    endtask

    task release_reset;
        begin
            @(negedge clk);
            rst = 1'b0;
        end
    endtask

    // run until the PC reaches the final spin loop (or time out)
    task run_until;
        input [31:0] done_pc;
        begin
            cycles = 0;
            while (dut.u_core.u_pc.pc !== done_pc && cycles < 2000) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
            end
            tests = tests + 1;
            if (cycles >= 2000) begin
                errors = errors + 1;
                $display("FAIL: program did not reach its done loop (pc=%h)", dut.u_core.u_pc.pc);
            end else begin
                $display("PASS: program reached done loop at PC=%h after %0d cycles", done_pc, cycles);
            end
            repeat (3) @(posedge clk);
            #1;
        end
    endtask

    // global watchdog
    initial begin
        #2_000_000;
        $display("FAIL: global simulation timeout");
        $finish;
    end

    // ------------------------------------------------------------------
    // main test sequence
    // ------------------------------------------------------------------
    initial begin
        $dumpfile("sim/waves/tb_riscv.vcd");
        $dumpvars(0, tb_riscv);
        errors = 0; tests = 0; led_changes = 0; illegal_count = 0;
        en = 1'b1; rst = 1'b1;

        // ===== phase 1: instruction-set test =============================
        $display("=== PHASE 1: instruction set (test_isa.hex) ===");
        load_program(0);
        repeat (3) @(posedge clk);
        #1;
        check_reset_state("power-on reset");
        release_reset;
        led_changes = 0;

        // clock enable: PC must hold while en = 0
        repeat (10) @(posedge clk);
        #1;
        @(negedge clk) en = 1'b0;
        saved_pc = dut.u_core.u_pc.pc;
        repeat (5) @(posedge clk);
        #1;
        check32("PC holds while en=0", dut.u_core.u_pc.pc, saved_pc);
        @(negedge clk) en = 1'b1;

        // reset in the middle of a run, then start over
        repeat (10) @(posedge clk);
        #1;
        apply_reset(2);
        check_reset_state("mid-run reset");
        release_reset;
        led_changes = 0;
        illegal_count = 0;

        run_until(ISA_DONE_PC);

        check_reg("ADD  10+3",            3,  32'd13);
        check_reg("SUB  10-3",            4,  32'd7);
        check_reg("AND  10&3",            5,  32'd2);
        check_reg("OR   10|3",            6,  32'd11);
        check_reg("XOR  10^3",            7,  32'd9);
        check_reg("SLT  3<10",            8,  32'd1);
        check_reg("ADDI -5",              9,  32'hFFFFFFFB);
        check_reg("SLT  -5<10 (signed)",  10, 32'd1);
        check_reg("SLT  10<-5 (signed)",  11, 32'd0);
        check_reg("ADDI 10+100",          12, 32'd110);
        check_reg("ANDI 10&6",            13, 32'd2);
        check_reg("ORI  10|5",            14, 32'd15);
        check_reg("LUI  0x12345",         15, 32'h12345000);
        check_reg("LUI  0xFFFFF",         16, 32'hFFFFF000);
        check_reg("x0 stayed zero",       17, 32'd10);
        check_reg("LW mem[0]",            18, 32'd13);
        check_reg("LW mem[1]",            19, 32'd7);
        check_reg("base register",        20, 32'd16);
        check_reg("LW mem[3] (neg offset)", 21, 32'd11);
        check_reg("LW mem[2]",            22, 32'd2);
        check_reg("BEQ taken",            23, 32'd1);
        check_reg("BEQ not taken",        24, 32'd6);
        check_reg("BNE taken",            25, 32'd1);
        check_reg("BNE not taken",        26, 32'd6);
        check_reg("backward branch loop", 27, 32'd3);
        check_reg("loop limit unused",    28, 32'd0);
        check_reg("JAL return address",   29, 32'h000000BC);
        check_reg("JAL skipped 1 instr",  30, 32'd1);
        check_reg("unsupported = NOP",    31, 32'd0);
        check_dmem("SW word 0",           0,  32'd13);
        check_dmem("SW word 1",           1,  32'd7);
        check_dmem("SW word 2",           2,  32'd2);
        check_dmem("SW neg offset word 3", 3, 32'd11);
        check_dmem("sb ignored (word 4)", 4,  32'd0);
        check32("unsupported instr count", illegal_count, 32'd5);
        check32("LED untouched in phase 1", {24'd0, led_out}, 32'd0);

        // ===== phase 2: LED register and invalid accesses ================
        $display("=== PHASE 2: LED + invalid memory (test_mem.hex) ===");
        apply_reset(3);
        load_program(1);
        release_reset;
        led_changes = 0;
        run_until(MEM_DONE_PC);

        check32("LED = low 8 bits of last SW", {24'd0, led_out}, 32'h00000055);
        check32("LED changed exactly twice",   led_changes,      32'd2);
        check_reg("LED src value x20",     20, 32'h1234505A);
        check_reg("LED src value x9",       9, 32'h00000155);
        check_reg("LW last word (0xFC)",    4, 32'd10);
        check_reg("invalid load 0x200",     5, 32'd0);
        check_reg("misaligned load",        6, 32'd0);
        check_reg("LED is write-only",      7, 32'd0);
        check_reg("mem[0] not overwritten", 8, 32'd13);
        check_dmem("mem[0] after bad SWs",  0, 32'd13);
        check_dmem("mem[63] (addr 0xFC)",  63, 32'd10);

        // ===== phase 3: FPGA demo program ================================
        $display("=== PHASE 3: demo program (program.hex) ===");
        apply_reset(3);
        load_program(2);
        release_reset;
        led_changes = 0;
        run_until(DEMO_DONE_PC);

        check32("demo final LED = 0x0A",        {24'd0, led_out}, 32'h0000000A);
        check32("demo LED counted 1..10 (10 changes)", led_changes, 32'd10);
        check_reg("demo counter",   1, 32'd10);
        check_reg("demo LW result", 5, 32'd10);
        check_dmem("demo mem[0]",   0, 32'd10);

        // ===== reset behaviour ===========================================
        $display("=== RESET behaviour ===");
        apply_reset(2);
        check_reset_state("final reset");
        check_dmem("reset keeps data memory", 0, 32'd10);

        $display("======================================");
        $display("Tests run: %0d   Errors: %0d", tests, errors);
        if (errors == 0) $display("ALL TESTS PASSED");
        else             $display("SOME TESTS FAILED");
        $finish;
    end

endmodule
