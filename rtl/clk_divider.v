// clk_divider.v - clock-enable generator (NOT a divided clock)
// Produces a one-clock-cycle-wide `tick` pulse once every DIVISOR cycles of clk.
// The processor keeps running on the single board clock; `tick` is used as its
// enable, so it executes one instruction per tick.
//   tick rate = clk frequency / DIVISOR
module clk_divider #(
    parameter DIVISOR = 25_000_000
) (
    input  wire clk,
    input  wire rst,     // active high, synchronous
    output reg  tick
);

    reg [31:0] count;

    always @(posedge clk) begin
        if (rst) begin
            count <= 32'd0;
            tick  <= 1'b0;
        end else if (count == DIVISOR - 1) begin
            count <= 32'd0;
            tick  <= 1'b1;
        end else begin
            count <= count + 32'd1;
            tick  <= 1'b0;
        end
    end

endmodule
