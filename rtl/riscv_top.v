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

    instr_mem #(.INIT_FILE(IMEM_FILE)) u_imem (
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
