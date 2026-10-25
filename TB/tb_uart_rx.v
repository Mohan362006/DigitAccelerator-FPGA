`timescale 1ns / 1ps

module tb_uart_rx;

    // Use a shorter bit period for fast simulation. The receiver is
    // parameterized, so this exercises the same state-machine timing.
    // At 100 MHz, 32 clocks per bit represents 3.125 Mbaud in simulation.
    // The project configuration (CLK_PER_BIT=868) remains the production
    // setting for 100 MHz / approximately 115200 baud.
    localparam integer CLK_PER_BIT  = 32;
    localparam integer CLK_PERIOD_NS = 10;
    localparam integer BIT_PERIOD_NS = CLK_PER_BIT * CLK_PERIOD_NS;

    reg clk;
    reg rst;
    reg rx_line;

    wire [7:0] rx_data;
    wire       rx_valid;

    reg        expect_valid;
    reg [7:0]  expected_byte;
    reg [7:0]  saved_rx_data;
    reg        previous_rx_valid;

    integer errors;
    integer valid_pulses;
    integer valid_high_cycles;
    integer test_number;

    // Device under test.
    uart_rx #(
        .CLK_PER_BIT(CLK_PER_BIT)
    ) dut (
        .clk      (clk),
        .rst      (rst),
        .rx_line  (rx_line),
        .rx_data  (rx_data),
        .rx_valid (rx_valid)
    );

    // 100 MHz clock, 10 ns period.
    initial clk = 1'b0;
    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    // Monitor rx_valid after nonblocking assignments have settled.
    // A correct accepted byte generates one pulse, one clock cycle wide.
    always @(posedge clk) begin
        #1;

        if (rst === 1'b1) begin
            previous_rx_valid = 1'b0;
        end else begin
            if (rx_valid === 1'b1) begin
                valid_high_cycles = valid_high_cycles + 1;

                if (previous_rx_valid !== 1'b1) begin
                    valid_pulses = valid_pulses + 1;
                end

                if (expect_valid !== 1'b1) begin
                    $display("FAIL: Unexpected rx_valid pulse at time %0t; rx_data=0x%02h",
                             $time, rx_data);
                    errors = errors + 1;
                end else if (rx_data !== expected_byte) begin
                    $display("FAIL: Received 0x%02h; expected 0x%02h at time %0t",
                             rx_data, expected_byte, $time);
                    errors = errors + 1;
                end
            end else if (rx_valid !== 1'b0) begin
                $display("FAIL: rx_valid is X/Z at time %0t", $time);
                errors = errors + 1;
            end

            previous_rx_valid = rx_valid;
        end
    end

    // Send one 8N1 UART frame, LSB first. stop_bit=1 is a valid frame;
    // stop_bit=0 deliberately creates a framing error.
    task send_uart_frame;
        input [7:0] data;
        input       stop_bit;
        integer bit_number;
        begin
            @(negedge clk);
            rx_line = 1'b0; // Start bit.
            repeat (CLK_PER_BIT) @(negedge clk);

            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                rx_line = data[bit_number];
                repeat (CLK_PER_BIT) @(negedge clk);
            end

            rx_line = stop_bit;
            repeat (CLK_PER_BIT) @(negedge clk);

            // Return to the UART idle level.
            rx_line = 1'b1;
        end
    endtask

    // Send a valid byte and verify data, pulse count, and pulse width.
    task check_valid_byte;
        input [7:0] data;
        integer pulses_before;
        integer high_cycles_before;
        begin
            test_number = test_number + 1;
            pulses_before = valid_pulses;
            high_cycles_before = valid_high_cycles;
            expected_byte = data;
            expect_valid = 1'b1;

            $display("TEST %0d: valid frame 0x%02h", test_number, data);
            send_uart_frame(data, 1'b1);

            // The receiver samples the stop bit before the stop bit ends.
            repeat (4) @(negedge clk);

            if ((valid_pulses - pulses_before) != 1) begin
                $display("FAIL: Expected one rx_valid pulse for 0x%02h; observed %0d",
                         data, valid_pulses - pulses_before);
                errors = errors + 1;
            end

            if ((valid_high_cycles - high_cycles_before) != 1) begin
                $display("FAIL: rx_valid width for 0x%02h was %0d clock cycles; expected 1",
                         data, valid_high_cycles - high_cycles_before);
                errors = errors + 1;
            end

            if (rx_data !== data) begin
                $display("FAIL: rx_data=0x%02h; expected 0x%02h", rx_data, data);
                errors = errors + 1;
            end else begin
                $display("PASS: 0x%02h received correctly with a one-cycle valid pulse", data);
            end

            expect_valid = 1'b0;
            repeat (CLK_PER_BIT) @(negedge clk);
        end
    endtask

    // A short low pulse should be rejected as a false start.
    task check_false_start;
        integer pulses_before;
        begin
            test_number = test_number + 1;
            pulses_before = valid_pulses;
            expect_valid = 1'b0;

            $display("TEST %0d: false-start glitch rejection", test_number);
            @(negedge clk);
            rx_line = 1'b0;
            repeat (4) @(negedge clk); // Much shorter than half a bit.
            rx_line = 1'b1;

            repeat (2 * CLK_PER_BIT) @(negedge clk);

            if (valid_pulses != pulses_before) begin
                $display("FAIL: False start generated rx_valid.");
                errors = errors + 1;
            end else begin
                $display("PASS: Short false start rejected.");
            end

            repeat (CLK_PER_BIT) @(negedge clk);
        end
    endtask

    // A low stop bit must be rejected and must not overwrite rx_data.
    task check_bad_stop_bit;
        integer pulses_before;
        begin
            test_number = test_number + 1;
            pulses_before = valid_pulses;
            saved_rx_data = rx_data;
            expect_valid = 1'b0;

            $display("TEST %0d: invalid stop-bit rejection", test_number);
            send_uart_frame(8'hA5, 1'b0);
            repeat (4) @(negedge clk);

            if (valid_pulses != pulses_before) begin
                $display("FAIL: Frame with low stop bit was accepted.");
                errors = errors + 1;
            end else begin
                $display("PASS: Invalid stop bit did not generate rx_valid.");
            end

            if (rx_data !== saved_rx_data) begin
                $display("FAIL: rx_data changed after invalid frame; before=0x%02h after=0x%02h",
                         saved_rx_data, rx_data);
                errors = errors + 1;
            end else begin
                $display("PASS: rx_data retained its previous value.");
            end

            repeat (CLK_PER_BIT) @(negedge clk);
        end
    endtask

    // Global watchdog: test should finish well before this limit.
    initial begin
        #2000000;
        $display("FAIL: Global testbench timeout at time %0t", $time);
        $finish;
    end

    initial begin
        rst                = 1'b1;
        rx_line            = 1'b1;
        expect_valid       = 1'b0;
        expected_byte      = 8'h00;
        saved_rx_data      = 8'h00;
        previous_rx_valid  = 1'b0;
        errors             = 0;
        valid_pulses       = 0;
        valid_high_cycles  = 0;
        test_number        = 0;

        $display("====================================================");
        $display("UART RX TESTBENCH STARTED");
        $display("CLK_PER_BIT=%0d, clock period=%0d ns, bit period=%0d ns",
                 CLK_PER_BIT, CLK_PERIOD_NS, BIT_PERIOD_NS);
        $display("====================================================");

        // Reset and verify known initial outputs.
        repeat (5) @(posedge clk);
        #2;
        if (rx_data !== 8'h00 || rx_valid !== 1'b0) begin
            $display("FAIL: Reset outputs incorrect: rx_data=0x%02h rx_valid=%b",
                     rx_data, rx_valid);
            errors = errors + 1;
        end else begin
            $display("PASS: Reset outputs initialized correctly.");
        end

        @(negedge clk);
        rst = 1'b0;
        repeat (2 * CLK_PER_BIT) @(negedge clk);

        // Standard UART patterns and bit-order coverage.
        check_valid_byte(8'h00);
        check_valid_byte(8'hFF);
        check_valid_byte(8'h55);
        check_valid_byte(8'hAA);
        check_valid_byte(8'hA3);
        check_valid_byte(8'h96);
        check_valid_byte(8'h01);
        check_valid_byte(8'h02);
        check_valid_byte(8'h04);
        check_valid_byte(8'h08);
        check_valid_byte(8'h10);
        check_valid_byte(8'h20);
        check_valid_byte(8'h40);
        check_valid_byte(8'h80);

        // Framing robustness checks.
        check_false_start;
        check_bad_stop_bit;

        // Final report.
        $display("");
        $display("====================================================");
        if (errors == 0) begin
            $display("ALL UART RX TESTS PASSED");
        end else begin
            $display("UART RX TESTS FAILED: %0d error(s)", errors);
        end
        $display("Valid pulses observed : %0d", valid_pulses);
        $display("rx_valid high cycles  : %0d", valid_high_cycles);
        $display("Errors                : %0d", errors);
        $display("====================================================");
        $finish;
    end

endmodule
