
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:25:45
// Design Name: 
// Module Name: cycle_counter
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

module cycle_counter (
    input  wire clk,
    input  wire rst,
    input  wire start_count,
    input  wire stop_count,
    output reg  [31:0] cycle_count
);

    reg counting;

    always @(posedge clk) begin
        if (rst) begin
            cycle_count <= 32'd0;
            counting <= 1'b0;
        end else begin
            if (start_count) begin
                cycle_count <= 32'd0; // Reset counter on start
                counting <= 1'b1;
            end else if (stop_count) begin
                counting <= 1'b0;
            end else if (counting) begin
                cycle_count <= cycle_count + 1'b1;
            end
        end
    end

endmodule