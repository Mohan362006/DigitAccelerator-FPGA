//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 19.10.2026 20:04:41
// Design Name: 
// Module Name: control_fsm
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


`timescale 1ns/1ps

module control_fsm (
    input  wire        clk,
    input  wire        rst,
    input  wire        start,
    output reg         mac_enable,
    output reg         mac_clear,
    output reg         hidden_we,
    output reg         l2_store,      
    output reg         done,
    output reg         layer_sel,     // Crucial for top-level mux
    output reg  [9:0]  pixel_addr,
    output reg  [14:0] weight_addr,
    output reg  [5:0]  neuron_idx,
    output reg  [4:0]  hidden_addr_w,
    output reg  [4:0]  hidden_addr_r
);

    localparam [2:0] IDLE       = 3'd0;
    localparam [2:0] L1_COMPUTE = 3'd1;
    localparam [2:0] L1_STORE   = 3'd2;
    localparam [2:0] L2_COMPUTE = 3'd3;
    localparam [2:0] L2_STORE   = 3'd4;
    localparam [2:0] FINISH     = 3'd5;

    reg [2:0] state;
    reg       compute_wait;

    always @(posedge clk) begin
        if (rst) begin
            state         <= IDLE;
            compute_wait  <= 1'b0;
            pixel_addr    <= 10'd0;
            neuron_idx    <= 6'd0;
            hidden_addr_r <= 5'd0;
            layer_sel     <= 1'b0;
        end else begin
            case (state)
                IDLE: begin
                    compute_wait <= 1'b0;
                    layer_sel    <= 1'b0;
                    if (start) begin
                        state         <= L1_COMPUTE;
                        pixel_addr    <= 10'd0;
                        neuron_idx    <= 6'd0;
                        hidden_addr_r <= 5'd0;
                    end
                end

                L1_COMPUTE: begin
                    if (pixel_addr == 10'd783) begin
                        if (compute_wait) begin
                            state        <= L1_STORE;
                            compute_wait <= 1'b0;
                        end else begin
                            compute_wait <= 1'b1;
                        end
                    end else begin
                        pixel_addr <= pixel_addr + 10'd1;
                    end
                end

                L1_STORE: begin
                    pixel_addr <= 10'd0;
                    if (neuron_idx < 6'd31) begin
                        neuron_idx <= neuron_idx + 6'd1;
                        state      <= L1_COMPUTE;
                    end else begin
                        neuron_idx    <= 6'd0;
                        hidden_addr_r <= 5'd0;
                        layer_sel     <= 1'b1; // Switch to Layer 2
                        state         <= L2_COMPUTE;
                    end
                end

                L2_COMPUTE: begin
                    if (hidden_addr_r == 5'd31) begin
                        if (compute_wait) begin
                            state        <= L2_STORE;
                            compute_wait <= 1'b0;
                        end else begin
                            compute_wait <= 1'b1;
                        end
                    end else begin
                        hidden_addr_r <= hidden_addr_r + 5'd1;
                    end
                end

                L2_STORE: begin
                    hidden_addr_r <= 5'd0;
                    if (neuron_idx < 6'd9) begin
                        neuron_idx <= neuron_idx + 6'd1;
                        state      <= L2_COMPUTE;
                    end else begin
                        state <= FINISH;
                    end
                end

                    FINISH: begin
                    layer_sel <= 1'b0; 
                    state     <= IDLE;
                end

                
                default: begin
                    layer_sel    <= 1'b0;
                    compute_wait <= 1'b0;
                    state        <= IDLE;
                end

            endcase
                    
        end
    end

    always @* begin
        mac_enable    = 1'b0;
        mac_clear     = 1'b0;
        hidden_we     = 1'b0;
        l2_store      = 1'b0;
        done          = 1'b0;
        hidden_addr_w = neuron_idx[4:0];

        case (state)
            L1_COMPUTE: begin
                // Flawless MAC logic: Turn off for cycle 0, turn on for 1-783, 
                // and keep on for the compute_wait cycle to catch the last byte.
                if (pixel_addr == 10'd0 && !compute_wait) begin
                    mac_enable = 1'b0; 
                end else begin
                    mac_enable = 1'b1;
                end
                weight_addr = (neuron_idx * 15'd784) + pixel_addr;
            end

            L1_STORE: begin
                mac_clear   = 1'b1;
                hidden_we   = 1'b1;
                weight_addr = (neuron_idx * 15'd784) + pixel_addr;
            end

            L2_COMPUTE: begin
                if (hidden_addr_r == 5'd0 && !compute_wait) begin
                    mac_enable = 1'b0;
                end else begin
                    mac_enable = 1'b1;
                end
                weight_addr = 15'd25088 + (neuron_idx * 15'd32) + hidden_addr_r;
            end

            L2_STORE: begin
                mac_clear   = 1'b1;
                l2_store    = 1'b1;
                weight_addr = 15'd25088 + (neuron_idx * 15'd32) + hidden_addr_r;
            end

            default: weight_addr = 15'd0;
        endcase

        if (state == FINISH) done = 1'b1;
    end

endmodule