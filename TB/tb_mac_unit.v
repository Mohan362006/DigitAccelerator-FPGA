`timescale 1ns / 1ps

module tb_mac_unit;

    reg clk;
    reg rst;
    reg clear;
    reg enable;

    reg signed [7:0] pixel_val;
    reg signed [7:0] weight_val;

    wire signed [19:0] result;

    // Instantiate the MAC unit (matches mac_unit.v exactly)
    mac_unit uut (
        .clk         (clk),
        .rst         (rst),
        .clear       (clear),
        .enable      (enable),
        .pixel_val   (pixel_val),
        .weight_val  (weight_val),
        .result      (result)
    );

    // 10 ns clock period
    always #5 clk = ~clk;

    initial begin
        // Initialize signals
        clk        = 0;
        rst        = 1;
        clear      = 0;
        enable     = 0;
        pixel_val  = 0;
        weight_val = 0;

        // Apply reset
        repeat (2) @(posedge clk);
        @(negedge clk);
        rst = 0;

        // ==========================================
        // Test 1: Positive * Positive (5 * 3 = 15)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1;
        @(negedge clk);
        clear      = 0;
        pixel_val  = 8'sd5;
        weight_val = 8'sd3;
        enable     = 1;
        @(posedge clk); #1;
        if (result === 20'sd15) $display("PASS: Test 1 - Pos * Pos");
        else $display("FAIL: Test 1 - Expected 15, Got %0d", $signed(result));

        // ==========================================
        // Test 2: Positive * Negative (4 * -5 = -20)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1;
        @(negedge clk);
        clear      = 0;
        pixel_val  = 8'sd4;
        weight_val = -8'sd5;
        enable     = 1;
        @(posedge clk); #1;
        if (result === -20'sd20) $display("PASS: Test 2 - Pos * Neg");
        else $display("FAIL: Test 2 - Expected -20, Got %0d", $signed(result));

        // ==========================================
        // Test 3: Negative * Positive (-2 * 6 = -12)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1;
        @(negedge clk);
        clear      = 0;
        pixel_val  = -8'sd2;
        weight_val = 8'sd6;
        enable     = 1;
        @(posedge clk); #1;
        if (result === -20'sd12) $display("PASS: Test 3 - Neg * Pos");
        else $display("FAIL: Test 3 - Expected -12, Got %0d", $signed(result));

        // ==========================================
        // Test 4: Negative * Negative (-3 * -4 = 12)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1;
        @(negedge clk);
        clear      = 0;
        pixel_val  = -8'sd3;
        weight_val = -8'sd4;
        enable     = 1;
        @(posedge clk); #1;
        if (result === 20'sd12) $display("PASS: Test 4 - Neg * Neg");
        else $display("FAIL: Test 4 - Expected 12, Got %0d", $signed(result));

        // ==========================================
        // Test 5: Extreme Boundary (-128 * -128 = 16384)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1;
        @(negedge clk);
        clear      = 0;
        pixel_val  = 8'sh80; // -128
        weight_val = 8'sh80; // -128
        enable     = 1;
        @(posedge clk); #1;
        if (result === 20'sd16384) $display("PASS: Test 5 - Extreme Boundaries");
        else $display("FAIL: Test 5 - Expected 16384, Got %0d", $signed(result));

        // ==========================================
        // Test 6: Hold Test (enable = 0)
        // ==========================================
        @(negedge clk);
        enable     = 0; 
        pixel_val  = 8'sd7; // Change inputs, should be ignored
        weight_val = 8'sd3;
        @(posedge clk); #1;
        if (result === 20'sd16384) $display("PASS: Test 6 - Hold");
        else $display("FAIL: Test 6 - Expected 16384, Got %0d", $signed(result));

        // ==========================================
        // Test 7: Clear Priority (clear=1 AND enable=1)
        // ==========================================
        @(negedge clk);
        clear  = 1;
        enable = 1; // Both active! Clear must win.
        @(posedge clk); #1;
        if (result === 20'sd0) $display("PASS: Test 7 - Clear Priority");
        else $display("FAIL: Test 7 - Expected 0, Got %0d", $signed(result));

        // ==========================================
        // Test 8: Reset Priority (Load non-zero, assert rst)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1; // Ensure it is 0
        @(negedge clk);
        clear = 0; pixel_val = 8'sd5; weight_val = 8'sd3; enable = 1;
        @(posedge clk); #1; // Accumulate 15
        
        @(negedge clk);
        rst = 1; // Assert reset
        @(posedge clk); #1;
        if (result === 20'sd0) $display("PASS: Test 8 - Reset Priority");
        else $display("FAIL: Test 8 - Expected 0, Got %0d", $signed(result));
        
        @(negedge clk); // FIX: Deassert rst on falling edge
        rst = 0;

        // ==========================================
        // Test 9: Multi-Cycle Accumulation (15 + 8 = 23)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1;
        @(negedge clk);
        clear = 0; 
        pixel_val = 8'sd5; weight_val = 8'sd3; enable = 1;
        @(posedge clk); #1;
        @(negedge clk);
        pixel_val = 8'sd4; weight_val = 8'sd2; enable = 1; // Do NOT clear
        @(posedge clk); #1;
        
        if (result === 20'sd23) $display("PASS: Test 9 - Multi-Cycle Accumulation");
        else $display("FAIL: Test 9 - Expected 23, Got %0d", $signed(result));

        // ==========================================
        // Test 10: Mixed-Sign Accumulation (15 + (-20) = -5)
        // ==========================================
        @(negedge clk);
        clear = 1; enable = 0;
        @(posedge clk); #1;
        @(negedge clk);
        clear = 0; 
        pixel_val = 8'sd5; weight_val = 8'sd3; enable = 1;
        @(posedge clk); #1;
        @(negedge clk);
        pixel_val = 8'sd4; weight_val = -8'sd5; enable = 1; // Accumulate negative
        @(posedge clk); #1;
        
        if (result === -20'sd5) $display("PASS: Test 10 - Mixed-Sign Accumulation");
        else $display("FAIL: Test 10 - Expected -5, Got %0d", $signed(result));

        $display("Testbench execution complete.");
        $finish;
    end

endmodule
