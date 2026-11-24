// alu.v - 32-bit ALU for the single-cycle RV32I subset
// Operations: ADD, SUB, AND, OR, XOR, SLT (signed)
// Purely combinational. Every path assigns all regs, so no latch is inferred.
module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_ctrl,
    output reg  [31:0] result,
    output wire        zero,
    output wire        carry,
    output wire        overflow,
    output wire        parity
);

    localparam [3:0] ALU_ADD = 4'd0;
    localparam [3:0] ALU_SUB = 4'd1;
    localparam [3:0] ALU_AND = 4'd2;
    localparam [3:0] ALU_OR  = 4'd3;
    localparam [3:0] ALU_XOR = 4'd4;
    localparam [3:0] ALU_SLT = 4'd5;

    // 33-bit internal register to capture the carry/borrow out of bit 31
    reg [32:0] temp;

    always @(*) begin
        temp = 33'd0; // Default assignment prevents latches in non-arithmetic ops
        case (alu_ctrl)
            ALU_ADD: begin
                temp   = {1'b0, a} + {1'b0, b};
                result = temp[31:0];
            end
            ALU_SUB: begin
                temp   = {1'b0, a} - {1'b0, b};
                result = temp[31:0];
            end
            ALU_AND: result = a & b;
            ALU_OR:  result = a | b;
            ALU_XOR: result = a ^ b;
            // $signed makes the comparison signed: -1 < 1 is true.
            ALU_SLT: result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0;
            default: result = 32'd0;
        endcase
    end

    // Zero flag: 1 when result is all zeros
    assign zero = (result == 32'd0);

    // Carry flag: 1 on unsigned carry-out (ADD) or unsigned borrow (SUB)
    assign carry = temp[32];

    // Overflow flag (signed two's complement):
    // - ADD: inputs have the same sign, but result has the opposite sign
    // - SUB: inputs have different signs, and result sign differs from 'a'
    assign overflow = (alu_ctrl == ALU_ADD) ? ((a[31] == b[31]) && (result[31] != a[31])) :
                      (alu_ctrl == ALU_SUB) ? ((a[31] != b[31]) && (result[31] != a[31])) :
                                              1'b0;

    // Parity flag (even parity): 1 when result has an even number of 1s
    assign parity = ~^result;

endmodule