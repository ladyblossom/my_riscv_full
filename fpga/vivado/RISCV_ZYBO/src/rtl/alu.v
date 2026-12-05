// alu.v - 32-bit ALU for the single-cycle RV32I subset
// Operations: ADD, SUB, AND, OR, XOR, SLT (signed)
// Purely combinational. Every path assigns all regs, so no latch is inferred.
module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [3:0]  alu_ctrl, // ALU control code
    output reg  [31:0] result,
    output wire        zero,
    output wire        carry,
    output wire        overflow, 
    output wire        parity // if result has even parity, 0 if odd
);
  // ALU control codes like giving a name and the code to each operation, so we can use them in the testbench and control unit.
    localparam [3:0] ALU_ADD = 4'd0;
    localparam [3:0] ALU_SUB = 4'd1;
    localparam [3:0] ALU_AND = 4'd2;
    localparam [3:0] ALU_OR  = 4'd3;
    localparam [3:0] ALU_XOR = 4'd4;
    localparam [3:0] ALU_SLT = 4'd5;

    // 33-bit internal register to capture the carry/borrow out of bit 31
    reg [32:0] temp; // it does hold the result of the operation with an extra bit for carry/borrow

    always @(*) begin
        temp = 33'd0; // Default assignment prevents latches in non-arithmetic ops
        case (alu_ctrl)
            ALU_ADD: begin
                temp   = {1'b0, a} + {1'b0, b}; // 33-bit addition to capture carry-out
                result = temp[31:0];
            end
            ALU_SUB: begin
                temp   = {1'b0, a} - {1'b0, b}; // 33-bit subtraction to capture borrow-out
                result = temp[31:0];
            end
            ALU_AND: result = a & b;
            ALU_OR:  result = a | b;
            ALU_XOR: result = a ^ b;
            // $signed makes the comparison signed: -1 < 1 is true.
            ALU_SLT: result = ($signed(a) < $signed(b)) ? 32'd1 : 32'd0; //if a is less than b, result is 1, else 0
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


/* ============================================================================
 * GENERAL OVERVIEW & DESIGN NOTES (Quick Reminder)
 * ============================================================================
 * What this module does:
 *   Acts as the arithmetic and logic brain for a 32-bit RISC-V (RV32I) CPU.
 *   It takes two 32-bit numbers ('a' and 'b'), performs the operation selected
 *   by 'alu_ctrl', outputs the 32-bit 'result', and updates 4 status flags.
 *
 * Supported Operations (alu_ctrl):
 *   0: ADD (a + b)           3: OR  (a | b)
 *   1: SUB (a - b)           4: XOR (a ^ b)
 *   2: AND (a & b)           5: SLT (1 if a < b signed, else 0)
 *
 * Key Implementation Tricks to Remember:
 *   - No Clock / Purely Combinational: Outputs change immediately when inputs
 *     change. Default values at the top of 'always @(*)' prevent accidental
 *     memory latches.
 *   - 33-Bit Math ('temp'): We pad 'a' and 'b' to 33 bits during ADD/SUB so
 *     the 33rd bit (temp[32]) naturally catches any unsigned carry-out or borrow.
 *   - Status Flags:
 *       * zero:     1 if result == 0 (used by CPU for branch decisions like BEQ).
 *       * carry:    1 if unsigned ADD overflowed or unsigned SUB borrowed.
 *       * overflow: 1 if signed math broke the sign bit (e.g., pos + pos = neg).
 *       * parity:   1 if 'result' has an even number of 1-bits (XNOR reduction ~^).
 * ============================================================================ */