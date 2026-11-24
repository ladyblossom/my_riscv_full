// alu.v - 32-bit ALU for the single-cycle RV32I subset
// Operations: ADD, SUB, AND, OR, XOR, SLT (signed)
// Purely combinational. Every case branch, including default, assigns result,
// so no latch is inferred.
module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_ctrl,
    output reg  [31:0] result,
    output wire        zero
);

    localparam [3:0] ALU_ADD = 4'd0;
    localparam [3:0] ALU_SUB = 4'd1;
    localparam [3:0] ALU_AND = 4'd2;
    localparam [3:0] ALU_OR  = 4'd3;
    localparam [3:0] ALU_XOR = 4'd4;
    localparam [3:0] ALU_SLT = 4'd5;

    always @(*) begin
        case (alu_ctrl)
            ALU_ADD: result = a + b;
            ALU_SUB: result = a - b;
            ALU_AND: result = a & b;
            ALU_OR:  result = a | b;
            ALU_XOR: result = a ^ b;
            // $signed makes the comparison signed: -1 < 1 is true.
            ALU_SLT: result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            default: result = 32'd0;
        endcase
    end

    assign zero = (result == 32'd0);

endmodule
// imm_gen.v - immediate generator for the RV32I subset
// Builds the 32-bit sign-extended immediate for I, S, B, U and J formats.
// Purely combinational. The default branch returns 0 so no latch is inferred.
module imm_gen (
    input  wire [31:0] instr,
    output reg  [31:0] imm
);

    localparam [6:0] OP_IMM    = 7'b0010011;  // ADDI, ANDI, ORI   (I-type)
    localparam [6:0] OP_LOAD   = 7'b0000011;  // LW                (I-type)
    localparam [6:0] OP_STORE  = 7'b0100011;  // SW                (S-type)
    localparam [6:0] OP_BRANCH = 7'b1100011;  // BEQ, BNE          (B-type)
    localparam [6:0] OP_LUI    = 7'b0110111;  // LUI               (U-type)
    localparam [6:0] OP_JAL    = 7'b1101111;  // JAL               (J-type)

    always @(*) begin
        case (instr[6:0])
            OP_IMM, OP_LOAD:
                imm = {{20{instr[31]}}, instr[31:20]};
            OP_STORE:
                imm = {{20{instr[31]}}, instr[31:25], instr[11:7]};
            OP_BRANCH:
                imm = {{19{instr[31]}}, instr[31], instr[7], instr[30:25], instr[11:8], 1'b0};
            OP_LUI:
                imm = {instr[31:12], 12'b0};
            OP_JAL:
                imm = {{11{instr[31]}}, instr[31], instr[19:12], instr[20], instr[30:21], 1'b0};
            default:
                imm = 32'd0;
        endcase
    end

endmodule
// regfile.v - 32 x 32-bit register file
//  * two asynchronous (combinational) read ports
//  * one synchronous write port, written on the rising clock edge
//  * x0 always reads as zero and writes to x0 are ignored
//  * reset: synchronous, active-high; clears x1..x31 to zero
//  * reading a register in the same cycle it is written returns the OLD value
//    (the new value appears after the clock edge)
module regfile (
    input  wire        clk,
    input  wire        rst,
    input  wire        we,
    input  wire [4:0]  rs1_addr,
    input  wire [4:0]  rs2_addr,
    input  wire [4:0]  rd_addr,
    input  wire [31:0] rd_data,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data
);

    reg [31:0] regs [0:31];   // regs[0] is never written; reads of x0 are masked below
    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 1; i < 32; i = i + 1)
                regs[i] <= 32'd0;
        end else if (we && (rd_addr != 5'd0)) begin
            regs[rd_addr] <= rd_data;
        end
    end

    assign rs1_data = (rs1_addr == 5'd0) ? 32'd0 : regs[rs1_addr];
    assign rs2_data = (rs2_addr == 5'd0) ? 32'd0 : regs[rs2_addr];

endmodule
// control_unit.v - instruction decoder / main control
// Decodes opcode, funct3 and funct7 into datapath control signals.
// Only the 15 required instructions are recognised. Anything else
// (including the all-zero word) produces NOP controls: no register write,
// no memory write, no branch, no jump, and sets `illegal`.
//
//   wb_sel: 00 = ALU result, 01 = data memory read, 10 = PC+4, 11 = immediate (LUI)
module control_unit (
    input  wire [31:0] instr,
    output reg         reg_write,
    output reg         alu_src,     // 0: ALU operand B = rs2, 1: = immediate
    output reg         mem_write,
    output reg         branch_eq,
    output reg         branch_ne,
    output reg         jump,
    output reg  [1:0]  wb_sel,
    output reg  [3:0]  alu_ctrl,
    output reg         illegal
);

    localparam [6:0] OP_R      = 7'b0110011;
    localparam [6:0] OP_IMM    = 7'b0010011;
    localparam [6:0] OP_LOAD   = 7'b0000011;
    localparam [6:0] OP_STORE  = 7'b0100011;
    localparam [6:0] OP_BRANCH = 7'b1100011;
    localparam [6:0] OP_JAL    = 7'b1101111;
    localparam [6:0] OP_LUI    = 7'b0110111;

    localparam [3:0] ALU_ADD = 4'd0;
    localparam [3:0] ALU_SUB = 4'd1;
    localparam [3:0] ALU_AND = 4'd2;
    localparam [3:0] ALU_OR  = 4'd3;
    localparam [3:0] ALU_XOR = 4'd4;
    localparam [3:0] ALU_SLT = 4'd5;

    localparam [1:0] WB_ALU = 2'd0;
    localparam [1:0] WB_MEM = 2'd1;
    localparam [1:0] WB_PC4 = 2'd2;
    localparam [1:0] WB_IMM = 2'd3;

    wire [6:0] opcode = instr[6:0];
    wire [2:0] funct3 = instr[14:12];
    wire [6:0] funct7 = instr[31:25];

    always @(*) begin
        // Defaults = harmless NOP. Every output is assigned here first,
        // so no branch of the case below can leave a latch behind.
        reg_write = 1'b0;
        alu_src   = 1'b0;
        mem_write = 1'b0;
        branch_eq = 1'b0;
        branch_ne = 1'b0;
        jump      = 1'b0;
        wb_sel    = WB_ALU;
        alu_ctrl  = ALU_ADD;
        illegal   = 1'b0;

        case (opcode)
            OP_R: begin
                reg_write = 1'b1;
                case ({funct7, funct3})
                    10'b0000000_000: alu_ctrl = ALU_ADD;
                    10'b0100000_000: alu_ctrl = ALU_SUB;
                    10'b0000000_111: alu_ctrl = ALU_AND;
                    10'b0000000_110: alu_ctrl = ALU_OR;
                    10'b0000000_100: alu_ctrl = ALU_XOR;
                    10'b0000000_010: alu_ctrl = ALU_SLT;
                    default: begin
                        reg_write = 1'b0;
                        illegal   = 1'b1;
                    end
                endcase
            end

            OP_IMM: begin
                reg_write = 1'b1;
                alu_src   = 1'b1;
                case (funct3)
                    3'b000:  alu_ctrl = ALU_ADD;   // ADDI
                    3'b111:  alu_ctrl = ALU_AND;   // ANDI
                    3'b110:  alu_ctrl = ALU_OR;    // ORI
                    default: begin
                        reg_write = 1'b0;
                        alu_src   = 1'b0;
                        illegal   = 1'b1;
                    end
                endcase
            end

            OP_LOAD: begin
                if (funct3 == 3'b010) begin        // LW
                    reg_write = 1'b1;
                    alu_src   = 1'b1;
                    wb_sel    = WB_MEM;
                end else begin
                    illegal = 1'b1;
                end
            end

            OP_STORE: begin
                if (funct3 == 3'b010) begin        // SW
                    mem_write = 1'b1;
                    alu_src   = 1'b1;
                end else begin
                    illegal = 1'b1;
                end
            end

            OP_BRANCH: begin
                alu_ctrl = ALU_SUB;                // zero flag = (rs1 == rs2)
                case (funct3)
                    3'b000:  branch_eq = 1'b1;     // BEQ
                    3'b001:  branch_ne = 1'b1;     // BNE
                    default: begin
                        alu_ctrl = ALU_ADD;
                        illegal  = 1'b1;
                    end
                endcase
            end

            OP_JAL: begin
                reg_write = 1'b1;
                jump      = 1'b1;
                wb_sel    = WB_PC4;
            end

            OP_LUI: begin
                reg_write = 1'b1;
                wb_sel    = WB_IMM;
            end

            default: illegal = 1'b1;
        endcase
    end

endmodule
// pc_unit.v - program counter
//  * reset: synchronous, active-high, PC = 0
//  * `en` is a clock enable: when low the PC holds its value
//  * next PC = branch/jump target when pc_src = 1, otherwise PC + 4
//  * the two low bits of a target are forced to 0 (instructions are word aligned)
module pc_unit (
    input  wire        clk,
    input  wire        rst,
    input  wire        en,
    input  wire        pc_src,
    input  wire [31:0] target,
    output reg  [31:0] pc,
    output wire [31:0] pc_plus4
);

    assign pc_plus4 = pc + 32'd4;

    wire [31:0] next_pc = pc_src ? {target[31:2], 2'b00} : pc_plus4;

    always @(posedge clk) begin
        if (rst)
            pc <= 32'd0;
        else if (en)
            pc <= next_pc;
    end

endmodule
// data_mem.v - data memory: 64 words x 32 bits, built from flip-flops (no SRAM macro)
//
// Address map (byte addresses):
//   0x00000000 - 0x000000FC : 64 words, word index = addr[7:2]
//   anything else           : invalid
// A valid access must be word aligned (addr[1:0] == 0) and inside the range.
// Invalid accesses are safe: reads return 0 and writes are ignored.
// The LED register (0x00000100) is NOT part of this memory (see riscv_top.v).
//
// Asynchronous read, synchronous write. No reset: the contents are undefined
// after power-up in silicon; in simulation they start at 0.
module data_mem (
    input  wire        clk,
    input  wire        we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata,
    output wire        addr_valid
);

    reg [31:0] mem [0:63];

    assign addr_valid = (addr[31:8] == 24'd0) && (addr[1:0] == 2'b00);
    assign rdata      = addr_valid ? mem[addr[7:2]] : 32'd0;

    always @(posedge clk) begin
        if (we && addr_valid)
            mem[addr[7:2]] <= wdata;
    end

`ifndef SYNTHESIS
    // Simulation only: start from a known state (synthesis tools skip this).
    integer k;
    initial begin
        for (k = 0; k < 64; k = k + 1)
            mem[k] = 32'd0;
    end
`endif

endmodule
// riscv_core.v - single-cycle RV32I-subset datapath
// Connects control_unit, imm_gen, regfile, alu and pc_unit.
// The instruction and data memories are outside the core (see riscv_top.v).
//
//   en : clock enable. When 0 nothing changes (PC, registers and memory
//        writes are all held), so a slow "tick" can single-step the core.
module riscv_core (
    input  wire        clk,
    input  wire        rst,
    input  wire        en,
    // instruction memory interface
    output wire [31:0] imem_addr,
    input  wire [31:0] imem_data,
    // data memory / peripheral interface
    output wire [31:0] dmem_addr,
    output wire [31:0] dmem_wdata,
    output wire        dmem_we,
    input  wire [31:0] dmem_rdata,
    // set when the current instruction is not one of the 15 supported ones
    output wire        illegal_instr
);

    wire [31:0] instr = imem_data;

    wire [4:0] rs1_addr = instr[19:15];
    wire [4:0] rs2_addr = instr[24:20];
    wire [4:0] rd_addr  = instr[11:7];

    // control signals
    wire       reg_write, alu_src, mem_write, branch_eq, branch_ne, jump;
    wire [1:0] wb_sel;
    wire [3:0] alu_ctrl;

    // datapath wires
    wire [31:0] imm;
    wire [31:0] rs1_data, rs2_data;
    wire [31:0] alu_b, alu_result;
    wire        alu_zero;
    wire [31:0] pc, pc_plus4;
    reg  [31:0] wb_data;

    control_unit u_ctrl (
        .instr     (instr),
        .reg_write (reg_write),
        .alu_src   (alu_src),
        .mem_write (mem_write),
        .branch_eq (branch_eq),
        .branch_ne (branch_ne),
        .jump      (jump),
        .wb_sel    (wb_sel),
        .alu_ctrl  (alu_ctrl),
        .illegal   (illegal_instr)
    );

    imm_gen u_imm (
        .instr (instr),
        .imm   (imm)
    );

    regfile u_rf (
        .clk      (clk),
        .rst      (rst),
        .we       (reg_write & en),
        .rs1_addr (rs1_addr),
        .rs2_addr (rs2_addr),
        .rd_addr  (rd_addr),
        .rd_data  (wb_data),
        .rs1_data (rs1_data),
        .rs2_data (rs2_data)
    );

    assign alu_b = alu_src ? imm : rs2_data;

    alu u_alu (
        .a        (rs1_data),
        .b        (alu_b),
        .alu_ctrl (alu_ctrl),
        .result   (alu_result),
        .zero     (alu_zero)
    );

    // branch / jump decision. BEQ/BNE use the ALU subtract result: zero <=> rs1 == rs2
    wire branch_taken = (branch_eq & alu_zero) | (branch_ne & ~alu_zero);
    wire pc_src       = jump | branch_taken;

    pc_unit u_pc (
        .clk      (clk),
        .rst      (rst),
        .en       (en),
        .pc_src   (pc_src),
        .target   (pc + imm),
        .pc       (pc),
        .pc_plus4 (pc_plus4)
    );

    // write-back multiplexer
    always @(*) begin
        case (wb_sel)
            2'd0:    wb_data = alu_result;
            2'd1:    wb_data = dmem_rdata;
            2'd2:    wb_data = pc_plus4;
            default: wb_data = imm;          // LUI
        endcase
    end

    assign imem_addr  = pc;
    assign dmem_addr  = alu_result;
    assign dmem_wdata = rs2_data;
    assign dmem_we    = mem_write & en;

endmodule
// GENERATED by scripts/make_viz_rom.py - schematic viewing only
module viz_rom #(
    parameter INIT_FILE = "unused"
) (
    input  wire [31:0] addr,
    output reg  [31:0] instr
);
    always @(*) begin
        if (addr[31:8] != 24'd0)
            instr = 32'h00000013;
        else
            case (addr[7:2])
            6'd0: instr = 32'h00000093;
            6'd1: instr = 32'h10000113;
            6'd2: instr = 32'h00a00193;
            6'd3: instr = 32'h00108093;
            6'd4: instr = 32'h00112023;
            6'd5: instr = 32'h00102023;
            6'd6: instr = 32'hfe309ae3;
            6'd7: instr = 32'h00002283;
            6'd8: instr = 32'h00512023;
            6'd9: instr = 32'h0000006f;
            6'd10: instr = 32'h00000013;
            6'd11: instr = 32'h00000013;
            6'd12: instr = 32'h00000013;
            6'd13: instr = 32'h00000013;
            6'd14: instr = 32'h00000013;
            6'd15: instr = 32'h00000013;
            6'd16: instr = 32'h00000013;
            6'd17: instr = 32'h00000013;
            6'd18: instr = 32'h00000013;
            6'd19: instr = 32'h00000013;
            6'd20: instr = 32'h00000013;
            6'd21: instr = 32'h00000013;
            6'd22: instr = 32'h00000013;
            6'd23: instr = 32'h00000013;
            6'd24: instr = 32'h00000013;
            6'd25: instr = 32'h00000013;
            6'd26: instr = 32'h00000013;
            6'd27: instr = 32'h00000013;
            6'd28: instr = 32'h00000013;
            6'd29: instr = 32'h00000013;
            6'd30: instr = 32'h00000013;
            6'd31: instr = 32'h00000013;
            6'd32: instr = 32'h00000013;
            6'd33: instr = 32'h00000013;
            6'd34: instr = 32'h00000013;
            6'd35: instr = 32'h00000013;
            6'd36: instr = 32'h00000013;
            6'd37: instr = 32'h00000013;
            6'd38: instr = 32'h00000013;
            6'd39: instr = 32'h00000013;
            6'd40: instr = 32'h00000013;
            6'd41: instr = 32'h00000013;
            6'd42: instr = 32'h00000013;
            6'd43: instr = 32'h00000013;
            6'd44: instr = 32'h00000013;
            6'd45: instr = 32'h00000013;
            6'd46: instr = 32'h00000013;
            6'd47: instr = 32'h00000013;
            6'd48: instr = 32'h00000013;
            6'd49: instr = 32'h00000013;
            6'd50: instr = 32'h00000013;
            6'd51: instr = 32'h00000013;
            6'd52: instr = 32'h00000013;
            6'd53: instr = 32'h00000013;
            6'd54: instr = 32'h00000013;
            6'd55: instr = 32'h00000013;
            6'd56: instr = 32'h00000013;
            6'd57: instr = 32'h00000013;
            6'd58: instr = 32'h00000013;
            6'd59: instr = 32'h00000013;
            6'd60: instr = 32'h00000013;
            6'd61: instr = 32'h00000013;
            6'd62: instr = 32'h00000013;
            6'd63: instr = 32'h00000013;
            default: instr = 32'h00000013;
            endcase
    end
endmodule
// riscv_top.v - processor top level: core + instruction memory + data memory + LED register
//
// Memory-mapped LED output:
//   a SW to byte address 0x00000100 stores the lower 8 bits of the word in
//   `led_reg`, which drives led_out[7:0]. The register is separate from the
//   data memory, is cleared by reset, and is write-only (a LW from 0x100
//   returns 0, like any other address outside the data memory).
//
// en = clock enable (tie to 1 for full speed; fpga_top pulses it slowly).
module riscv_top #(
    parameter IMEM_FILE = "firmware/program.hex"
) (
    input  wire       clk,
    input  wire       rst,       // active high, synchronous
    input  wire       en,
    output wire [7:0] led_out
);

    localparam [31:0] LED_ADDR = 32'h00000100;

    wire [31:0] imem_addr, imem_data;
    wire [31:0] dmem_addr, dmem_wdata, dmem_rdata;
    wire        dmem_we;
    wire        illegal_instr;
    wire        dmem_addr_valid;

    riscv_core u_core (
        .clk           (clk),
        .rst           (rst),
        .en            (en),
        .imem_addr     (imem_addr),
        .imem_data     (imem_data),
        .dmem_addr     (dmem_addr),
        .dmem_wdata    (dmem_wdata),
        .dmem_we       (dmem_we),
        .dmem_rdata    (dmem_rdata),
        .illegal_instr (illegal_instr)
    );

    viz_rom #(.INIT_FILE(IMEM_FILE)) u_imem (
        .addr  (imem_addr),
        .instr (imem_data)
    );

    data_mem u_dmem (
        .clk        (clk),
        .we         (dmem_we),
        .addr       (dmem_addr),
        .wdata      (dmem_wdata),
        .rdata      (dmem_rdata),
        .addr_valid (dmem_addr_valid)
    );

    // LED register: exact address match on 0x00000100 (data_mem ignores that address)
    reg [7:0] led_reg;
    wire      led_we = dmem_we & (dmem_addr == LED_ADDR);

    always @(posedge clk) begin
        if (rst)
            led_reg <= 8'd0;
        else if (led_we)
            led_reg <= dmem_wdata[7:0];
    end

    assign led_out = led_reg;

endmodule
