// fpga_top.v - FPGA wrapper for the original Zybo board

module fpga_top #(
    parameter CLK_HZ  = 125_000_000,
    parameter TICK_HZ = 8
) (
    input  wire       clk,
    input  wire       btn_rst,
    output wire [3:0] led
);

    reg rst_meta, rst_sync;

    always @(posedge clk) begin
        rst_meta <= btn_rst;
        rst_sync <= rst_meta;
    end

    wire tick;
    wire [7:0] led_internal;

    clk_divider #(
        .DIVISOR(CLK_HZ / TICK_HZ)
    ) u_div (
        .clk  (clk),
        .rst  (rst_sync),
        .tick (tick)
    );

    riscv_top #(.IMEM_FILE("program.hex")   // bare name: Vivado finds it among the project sources (see firmware/program.hex)
    ) u_cpu (
        .clk     (clk),
        .rst     (rst_sync),
        .en      (tick),
        .led_out (led_internal)
    );

    assign led = led_internal[3:0];

endmodule