// regfile.v - 32 x 32-bit register file
//  * two asynchronous (combinational) read ports
//  * one synchronous write port, written on the rising clock edge
//  * x0 always reads as zero and writes to x0 are ignored
//  * reset: synchronous, active-high; clears x1..x31 to zero
//  * reading a register in the same cycle it is written returns the OLD value
//    (the new value appears after the clock edge)
module regfile (
    input  wire        clk,
    input  wire        rst,
    input  wire        we,
    input  wire [4:0]  rs1_addr,
    input  wire [4:0]  rs2_addr,
    input  wire [4:0]  rd_addr,
    input  wire [31:0] rd_data,
    output wire [31:0] rs1_data,
    output wire [31:0] rs2_data
);

    reg [31:0] regs [0:31];   // regs[0] is never written; reads of x0 are masked below
    integer i;

    always @(posedge clk) begin
        if (rst) begin
            for (i = 1; i < 32; i = i + 1)
                regs[i] <= 32'd0;
        end else if (we && (rd_addr != 5'd0)) begin
            regs[rd_addr] <= rd_data;
        end
    end

    assign rs1_data = (rs1_addr == 5'd0) ? 32'd0 : regs[rs1_addr];
    assign rs2_data = (rs2_addr == 5'd0) ? 32'd0 : regs[rs2_addr];

endmodule
