`timescale 1ns/1ps

module tb_cycle_counter;

    localparam CLK_PERIOD_NS = 10;

    reg clk;
    reg rst;
    reg start_count;
    reg stop_count;
    wire [31:0] cycle_count;

    integer errors;
    integer checks;
    integer i;

    cycle_counter dut (
        .clk(clk),
        .rst(rst),
        .start_count(start_count),
        .stop_count(stop_count),
        .cycle_count(cycle_count)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD_NS/2) clk = ~clk;

    task check_count;
        input [31:0] expected;
        input integer case_id;
        begin
            checks = checks + 1;
            if (cycle_count !== expected) begin
                $display("FAIL cycle_counter case %0d: expected %0d, got %0d",
                         case_id, expected, cycle_count);
                errors = errors + 1;
            end else begin
                $display("PASS cycle_counter case %0d: cycle_count=%0d",
                         case_id, cycle_count);
            end
        end
    endtask

    initial begin
        rst = 1'b1;
        start_count = 1'b0;
        stop_count = 1'b0;
        errors = 0;
        checks = 0;

        $display("==============================================");
        $display("CYCLE COUNTER TESTBENCH STARTED");
        $display("==============================================");

        // Test 1: synchronous reset.
        repeat (2) @(posedge clk);
        #1;
        check_count(32'd0, 1);

        @(negedge clk);
        rst = 1'b0;

        // Test 2: start_count resets the counter to zero and enables counting.
        @(negedge clk);
        start_count = 1'b1;
        @(posedge clk);
        #1;
        check_count(32'd0, 2);

        @(negedge clk);
        start_count = 1'b0;

        // Test 3: count up over five clock cycles.
        for (i = 1; i <= 5; i = i + 1) begin
            @(posedge clk);
            #1;
            check_count(i, 2+i);
        end

        // Test 4: stop_count halts counting and does not increment
        // on the clock edge where stop_count is asserted.
        @(negedge clk);
        stop_count = 1'b1;
        @(posedge clk);
        #1;
        check_count(32'd5, 8);

        @(negedge clk);
        stop_count = 1'b0;

        // Verify that the value remains stable while stopped.
        repeat (3) begin
            @(posedge clk);
            #1;
            check_count(32'd5, 9);
        end

        // Test 5: restart should clear the old value.
        @(negedge clk);
        start_count = 1'b1;
        @(posedge clk);
        #1;
        check_count(32'd0, 10);

        @(negedge clk);
        start_count = 1'b0;
        @(posedge clk);
        #1;
        check_count(32'd1, 11);

        // Test 6: reset while actively counting.
        @(negedge clk);
        rst = 1'b1;
        @(posedge clk);
        #1;
        check_count(32'd0, 12);

        @(negedge clk);
        rst = 1'b0;
        @(posedge clk);
        #1;
        check_count(32'd0, 13);

        // Test 7: simultaneous start_count and stop_count.
        // In the supplied RTL, start_count has priority over stop_count.
        @(negedge clk);
        start_count = 1'b1;
        stop_count = 1'b1;
        @(posedge clk);
        #1;
        check_count(32'd0, 14);

        @(negedge clk);
        start_count = 1'b0;
        stop_count = 1'b0;
        @(posedge clk);
        #1;
        check_count(32'd1, 15);

        // Stop it and verify the count remains at one.
        @(negedge clk);
        stop_count = 1'b1;
        @(posedge clk);
        #1;
        check_count(32'd1, 16);

        @(negedge clk);
        stop_count = 1'b0;
        repeat (2) begin
            @(posedge clk);
            #1;
            check_count(32'd1, 17);
        end

        $display("");
        if (errors == 0)
            $display("ALL CYCLE COUNTER TESTS PASSED (%0d checks)", checks);
        else
            $display("CYCLE COUNTER TESTS FAILED: %0d error(s) in %0d checks", errors, checks);
        $finish;
    end

    initial begin
        #100000;
        $display("ERROR: cycle_counter testbench timeout");
        $finish;
    end

endmodule
