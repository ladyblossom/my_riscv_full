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
