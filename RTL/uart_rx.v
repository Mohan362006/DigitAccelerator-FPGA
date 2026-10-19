
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 19:50:07
// Design Name: 
// Module Name: uart_rx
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

module uart_rx #(
    parameter CLK_PER_BIT = 868
)(
    input  wire clk,
    input  wire rst,
    input  wire rx_line,
    output reg  [7:0] rx_data,
    output reg  rx_valid
);

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    localparam HALF_BIT_DELAY = CLK_PER_BIT + (CLK_PER_BIT / 2); // 1302

    // Synchronizer registers
    reg rx_sync1;
    reg rx_sync2;
    reg rx_sync2_prev;

    reg [1:0] state;
    reg [15:0] clk_count;
    reg [2:0] bit_index;
    reg [7:0] data_reg;

    // Two-flip-flop synchronizer + edge detector
    always @(posedge clk) begin
        if (rst) begin
            rx_sync1      <= 1'b1;
            rx_sync2      <= 1'b1;
            rx_sync2_prev <= 1'b1;
        end else begin
            rx_sync1      <= rx_line;
            rx_sync2      <= rx_sync1;
            rx_sync2_prev <= rx_sync2;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            state     <= IDLE;
            clk_count <= 16'd0;
            bit_index <= 3'd0;
            data_reg  <= 8'd0;
            rx_data   <= 8'd0;
            rx_valid  <= 1'b0;
        end else begin
            rx_valid <= 1'b0; // One-cycle pulse

            case (state)
                IDLE: begin
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;
                    // Detect falling edge
                    if (rx_sync2_prev && !rx_sync2) begin
                        state <= START;
                    end
                end

                START: begin
                    // Verify the start bit at the middle (1.5 bit periods)
                    if (clk_count == HALF_BIT_DELAY - 1) begin
                        clk_count <= 16'd0;
                        if (rx_sync2 == 1'b0) begin
                            state <= DATA; // Valid start bit
                        end else begin
                            state <= IDLE; // False start (glitch)
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                DATA: begin
                    // Sample data bits every 1.0 bit period (868 cycles)
                    if (clk_count == CLK_PER_BIT - 1) begin
                        clk_count <= 16'd0;
                        data_reg[bit_index] <= rx_sync2;
                        
                        if (bit_index == 3'd7) begin
                            state <= STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                STOP: begin
                    // Wait 1 bit period for the stop bit
                    if (clk_count == CLK_PER_BIT - 1) begin
                        clk_count <= 16'd0;
                        state <= IDLE;
                        
                        // Only accept the frame if the stop bit is high
                        if (rx_sync2 == 1'b1) begin
                            rx_data  <= data_reg;
                            rx_valid <= 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
