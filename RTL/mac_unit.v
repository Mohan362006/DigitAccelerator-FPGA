
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:40:39
// Design Name: 
// Module Name: mac_unit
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


module mac_unit #(
    parameter DATA_WIDTH = 8,
    parameter ACC_WIDTH  = 20
)(
    input wire clk,
    input wire rst,
    input wire clear,
    input wire enable,

    input wire signed [DATA_WIDTH-1:0] pixel_val,
    input wire signed [DATA_WIDTH-1:0] weight_val,

    output reg signed [ACC_WIDTH-1:0] result
);

    always @(posedge clk) begin
        if (rst || clear)
            result <= {ACC_WIDTH{1'b0}};
        else if (enable)
            result <= result + (pixel_val * weight_val);
    end

endmodule
