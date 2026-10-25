`timescale 1ns/1ps

module tb_seven_seg_driver;

    // Use a smaller divider in simulation so its wrap-around
    // can be checked quickly. The decoder itself is unchanged.
    parameter CLK_FREQ = 1000;
    parameter REFRESH_RATE = 10;

    localparam integer CLK_PERIOD_NS = 10;
    localparam integer DIVISOR = CLK_FREQ / REFRESH_RATE;

    reg clk;
    reg rst;
    reg [3:0] digit_in;

    wire [6:0] seg;
    wire [3:0] an;

    integer errors;
    integer d;
    integer i;
    integer expected_counter;

    // Device under test
    seven_seg_driver #(
        .CLK_FREQ(CLK_FREQ),
        .REFRESH_RATE(REFRESH_RATE)
    ) dut (
        .clk       (clk),
        .rst       (rst),
        .digit_in  (digit_in),
        .seg       (seg),
        .an        (an)
    );

    // 100 MHz-equivalent simulation clock: period = 10 ns.
    initial clk = 1'b0;
    always #(CLK_PERIOD_NS/2) clk = ~clk;

    // Check the combinational decoder for a given input digit.
    task check_digit;
        input [3:0] digit;
        reg [6:0] expected_seg;
        begin
            case (digit)
                4'd0:    expected_seg = 7'b1000000;
                4'd1:    expected_seg = 7'b1111001;
                4'd2:    expected_seg = 7'b0100100;
                4'd3:    expected_seg = 7'b0110000;
                4'd4:    expected_seg = 7'b0011001;
                4'd5:    expected_seg = 7'b0010010;
                4'd6:    expected_seg = 7'b0000010;
                4'd7:    expected_seg = 7'b1111000;
                4'd8:    expected_seg = 7'b0000000;
                4'd9:    expected_seg = 7'b0010000;
                default: expected_seg = 7'b1111111;
            endcase

            digit_in = digit;
            #1;

            if (seg !== expected_seg) begin
                errors = errors + 1;
                $display("FAIL: digit=%0d expected seg=%07b actual seg=%07b",
                         digit, expected_seg, seg);
            end

            // RTL enables only the rightmost, active-low digit.
            if (an !== 4'b1110) begin
                errors = errors + 1;
                $display("FAIL: digit=%0d expected an=1110 actual an=%b",
                         digit, an);
            end
        end
    endtask

    initial begin
        rst      = 1'b1;
        digit_in = 4'd0;
        errors   = 0;

        $display("");
        $display("========================================");
        $display("   SEVEN-SEGMENT DRIVER TESTBENCH");
        $display(" CLK_FREQ=%0d REFRESH_RATE=%0d DIVISOR=%0d",
                 CLK_FREQ, REFRESH_RATE, DIVISOR);
        $display("========================================");

        // Test synchronous reset of the refresh counter.
        repeat (2) @(posedge clk);
        #1;
        if (dut.refresh_counter !== 32'd0) begin
            errors = errors + 1;
            $display("FAIL: refresh_counter was not zero after reset");
        end else begin
            $display("PASS: refresh_counter reset to zero");
        end

        // Exercise every 4-bit input: digits 0-9 and invalid
        // inputs 10-15, which must blank all segments.
        $display("");
        $display("Checking seven-segment patterns for inputs 0-15...");
        for (d = 0; d < 16; d = d + 1)
            check_digit(d[3:0]);

        if (errors == 0)
            $display("PASS: All decoder patterns and anode checks passed");

        // Release reset on the falling edge to avoid a race
        // with the DUT's positive-edge sequential logic.
        @(negedge clk);
        rst = 1'b0;

        // Verify the counter increments and wraps at DIVISOR.
        // With DIVISOR=100, expected values are:
        // cycle 1 -> 1, cycle 99 -> 99, cycle 100 -> 0.
        $display("");
        $display("Checking refresh-counter increment and wrap-around...");

        for (i = 1; i <= (2 * DIVISOR); i = i + 1) begin
            @(posedge clk);
            #1;

            expected_counter = i % DIVISOR;

            if (dut.refresh_counter !== expected_counter) begin
                errors = errors + 1;
                if (errors <= 20) begin
                    $display("FAIL: cycle=%0d expected counter=%0d actual=%0d",
                             i, expected_counter, dut.refresh_counter);
                end
            end
        end

        if (dut.refresh_counter !== 32'd0) begin
            errors = errors + 1;
            $display("FAIL: counter did not return to zero after two periods");
        end else begin
            $display("PASS: Counter increment and wrap-around verified");
        end

        // Check reset while the counter is nonzero.
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);
        #1;

        if (dut.refresh_counter !== 32'd0) begin
            errors = errors + 1;
            $display("FAIL: reset did not clear a nonzero counter");
        end else begin
            $display("PASS: Reset clears the counter during operation");
        end

        $display("");
        $display("========================================");
        $display("Total errors: %0d", errors);
        if (errors == 0)
            $display("PASS: ALL SEVEN-SEGMENT TESTS PASSED");
        else
            $display("FAIL: SEVEN-SEGMENT VERIFICATION FAILED");
        $display("========================================");
        $finish;
    end

    initial begin
        #100000;
        $display("FAIL: Seven-segment testbench timeout");
        $finish;
    end

endmodule
