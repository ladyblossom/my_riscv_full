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
