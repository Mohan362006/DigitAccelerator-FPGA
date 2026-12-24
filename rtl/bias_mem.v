
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:32:31
// Design Name: 
// Module Name: bias_mem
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

module bias_mem (
    input  wire clk,
    input  wire [5:0] addr,           // 6 bits for 42 entries
    output reg  signed [7:0] data_out
);

    // 42 entries of 8-bit signed data
    reg signed [7:0] mem [0:41];

    initial begin
        $readmemh("data/weights/biases.mem", mem);
    end

    always @(posedge clk) begin
        data_out <= mem[addr];
    end

endmodule
