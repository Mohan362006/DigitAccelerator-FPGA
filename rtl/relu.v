//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:22:50
// Design Name: 
// Module Name: relu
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

module relu #(
    parameter DATA_WIDTH = 8
)(
    input  wire signed [DATA_WIDTH-1:0] data_in,
    output wire signed [DATA_WIDTH-1:0] data_out
);

    // If the value is negative, output 0. Otherwise, pass it through.
    assign data_out = (data_in < 0) ? {DATA_WIDTH{1'b0}} : data_in;

endmodule
