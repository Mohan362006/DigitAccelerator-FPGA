
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:31:25
// Design Name: 
// Module Name: weight_mem
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

`timescale 1ns / 1ps

module weight_mem (
    input  wire clk,
    input  wire [14:0] addr,          // 15 bits for 25,408 entries
    output reg  signed [7:0] data_out
);

    // 25,408 entries of 8-bit signed data
    reg signed [7:0] mem [0:25407];

    initial begin
        $readmemh("weights.mem", mem);
    end

    // Synchronous read (required for BRAM inference)
    always @(posedge clk) begin
        data_out <= mem[addr];
    end

endmodule