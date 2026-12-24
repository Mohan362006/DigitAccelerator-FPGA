
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:53:23
// Design Name: 
// Module Name: seven_seg_driver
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


module seven_seg_driver #(
    parameter CLK_FREQ = 100_000_000,
    parameter REFRESH_RATE = 1000
)(
    input wire clk,
    input wire rst,
    input wire [3:0] digit_in,

    output reg [6:0] seg,
    output reg [3:0] an
);

    // Clock divider for approximately 1 kHz refresh.
    localparam integer DIVISOR = CLK_FREQ / REFRESH_RATE;

    reg [31:0] refresh_counter;

    always @(posedge clk) begin
        if (rst)
            refresh_counter <= 32'd0;
        else if (refresh_counter >= DIVISOR - 1)
            refresh_counter <= 32'd0;
        else
            refresh_counter <= refresh_counter + 1'b1;
    end

    // Enable only the rightmost digit.
    always @(*) begin
        an = 4'b1110;

        case (digit_in)
            4'd0:    seg = 7'b1000000;
            4'd1:    seg = 7'b1111001;
            4'd2:    seg = 7'b0100100;
            4'd3:    seg = 7'b0110000;
            4'd4:    seg = 7'b0011001;
            4'd5:    seg = 7'b0010010;
            4'd6:    seg = 7'b0000010;
            4'd7:    seg = 7'b1111000;
            4'd8:    seg = 7'b0000000;
            4'd9:    seg = 7'b0010000;
            default: seg = 7'b1111111;
        endcase
    end

endmodule