`timescale 1ns / 1ps

// UART receiver for 8N1 frames:
//   1 start bit (low), 8 data bits (LSB first), 1 stop bit (high).
//
// Timing fix compared with the supplied version:
// After START validates the start bit at its midpoint, DATA must wait
// ONE bit period before sampling data bit 0. Waiting 1.5 additional
// bit periods would sample the wrong bit.
//
// CLK_PER_BIT should be >= 2 and <= 65535 with this 16-bit counter.

module uart_rx #(
    parameter CLK_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx_line,
    output reg  [7:0] rx_data,
    output reg        rx_valid
);

    localparam IDLE  = 2'd0;
    localparam START = 2'd1;
    localparam DATA  = 2'd2;
    localparam STOP  = 2'd3;

    // Half a bit period, used to validate the start bit near its centre.
    localparam START_BIT_CHECK = CLK_PER_BIT / 2;

    // Two-flop synchronizer and delayed sample for falling-edge detection.
    reg rx_sync1;
    reg rx_sync2;
    reg rx_sync2_prev;

    reg [1:0]  state;
    reg [15:0] clk_count;
    reg [2:0]  bit_index;
    reg [7:0]  data_reg;

    // Synchronize the asynchronous UART input to clk.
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

    // UART receive state machine.
    always @(posedge clk) begin
        if (rst) begin
            state     <= IDLE;
            clk_count <= 16'd0;
            bit_index <= 3'd0;
            data_reg  <= 8'd0;
            rx_data   <= 8'd0;
            rx_valid  <= 1'b0;
        end else begin
            // Default: rx_valid is a one-clock pulse.
            rx_valid <= 1'b0;

            case (state)
                IDLE: begin
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;

                    // Detect a high-to-low transition on synchronized input.
                    if (rx_sync2_prev && !rx_sync2) begin
                        state <= START;
                    end
                end

                START: begin
                    // Validate the start bit at approximately its midpoint.
                    if (clk_count == START_BIT_CHECK - 1) begin
                        clk_count <= 16'd0;

                        if (rx_sync2 == 1'b0) begin
                            state <= DATA;
                        end else begin
                            // Reject a short low glitch / false start.
                            state <= IDLE;
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                DATA: begin
                    // START has already consumed half a bit period.
                    // Wait one full bit period to sample data bit 0 at
                    // about 1.5 bit periods after the falling start edge.
                    // Then sample every remaining bit one bit period apart.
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
                    // From the centre of data bit 7, wait one bit period
                    // to sample the stop bit near its centre.
                    if (clk_count == CLK_PER_BIT - 1) begin
                        clk_count <= 16'd0;
                        state <= IDLE;

                        // Accept only a valid high stop bit.
                        if (rx_sync2 == 1'b1) begin
                            rx_data  <= data_reg;
                            rx_valid <= 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                default: begin
                    state     <= IDLE;
                    clk_count <= 16'd0;
                    bit_index <= 3'd0;
                end
            endcase
        end
    end

endmodule
