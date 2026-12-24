`timescale 1ns / 1ps

module image_mem (
    input  wire clk,
    input  wire we,
    input  wire [9:0] addr_w,
    input  wire [9:0] addr_r,
    input  wire signed [7:0] data_in,
    output reg  signed [7:0] data_out
);

    // FORCE VIVADO TO USE BLOCK RAM
    (* ram_style = "block" *) reg signed [7:0] mem [0:783];

    initial begin
        $readmemh("data/input-vectors/image_0.mem", mem);
    end

    always @(posedge clk) begin
        if (we) begin
            mem[addr_w] <= data_in;
        end
        data_out <= mem[addr_r];
    end

endmodule