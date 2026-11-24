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
