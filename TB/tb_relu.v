`timescale 1ns/1ps

module tb_relu;

    parameter DATA_WIDTH = 8;

    reg signed [DATA_WIDTH-1:0] data_in;
    wire signed [DATA_WIDTH-1:0] data_out;

    reg signed [DATA_WIDTH-1:0] expected;
    integer i;
    integer min_value;
    integer max_value;
    integer errors;
    integer tests_run;

    // Device under test
    relu #(
        .DATA_WIDTH(DATA_WIDTH)
    ) dut (
        .data_in  (data_in),
        .data_out (data_out)
    );

    initial begin
        data_in   = 0;
        expected  = 0;
        errors    = 0;
        tests_run = 0;

        min_value = -(1 << (DATA_WIDTH-1));
        max_value =  (1 << (DATA_WIDTH-1)) - 1;

        $display("");
        $display("========================================");
        $display("         ReLU TESTBENCH STARTED");
        $display(" DATA_WIDTH = %0d", DATA_WIDTH);
        $display(" Input range = %0d through %0d",
                 min_value, max_value);
        $display("========================================");

        // Exhaustively test every representable signed input.
        for (i = min_value; i <= max_value; i = i + 1) begin
            data_in = i;

            if (i < 0)
                expected = {DATA_WIDTH{1'b0}};
            else
                expected = i;

            // Allow the combinational assignment to settle.
            #1;
            tests_run = tests_run + 1;

            if (data_out !== expected) begin
                errors = errors + 1;
                if (errors <= 10) begin
                    $display("FAIL: input=%0d expected=%0d actual=%0d",
                             i, expected, data_out);
                end
            end
        end

        $display("");
        $display("ReLU input cases checked: %0d", tests_run);
        $display("Errors: %0d", errors);

        if (errors == 0)
            $display("PASS: ALL ReLU TESTS PASSED");
        else
            $display("FAIL: ReLU verification failed");

        $display("========================================");
        $finish;
    end

    // Watchdog in case the testbench is accidentally modified
    // and fails to complete.
    initial begin
        #10000;
        $display("FAIL: ReLU testbench timeout");
        $finish;
    end

endmodule
