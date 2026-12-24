 `timescale 1ns / 1ps

// UART 8N1 receiver. Data is sampled LSB first.
// CLK_PER_BIT is the number of clk cycles per UART bit.
module uart_rx #(
    parameter integer CLK_PER_BIT = 868
)(
    input  wire       clk,
    input  wire       rst,
    input  wire       rx_line,
    output reg  [7:0] rx_data,
    output reg        rx_valid
);

    localparam [1:0] IDLE  = 2'd0,
                     START = 2'd1,
                     DATA  = 2'd2,
                     STOP  = 2'd3;

    localparam integer HALF_BIT = CLK_PER_BIT / 2;
    localparam integer COUNT_WIDTH = (CLK_PER_BIT <= 2) ? 1 : $clog2(CLK_PER_BIT);

    reg rx_meta, rx_sync;
    reg [1:0] state;
    reg [COUNT_WIDTH-1:0] count;
    reg [2:0] bit_index;
    reg [7:0] shift_data;

    // Synchronize asynchronous serial input. Idle line is high.
    always @(posedge clk) begin
        if (rst) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx_line;
            rx_sync <= rx_meta;
        end
    end

    always @(posedge clk) begin
        if (rst) begin
            state     <= IDLE;
            count     <= {COUNT_WIDTH{1'b0}};
            bit_index <= 3'd0;
            shift_data<= 8'd0;
            rx_data   <= 8'd0;
            rx_valid  <= 1'b0;
        end else begin
            // Default low: rx_valid is exactly one clock wide.
            rx_valid <= 1'b0;

            case (state)
                IDLE: begin
                    count <= {COUNT_WIDTH{1'b0}};
                    bit_index <= 3'd0;
                    // Start only on a synchronized high-to-low transition.
                    if (!rx_sync) begin
                        state <= START;
                        // Verify the start bit near its centre.
                        count <= HALF_BIT - 1;
                    end
                end

                START: begin
                    if (count == 0) begin
                        if (!rx_sync) begin
                            state <= DATA;
                            count <= CLK_PER_BIT - 1;
                            bit_index <= 3'd0;
                        end else begin
                            // False start: line returned high.
                            state <= IDLE;
                            count <= 0;
                        end
                    end else begin
                        count <= count - 1'b1;
                    end
                end

                DATA: begin
                    if (count == 0) begin
                        // Sample the centre of each data bit, LSB first.
                        shift_data[bit_index] <= rx_sync;
                        count <= CLK_PER_BIT - 1;
                        if (bit_index == 3'd7) begin
                            state <= STOP;
                        end else begin
                            bit_index <= bit_index + 1'b1;
                        end
                    end else begin
                        count <= count - 1'b1;
                    end
                end

                STOP: begin
                    if (count == 0) begin
                        state <= IDLE;
                        count <= 0;
                        // Publish data only if the stop bit is high.
                        if (rx_sync) begin
                            rx_data  <= shift_data;
                            rx_valid <= 1'b1;
                        end
                    end else begin
                        count <= count - 1'b1;
                    end
                end

                default: begin
                    state <= IDLE;
                    count <= 0;
                    bit_index <= 0;
                end
            endcase
        end
    end

endmodule
