 `timescale 1ns/1ps

// Self-checking integration testbench for mnist_top.
module tb_mnist_top;

    localparam integer CLK_PERIOD_NS = 10;
    localparam integer CLK_PER_BIT   = 868;
    localparam integer HALF_BIT      = CLK_PER_BIT / 2;
    localparam integer IMAGE_BYTES   = 784;
    localparam integer EXPECTED_DIGIT = 7;
    localparam integer MIN_CYCLES    = 24000;
    localparam integer MAX_CYCLES    = 27000;
    localparam [6:0] SEG_7 = 7'b1111000;

    // Changed to standard filename for Vivado simulation directory
    localparam IMAGE_PATH = "data/input-vectors/image_0.mem";

    reg clk;
    reg rst;
    reg uart_rx_pin;
    wire uart_tx_pin;
    wire [6:0] seg;
    wire [3:0] an;
    wire [7:0] led;

    reg [7:0] image [0:IMAGE_BYTES-1];
    reg [7:0] response [0:31];
    integer errors;
    integer response_count;
    integer done_pulses;
    reg previous_done;
    integer k;

    mnist_top dut (
        .clk(clk),
        .rst(rst),
        .uart_rx_pin(uart_rx_pin),
        .uart_tx_pin(uart_tx_pin),
        .seg(seg),
        .an(an),
        .led(led)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD_NS / 2) clk = ~clk;

    always @(posedge dut.clk_50) begin
        #1;
        if (rst) begin
            previous_done = 1'b0;
        end else begin
            if (led[6] === 1'b1)
                done_pulses = done_pulses + 1;
            if (led[6] === 1'b1 && previous_done === 1'b1) begin
                $display("ERROR: done remained asserted for more than one clock");
                errors = errors + 1;
            end
            previous_done = led[6];

            if (led[7] === 1'b1) begin
                for (k = 0; k < 10; k = k + 1) begin
                    if (^dut.logits[k] === 1'bx) begin
                        $display("ERROR: logits[%0d] contains X/Z while busy", k);
                        errors = errors + 1;
                    end
                end
            end
        end
    end

    task monitor_uart_tx;
        integer bit_number;
        reg [7:0] decoded;
        begin
            forever begin
                @(negedge uart_tx_pin);
                if (dut.u_uart_tx.state == 2'd1) begin
                    repeat (HALF_BIT) @(posedge clk);
                    if (uart_tx_pin !== 1'b0) begin
                        $display("ERROR: UART TX start bit is not low");
                        errors = errors + 1;
                    end
                    decoded = 8'h00;
                    for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                        repeat (CLK_PER_BIT) @(posedge clk);
                        decoded[bit_number] = uart_tx_pin;
                    end
                    repeat (CLK_PER_BIT) @(posedge clk);
                    if (uart_tx_pin !== 1'b1) begin
                        $display("ERROR: UART TX stop bit is not high");
                        errors = errors + 1;
                    end
                    if (response_count < 32)
                        response[response_count] = decoded;
                    response_count = response_count + 1;
                    $display("UART TX byte %0d: 0x%02h", response_count, decoded);
                end
            end
        end
    endtask

    task send_uart_byte;
        input [7:0] data;
        integer bit_number;
        begin
            @(negedge clk);
            uart_rx_pin = 1'b0;
            repeat (CLK_PER_BIT) @(negedge clk);
            for (bit_number = 0; bit_number < 8; bit_number = bit_number + 1) begin
                uart_rx_pin = data[bit_number];
                repeat (CLK_PER_BIT) @(negedge clk);
            end
            uart_rx_pin = 1'b1;
            repeat (CLK_PER_BIT) @(negedge clk);
        end
    endtask

    task send_image;
        integer byte_number;
        begin
            wait (rst === 1'b0);
            wait (led[7] === 1'b0);
            for (byte_number = 0; byte_number < IMAGE_BYTES; byte_number = byte_number + 1)
                send_uart_byte(image[byte_number]);
        end
    endtask

    task wait_for_response;
        input integer first_byte;
        input [8*8-1:0] label;
        integer timeout;
        integer expected_count;
        reg [15:0] cycle_count_value;
        begin
            expected_count = first_byte + 3;
            timeout = 0;
            while (response_count < expected_count && timeout < 30000000) begin
                @(posedge clk);
                timeout = timeout + 1;
            end
            if (response_count < expected_count) begin
                $display("ERROR: Timed out waiting for %0s UART response", label);
                errors = errors + 1;
            end else begin
                if (response[first_byte] !== {4'd0, EXPECTED_DIGIT}) begin
                    $display("ERROR: %0s prediction was 0x%02h, expected 0x%02h",
                           label, response[first_byte], {4'd0, EXPECTED_DIGIT});
                    errors = errors + 1;
                end
                cycle_count_value = {response[first_byte + 1], response[first_byte + 2]};
                $display("%0s cycle count: %0d", label, cycle_count_value);
                if (cycle_count_value < MIN_CYCLES || cycle_count_value > MAX_CYCLES) begin
                    $display("ERROR: %0s cycle count %0d is outside [%0d,%0d]",
                           label, cycle_count_value, MIN_CYCLES, MAX_CYCLES);
                    errors = errors + 1;
                end
                if (led[3:0] !== EXPECTED_DIGIT) begin
                    $display("ERROR: %0s LED digit is %0d, expected %0d",
                           label, led[3:0], EXPECTED_DIGIT);
                    errors = errors + 1;
                end
                if (an !== 4'b1110 || seg !== SEG_7) begin
                    $display("ERROR: %0s seven-segment output is an=%b seg=%b", label, an, seg);
                    errors = errors + 1;
                end
            end
        end
    endtask

    // Launch the UART monitor in its own block (Fixes fork/join_none)
    initial begin
        monitor_uart_tx();
    end

    integer image_number;
    integer baseline_done;
    integer baseline_response;

    initial begin
        errors = 0;
        response_count = 0;
        done_pulses = 0;
        previous_done = 1'b0;
        rst = 1'b1;
        uart_rx_pin = 1'b1;

        $display("TEST 1: initialization and reset");
        repeat (5) @(posedge clk);
        #1;
        if (uart_tx_pin !== 1'b1 || led !== 8'h00 ||
            an !== 4'b1110 || seg !== 7'b1000000) begin
            $display("ERROR: Reset outputs incorrect: tx=%b led=%b an=%b seg=%b",
                   uart_tx_pin, led, an, seg);
            errors = errors + 1;
        end
        rst = 1'b0;
        repeat (3) @(posedge clk);
        #1;
        if (led[7] !== 1'b0) begin
            $display("ERROR: FSM is not idle after reset release");
            errors = errors + 1;
        end

        $readmemh(IMAGE_PATH, image);
        for (image_number = 0; image_number < IMAGE_BYTES; image_number = image_number + 1) begin
            if (^image[image_number] === 1'bx) begin
                $display("FATAL: Image memory entry %0d is X; failed to load %0s",
                       image_number, IMAGE_PATH);
                $finish;
            end
        end
        $display("Image loaded: %0d bytes", IMAGE_BYTES);

        $display("TEST 2: golden image inference");
        baseline_response = response_count;
        baseline_done = done_pulses;
        send_image();
        wait (led[7] === 1'b1);
        $display("FSM busy asserted during inference");
        wait_for_response(baseline_response, "first inference");
        wait (led[7] === 1'b0);
        #1;
        if (done_pulses <= baseline_done) begin
            $display("ERROR: done did not pulse when inference completed");
            errors = errors + 1;
        end

        $display("TEST 3: seven-segment and LED completion outputs");
        if (led[7] !== 1'b0 || led[3:0] !== EXPECTED_DIGIT ||
            an !== 4'b1110 || seg !== SEG_7) begin
            $display("ERROR: Completion outputs incorrect: led=%b an=%b seg=%b",
                   led, an, seg);
            errors = errors + 1;
        end

        $display("TEST 4: sequential inference and UART lockout");
        baseline_response = response_count;
        send_image();
        wait (led[7] === 1'b1);
        // A complete byte sent while busy must not alter the image or start
        // another run.
        send_uart_byte(8'hA5);
        if (dut.byte_count !== 10'd0) begin
            $display("ERROR: byte_count changed before second frame was accepted");
            errors = errors + 1;
        end
        if (led[7] !== 1'b1 || response_count !== baseline_response) begin
            $display("ERROR: UART activity during computation was not locked out");
            errors = errors + 1;
        end
        wait_for_response(baseline_response, "second inference");
        wait (led[7] === 1'b0);

        $display("TEST 5: mid-computation reset and recovery");
        // Sequential logic replaces fork/join_any/disable
        send_image();
        wait (led[7] === 1'b1);
        repeat (10000) @(posedge clk);
        rst = 1'b1;
        uart_rx_pin = 1'b1;
        repeat (3) @(posedge clk);
        #1;
        
        if (led[7] !== 1'b0 || uart_tx_pin !== 1'b1) begin
            $display("ERROR: Reset did not abort busy inference cleanly: led=%b tx=%b",
                   led, uart_tx_pin);
            errors = errors + 1;
        end
        
        if (response_count !== baseline_response + 3) begin
            $display("ERROR: Mid-computation reset produced a partial/garbage UART response");
            errors = errors + 1;
        end
        
        rst = 1'b0;
        repeat (3) @(posedge clk);

        baseline_response = response_count;
        send_image();
        wait (led[7] === 1'b1);
        wait_for_response(baseline_response, "post-reset inference");

        if (errors == 0)
            $display("ALL MNIST TOP TESTS PASSED");
        else
            $display("MNIST TOP TESTS FAILED: %0d error(s)", errors);
        
        $finish;
    end

    // Global Watchdog
    initial begin
        #1_000_000_000;
        $display("FATAL: GLOBAL WATCHDOG TIMEOUT");
        $finish;
    end

endmodule
