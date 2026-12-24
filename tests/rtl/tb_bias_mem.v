`timescale 1ns/1ps

module tb_bias_mem;

    localparam NUM_BIASES = 42;
    localparam CLK_PERIOD_NS = 10;

    reg clk;
    reg [5:0] addr;
    wire signed [7:0] data_out;

    reg signed [7:0] expected_mem [0:NUM_BIASES-1];

    integer i;
    integer errors;
    integer checks;

    bias_mem dut (
        .clk(clk),
        .addr(addr),
        .data_out(data_out)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD_NS/2) clk = ~clk;

    // The DUT loads data/weights/biases.mem itself. Load the same exported
    // file as an independent reference for checking each address.
    initial begin
        $readmemh("data/weights/biases.mem", expected_mem);
    end

    task read_and_check;
        input integer target_addr;
        begin
            @(negedge clk);
            addr = target_addr[5:0];

            @(posedge clk);
            #1;
            checks = checks + 1;

            if ((^expected_mem[target_addr]) === 1'bx) begin
                $display("FAIL: Reference bias at address %0d is unknown. Check data/weights/biases.mem.", target_addr);
                errors = errors + 1;
            end else if (data_out !== expected_mem[target_addr]) begin
                $display("FAIL bias_mem address %0d: expected 0x%02h (%0d), got 0x%02h (%0d)",
                         target_addr, expected_mem[target_addr], expected_mem[target_addr],
                         data_out, data_out);
                errors = errors + 1;
            end else begin
                $display("PASS bias_mem address %0d: data_out=0x%02h (%0d)",
                         target_addr, data_out, data_out);
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        addr = 6'd0;
        errors = 0;
        checks = 0;

        $display("==============================================");
        $display("BIAS MEMORY TESTBENCH STARTED");
        $display("Requires data/weights/biases.mem with 42 signed 8-bit hex entries.");
        $display("==============================================");

        // Allow both the DUT and reference $readmemh calls to finish.
        #1;

        // Check every legal address, including first and last.
        for (i = 0; i < NUM_BIASES; i = i + 1)
            read_and_check(i);

        // Revisit selected addresses in a different order to check
        // that the output follows the address, not the prior read.
        read_and_check(41);
        read_and_check(0);
        read_and_check(17);
        read_and_check(32);

        $display("");
        if (errors == 0)
            $display("ALL BIAS MEMORY TESTS PASSED (%0d checks)", checks);
        else
            $display("BIAS MEMORY TESTS FAILED: %0d error(s) in %0d checks", errors, checks);
        $finish;
    end

    initial begin
        #100000;
        $display("ERROR: bias_mem testbench timeout");
        $finish;
    end

endmodule
