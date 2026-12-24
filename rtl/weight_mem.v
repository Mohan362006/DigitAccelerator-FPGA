`timescale 1ns / 1ps

module weight_mem (
    input  wire clk,
    input  wire [14:0] addr,
    output reg  signed [7:0] data_out
);

    // FORCE VIVADO TO USE BLOCK RAM
    (* ram_style = "block" *) reg signed [7:0] mem [0:25407];

    initial begin
        $readmemh("data/weights/weights.mem", mem);
    end

    always @(posedge clk) begin
        data_out <= mem[addr];
    end

endmodule