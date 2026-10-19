
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:33:30
// Design Name: 
// Module Name: image_mem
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

module image_mem (
    input  wire clk,
    input  wire we,
    input  wire [9:0] addr_w,
    input  wire [9:0] addr_r,
    input  wire signed [7:0] data_in,
    output reg  signed [7:0] data_out
);

    reg signed [7:0] mem [0:783];

    initial begin
        $readmemh("image_0.mem", mem); // Default for simulation
    end

    always @(posedge clk) begin
        if (we) begin
            mem[addr_w] <= data_in;
        end
        data_out <= mem[addr_r];
    end

endmodule