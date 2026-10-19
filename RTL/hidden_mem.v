
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:34:16
// Design Name: 
// Module Name: hidden_mem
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

module hidden_mem (
    input  wire clk,
    input  wire we,                   // Write Enable
    input  wire [4:0] addr_w,         // Write address (5 bits for 32 entries)
    input  wire [4:0] addr_r,         // Read address (5 bits for 32 entries)
    input  wire signed [7:0] data_in,
    output reg  signed [7:0] data_out
);

    // 32 entries of 8-bit signed data
    reg signed [7:0] mem [0:31];

    // Simple Dual-Port BRAM
    always @(posedge clk) begin
        if (we) begin
            mem[addr_w] <= data_in;
        end
        data_out <= mem[addr_r];
    end

endmodule