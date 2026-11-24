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
