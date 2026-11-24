// fpga_top.v - FPGA wrapper: board clock + reset button + 8 LEDs
//  * btn_rst (active high) is passed through a 2-flop synchronizer
//  * clk_divider makes a slow enable pulse; the processor runs on clk with en = tick
//  * CLK_HZ must match the board oscillator; TICK_HZ = instructions per second
// Pin assignments are NOT in this file: they come from constraints/top.xdc.
module fpga_top #(
    parameter CLK_HZ  = 100_000_000,
    parameter TICK_HZ = 8
) (
    input  wire       clk,
    input  wire       btn_rst,
    output wire [7:0] led
);

    reg rst_meta, rst_sync;
    always @(posedge clk) begin
        rst_meta <= btn_rst;
        rst_sync <= rst_meta;
    end

    wire tick;

    clk_divider #(.DIVISOR(CLK_HZ / TICK_HZ)) u_div (
        .clk  (clk),
        .rst  (rst_sync),
        .tick (tick)
    );

    riscv_top #(.IMEM_FILE("firmware/program.hex")) u_cpu (
        .clk     (clk),
        .rst     (rst_sync),
        .en      (tick),
        .led_out (led)
    );

endmodule
