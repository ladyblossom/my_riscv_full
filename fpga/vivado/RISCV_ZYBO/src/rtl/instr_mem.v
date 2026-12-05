// instr_mem.v - instruction memory: 64 words x 32 bits, read-only, asynchronous read
//  * loaded with $readmemh from INIT_FILE (default "firmware/program.hex")
//  * the path is relative to the directory where the simulator or synthesis
//    tool is started - run everything from the project root (~/my_riscv)
//  * the hex file must contain 64 lines (scripts/assemble.py pads with NOPs)
//  * word index = addr[7:2]; any address >= 0x100 returns a NOP (0x00000013)
//  * implemented as an array of constants: no SRAM macro
module instr_mem #(
    parameter INIT_FILE = "firmware/program.hex"
) (
    input  wire [31:0] addr,  
    output wire [31:0] instr
);

    reg [31:0] mem [0:63];

    initial begin
        $readmemh(INIT_FILE, mem);
    end

    wire in_range = (addr[31:8] == 24'd0);

    assign instr = in_range ? mem[addr[7:2]] : 32'h00000013;

endmodule
