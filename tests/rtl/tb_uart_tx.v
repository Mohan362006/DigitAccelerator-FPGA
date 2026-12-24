`timescale 1ns/1ps

module tb_uart_tx;

    //========================================================
    // 1. PARAMETERS
    // Match the parameters in uart_tx.v
    //========================================================

    parameter CLK_PER_BIT = 868;

    localparam CLK_PERIOD_NS = 10;
    localparam BIT_PERIOD_NS = CLK_PER_BIT * CLK_PERIOD_NS;


    //========================================================
    // 2. TESTBENCH SIGNALS
    //========================================================

    reg clk;
    reg rst;
    reg tx_start;
    reg [7:0] tx_data;

    wire tx_line;
    wire tx_busy;


    //========================================================
    // 3. TESTBENCH MONITORING VARIABLES
    //========================================================

    integer errors;
    integer test_count;
    integer busy_rise_count;

    reg [7:0] last_test_data;


    //========================================================
    // 4. DEVICE UNDER TEST
    //========================================================

    uart_tx #(
        .CLK_PER_BIT(CLK_PER_BIT)
    ) dut (
        .clk      (clk),
        .rst      (rst),
        .tx_start (tx_start),
        .tx_data  (tx_data),
        .tx_line  (tx_line),
        .tx_busy  (tx_busy)
    );


    //========================================================
    // 5. CLOCK GENERATION
    //
    // Clock frequency = 100 MHz
    // Clock period    = 10 ns
    //========================================================

    initial begin
        clk = 1'b0;
    end

    always #(CLK_PERIOD_NS / 2)
        clk = ~clk;


    //========================================================
    // 6. MONITOR TRANSMISSION STARTS
    //
    // Count each rising edge of tx_busy.
    //
    // One correctly accepted transmission should produce
    // one rising edge of tx_busy.
    //========================================================

    initial begin
        busy_rise_count = 0;
    end

    always @(posedge tx_busy) begin

        if (rst === 1'b0)
            busy_rise_count = busy_rise_count + 1;

    end


    //========================================================
    // 7. GLOBAL SIMULATION TIMEOUT
    //
    // Prevents a stalled simulation from running forever.
    //========================================================

    initial begin

        #100000000;

        $display("");
        $display("==========================================");
        $display("FAIL: GLOBAL SIMULATION TIMEOUT");
        $display("UART TX did not finish in time.");
        $display("==========================================");

        $finish;

    end


    //========================================================
    // 8. TASK: TRANSMIT AND VERIFY ONE BYTE
    //
    // Checks:
    //   1. Start bit is LOW.
    //   2. All eight data bits are correct.
    //   3. Data is transmitted LSB first.
    //   4. Stop bit is HIGH.
    //   5. tx_busy remains HIGH during the frame.
    //   6. tx_busy returns LOW after transmission.
    //   7. A tx_start pulse during transmission is ignored.
    //   8. No unintended extra transmission occurs.
    //
    // inject_busy_request:
    //   0 = Normal transmission.
    //   1 = Attempt a second transmission while busy.
    //
    // busy_request_data:
    //   Data supplied with the attempted busy-time request.
    //========================================================

    task transmit_and_check;

        input [7:0] test_data;
        input inject_busy_request;
        input [7:0] busy_request_data;

        integer bit_index;
        integer baseline_busy_rises;

        begin

            test_count = test_count + 1;

            last_test_data = test_data;

            baseline_busy_rises = busy_rise_count;


            $display("");
            $display("------------------------------------------");
            $display("TEST %0d: Transmitting 0x%02h",
                     test_count, test_data);
            $display("------------------------------------------");


            // Wait until the transmitter is idle.

            wait (tx_busy === 1'b0);

            @(negedge clk);


            // Prepare the byte and assert tx_start.

            tx_data  = test_data;
            tx_start = 1'b1;


            // The transmitter accepts tx_start at this edge.

            @(posedge clk);

            #1;


            // Check that transmission begins correctly.

            if (tx_busy !== 1'b1) begin

                $display(
                    "FAIL: tx_busy did not assert after tx_start."
                );

                errors = errors + 1;

            end


            if (tx_line !== 1'b0) begin

                $display(
                    "FAIL: Start bit is not LOW."
                );

                $display(
                    "Actual tx_line = %b",
                    tx_line
                );

                errors = errors + 1;

            end


            // Deassert the start request.
            // The byte has already been captured by the DUT.

            tx_start = 1'b0;


            // Use parallel branches so an optional
            // busy-time request does not disturb sampling.


            fork

                //============================================
                // BRANCH A: VERIFY THE UART FRAME
                //============================================

                begin

                    // Sample the centre of the start bit.

                    #(BIT_PERIOD_NS / 2);


                    if (tx_line !== 1'b0) begin

                        $display(
                            "FAIL: Start bit was not LOW at its midpoint."
                        );

                        errors = errors + 1;

                    end


                    if (tx_busy !== 1'b1) begin

                        $display(
                            "FAIL: tx_busy deasserted during the start bit."
                        );

                        errors = errors + 1;

                    end


                    // Sample the centre of each data bit.
                    //
                    // The first data-bit sample occurs
                    // 1.5 bit periods after the start edge.

                    for (bit_index = 0;
                         bit_index < 8;
                         bit_index = bit_index + 1) begin

                        #(BIT_PERIOD_NS);


                        if (tx_line !== test_data[bit_index]) begin

                            $display("");

                            $display(
                                "FAIL: Incorrect UART data bit."
                            );

                            $display(
                                "Transmitted byte : 0x%02h",
                                test_data
                            );

                            $display(
                                "Bit index        : %0d",
                                bit_index
                            );

                            $display(
                                "Expected bit     : %b",
                                test_data[bit_index]
                            );

                            $display(
                                "Actual tx_line   : %b",
                                tx_line
                            );

                            errors = errors + 1;

                        end


                        if (tx_busy !== 1'b1) begin

                            $display(
                                "FAIL: tx_busy dropped during data bit %0d.",
                                bit_index
                            );

                            errors = errors + 1;

                        end

                    end


                    // After eight data-bit samples,
                    // sample the centre of the stop bit.

                    #(BIT_PERIOD_NS);


                    if (tx_line !== 1'b1) begin

                        $display(
                            "FAIL: Stop bit is not HIGH."
                        );

                        errors = errors + 1;

                    end


                    if (tx_busy !== 1'b1) begin

                        $display(
                            "FAIL: tx_busy dropped before the stop bit ended."
                        );

                        errors = errors + 1;

                    end


                    // Move past the end of the stop bit.

                    #(BIT_PERIOD_NS / 2);

                    #2;


                    // The transmitter should now be idle.

                    if (tx_busy !== 1'b0) begin

                        $display(
                            "FAIL: tx_busy did not deassert after the frame."
                        );

                        errors = errors + 1;

                    end


                    if (tx_line !== 1'b1) begin

                        $display(
                            "FAIL: tx_line did not return to idle-HIGH."
                        );

                        errors = errors + 1;

                    end

                end


                //============================================
                // BRANCH B: OPTIONAL BUSY-TIME REQUEST
                //============================================

                begin

                    if (inject_busy_request) begin

                        // Wait until the original frame
                        // is already in progress.

                        #(3 * BIT_PERIOD_NS);

                        @(negedge clk);


                        // Attempt to initiate another byte.

                        tx_data  = busy_request_data;
                        tx_start = 1'b1;


                        // Keep tx_start asserted for one
                        // clock cycle only.

                        @(negedge clk);

                        tx_start = 1'b0;


                        $display(
                            "INFO: Issued tx_start=1 while transmitter was busy."
                        );

                    end

                end

            join


            // Leave the transmitter idle for a full
            // bit period to detect an unintended retrigger.

            repeat (CLK_PER_BIT)
                @(negedge clk);


            if (tx_busy !== 1'b0) begin

                $display(
                    "FAIL: Transmitter became busy again unexpectedly."
                );

                errors = errors + 1;

            end


            if (tx_line !== 1'b1) begin

                $display(
                    "FAIL: UART line is not idle-HIGH after transmission."
                );

                errors = errors + 1;

            end


            // Exactly one new transmission should have
            // started during this test.

            if (busy_rise_count != baseline_busy_rises + 1) begin

                $display(
                    "FAIL: Expected one transmission start."
                );

                $display(
                    "Busy-rise counter before test: %0d",
                    baseline_busy_rises
                );

                $display(
                    "Busy-rise counter after test : %0d",
                    busy_rise_count
                );

                errors = errors + 1;

            end


            if (errors == 0) begin

                $display(
                    "PASS: Frame 0x%02h transmitted and checked.",
                    test_data
                );

            end

        end

    endtask


    //========================================================
    // 9. MAIN TEST SEQUENCE
    //========================================================

    initial begin

        // Initialize all input signals.

        rst      = 1'b1;
        tx_start = 1'b0;
        tx_data  = 8'h00;

        errors          = 0;
        test_count      = 0;
        last_test_data  = 8'h00;


        $display("");
        $display("==========================================");
        $display("       UART TX TESTBENCH STARTED");
        $display("==========================================");

        $display(
            "CLK_PER_BIT = %0d",
            CLK_PER_BIT
        );

        $display(
            "Clock period = %0d ns",
            CLK_PERIOD_NS
        );

        $display(
            "UART bit period = %0d ns",
            BIT_PERIOD_NS
        );


        //====================================================
        // TEST 1: RESET
        //====================================================

        $display("");
        $display("TEST 1: Checking reset behaviour");


        repeat (5)
            @(posedge clk);

        #1;


        if (tx_line !== 1'b1) begin

            $display(
                "FAIL: tx_line should be HIGH after reset."
            );

            errors = errors + 1;

        end


        if (tx_busy !== 1'b0) begin

            $display(
                "FAIL: tx_busy should be LOW after reset."
            );

            errors = errors + 1;

        end


        if (
            dut.state !== 2'd0 ||
            dut.clk_count !== 16'd0 ||
            dut.bit_index !== 3'd0 ||
            dut.data_reg !== 8'd0
        ) begin

            $display(
                "FAIL: Internal TX registers were not reset correctly."
            );

            errors = errors + 1;

        end
        else begin

            $display(
                "PASS: Reset initialized the transmitter correctly."
            );

        end


        // Release reset away from the rising edge.

        @(negedge clk);

        rst = 1'b0;


        repeat (5)
            @(negedge clk);


        //====================================================
        // TEST 2: ALL ZEROES
        //====================================================

        // Binary: 00000000

        transmit_and_check(
            8'h00,
            1'b0,
            8'h00
        );


        //====================================================
        // TEST 3: ALL ONES
        //====================================================

        // Binary: 11111111

        transmit_and_check(
            8'hFF,
            1'b0,
            8'h00
        );


        //====================================================
        // TEST 4: ALTERNATING BITS
        //====================================================

        // Binary: 01010101

        transmit_and_check(
            8'h55,
            1'b0,
            8'h00
        );


        // Binary: 10101010

        transmit_and_check(
            8'hAA,
            1'b0,
            8'h00
        );


        //====================================================
        // TEST 5: MIXED BIT PATTERNS
        //====================================================

        transmit_and_check(
            8'hA3,
            1'b0,
            8'h00
        );

        transmit_and_check(
            8'h96,
            1'b0,
            8'h00
        );

        transmit_and_check(
            8'hC7,
            1'b0,
            8'h00
        );


        //====================================================
        // TEST 6: SINGLE-BIT PATTERNS
        //
        // Useful for identifying incorrect bit order.
        //====================================================

        transmit_and_check(
            8'h01,
            1'b0,
            8'h00
        );

        transmit_and_check(
            8'h80,
            1'b0,
            8'h00
        );


        //====================================================
        // TEST 7: START REQUEST WHILE BUSY
        //
        // Send 0x3C normally.
        //
        // While it is transmitting, attempt to send 0xA5.
        //
        // The TX module should ignore the second request
        // because its state is not IDLE.
        //====================================================

        transmit_and_check(
            8'h3C,
            1'b1,
            8'hA5
        );


        //====================================================
        // TEST 8: TRANSMIT AFTER A BUSY-TIME REQUEST
        //
        // Confirm that the transmitter still accepts a
        // legitimate new request after returning to IDLE.
        //====================================================

        transmit_and_check(
            8'h5A,
            1'b0,
            8'h00
        );


        //====================================================
        // TEST 9: RESET DURING TRANSMISSION
        //
        // Reset the transmitter while a frame is active.
        // The serial line should return HIGH and tx_busy
        // should clear.
        //====================================================

        $display("");
        $display("------------------------------------------");
        $display("TEST 9: Reset during transmission");
        $display("------------------------------------------");


        wait (tx_busy === 1'b0);

        @(negedge clk);

        tx_data  = 8'hF0;
        tx_start = 1'b1;


        @(posedge clk);

        #1;


        tx_start = 1'b0;


        if (
            tx_busy !== 1'b1 ||
            tx_line !== 1'b0
        ) begin

            $display(
                "FAIL: Could not start the reset-interruption test."
            );

            errors = errors + 1;

        end
        else begin

            $display(
                "INFO: Transmission started; reset will interrupt the frame."
            );

        end


        // Wait until the transmitter is well inside
        // the frame, then assert reset.

        repeat (CLK_PER_BIT + 10)
            @(negedge clk);

        rst = 1'b1;


        repeat (3)
            @(posedge clk);

        #1;


        if (tx_line !== 1'b1) begin

            $display(
                "FAIL: Reset did not return tx_line to HIGH."
            );

            errors = errors + 1;

        end


        if (tx_busy !== 1'b0) begin

            $display(
                "FAIL: Reset did not clear tx_busy."
            );

            errors = errors + 1;

        end


        if (dut.state !== 2'd0) begin

            $display(
                "FAIL: Reset did not return the FSM to IDLE."
            );

            errors = errors + 1;

        end
        else begin

            $display(
                "PASS: Reset interrupted transmission and restored IDLE."
            );

        end


        // Release reset.

        @(negedge clk);

        rst = 1'b0;


        repeat (5)
            @(negedge clk);


        if (
            tx_line !== 1'b1 ||
            tx_busy !== 1'b0
        ) begin

            $display(
                "FAIL: Incorrect output after reset release."
            );

            errors = errors + 1;

        end
        else begin

            $display(
                "PASS: Transmitter remained idle after reset release."
            );

        end


        //====================================================
        // TEST 10: TRANSMIT AFTER RESET RECOVERY
        //====================================================

        transmit_and_check(
            8'h69,
            1'b0,
            8'h00
        );


        //====================================================
        // FINAL REPORT
        //====================================================

        $display("");
        $display("==========================================");

        if (errors == 0) begin

            $display("       ALL UART TX TESTS PASSED");

        end
        else begin

            $display("       UART TX VERIFICATION FAILED");

        end

        $display("==========================================");

        $display(
            "Frame tests completed : %0d",
            test_count
        );

        $display(
            "TX busy rising edges  : %0d",
            busy_rise_count
        );

        $display(
            "Total errors          : %0d",
            errors
        );

        $display("==========================================");


        if (errors != 0) begin

            $display(
                "Inspect the waveform at the first failing test."
            );

        end


        $finish;

    end

endmodule