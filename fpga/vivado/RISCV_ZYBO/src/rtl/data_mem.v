// data_mem.v - data memory: 64 words x 32 bits, built from flip-flops (no SRAM macro)
//
// Address map (byte addresses):
//   0x00000000 - 0x000000FC : 64 words, word index = addr[7:2]
//   anything else           : invalid
// A valid access must be word aligned (addr[1:0] == 0) and inside the range.
// Invalid accesses are safe: reads return 0 and writes are ignored.
// The LED register (0x00000100) is NOT part of this memory (see riscv_top.v).
//
// Asynchronous read, synchronous write. No reset: the contents are undefined
// after power-up in silicon; in simulation they start at 0.
module data_mem (
    input  wire        clk,
    input  wire        we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata,
    output wire        addr_valid
);

    reg [31:0] mem [0:63];

    assign addr_valid = (addr[31:8] == 24'd0) && (addr[1:0] == 2'b00);
    assign rdata      = addr_valid ? mem[addr[7:2]] : 32'd0;

    always @(posedge clk) begin
        if (we && addr_valid)
            mem[addr[7:2]] <= wdata;
    end

`ifndef SYNTHESIS
    // Simulation only: start from a known state (synthesis tools skip this).
    integer k;
    initial begin
        for (k = 0; k < 64; k = k + 1)
            mem[k] = 32'd0;
    end
`endif

endmodule
