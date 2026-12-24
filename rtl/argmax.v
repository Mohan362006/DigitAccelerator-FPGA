
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:24:43
// Design Name: 
// Module Name: argmax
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

module argmax #(
    parameter NUM_INPUTS = 10,
    parameter DATA_WIDTH = 20
)(
    input  wire signed [NUM_INPUTS*DATA_WIDTH-1:0] data_in,
    output reg  [3:0] index_out
);

    integer i;
    reg signed [DATA_WIDTH-1:0] max_val;
    reg signed [DATA_WIDTH-1:0] current_val;

    always @(*) begin
        // Initialize with the first element
        max_val = data_in[DATA_WIDTH-1:0];
        index_out = 4'd0;
        
        // Loop through the rest of the inputs to find the maximum
        for (i = 1; i < NUM_INPUTS; i = i + 1) begin
            current_val = data_in[i*DATA_WIDTH +: DATA_WIDTH];
            if (current_val > max_val) begin
                max_val = current_val;
                index_out = i[3:0];
            end
        end
    end

endmodule
