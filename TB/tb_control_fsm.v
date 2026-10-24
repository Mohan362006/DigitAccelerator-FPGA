`timescale 1ns / 1ps

module tb_control_fsm;

    reg clk;
    reg rst;
    reg start;

    wire mac_enable;
    wire mac_clear;
    wire hidden_we;
    wire l2_store;
    wire done;
    wire layer_sel;
    wire [9:0]  pixel_addr;
    wire [14:0] weight_addr;
    wire [5:0]  neuron_idx;
    wire [4:0]  hidden_addr_w;
    wire [4:0]  hidden_addr_r;

    control_fsm uut (
        .clk(clk), .rst(rst), .start(start),
        .mac_enable(mac_enable), .mac_clear(mac_clear), .hidden_we(hidden_we),
        .l2_store(l2_store), .done(done), .layer_sel(layer_sel),
        .pixel_addr(pixel_addr), .weight_addr(weight_addr), .neuron_idx(neuron_idx),
        .hidden_addr_w(hidden_addr_w), .hidden_addr_r(hidden_addr_r)
    );

    localparam [2:0] IDLE       = 3'd0;
    localparam [2:0] L1_COMPUTE = 3'd1;
    localparam [2:0] L1_STORE   = 3'd2;
    localparam [2:0] L2_COMPUTE = 3'd3;
    localparam [2:0] L2_STORE   = 3'd4;
    localparam [2:0] FINISH     = 3'd5;

    localparam integer EXPECT_MAC   = (784 * 32) + (32 * 10); // 25408
    localparam integer EXPECT_CLEAR = 32 + 10;                // 42

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    integer errors = 0;
    integer count_mac_enable = 0;
    integer count_mac_clear  = 0;
    integer count_hidden_we  = 0;
    integer count_l2_store   = 0;
    integer count_done       = 0;
    integer l1_enable_count  = 0;
    integer l2_enable_count  = 0;
    reg count_golden_run = 1'b0;

    reg check_signals = 1'b0;
    reg have_previous_sample = 1'b0;
    reg [2:0] prev_state = IDLE;
    reg [9:0] prev_pixel_addr = 10'd0;
    reg [4:0] prev_hidden_addr = 5'd0;
    reg [5:0] prev_neuron_idx = 6'd0;
    reg prev_compute_wait = 1'b0;
    reg prev_done = 1'b0;

    task fail;
        input [8*180-1:0] message;
        begin
            $display("FAIL @ %0t: %0s", $time, message);
            errors = errors + 1;
        end
    endtask

    always @(negedge clk) begin
        if (check_signals && !rst) begin
            if (count_golden_run) begin
                if (mac_enable) count_mac_enable = count_mac_enable + 1;
                if (mac_clear)  count_mac_clear  = count_mac_clear + 1;
                if (hidden_we)  count_hidden_we  = count_hidden_we + 1;
                if (l2_store)   count_l2_store   = count_l2_store + 1;
                if (done)       count_done       = count_done + 1;
            end

            if (hidden_we && l2_store) fail("hidden_we and l2_store asserted simultaneously");
            if (hidden_we && hidden_addr_w !== neuron_idx[4:0]) fail("hidden_addr_w mismatch during write");
            if (done && prev_done) fail("done remained high for multiple cycles");

            if ((uut.state == IDLE || uut.state == L1_STORE || uut.state == L2_STORE || uut.state == FINISH) 
                && mac_enable !== 1'b0) begin
                fail("mac_enable asserted outside compute states");
            end

            if (uut.state == IDLE && layer_sel !== 1'b0) begin
                fail("layer_sel not cleared in IDLE");
            end

            if (uut.state == L1_COMPUTE) begin
                if (pixel_addr > 10'd783) fail("L1 pixel_addr exceeded 783");
                if (weight_addr !== ((neuron_idx * 15'd784) + pixel_addr)) fail("L1 weight_addr mismatch");

                if (pixel_addr == 0 && !uut.compute_wait) begin
                    if (mac_enable !== 1'b0) fail("L1 MAC enabled during priming cycle");
                end else begin
                    if (mac_enable !== 1'b1) fail("L1 MAC unexpectedly disabled");
                    if (count_golden_run) l1_enable_count = l1_enable_count + 1;
                end

                if (uut.compute_wait) begin
                    if (pixel_addr != 10'd783) fail("L1 compute_wait asserted away from 783");
                    if (prev_compute_wait) fail("L1 compute_wait lasted more than one cycle");
                end
            end

            if (uut.state == L2_COMPUTE) begin
                if (hidden_addr_r > 5'd31) fail("L2 hidden_addr_r exceeded 31");
                if (weight_addr !== (15'd25088 + (neuron_idx * 15'd32) + hidden_addr_r)) fail("L2 weight_addr mismatch");

                if (hidden_addr_r == 0 && !uut.compute_wait) begin
                    if (mac_enable !== 1'b0) fail("L2 MAC enabled during priming cycle");
                end else begin
                    if (mac_enable !== 1'b1) fail("L2 MAC unexpectedly disabled");
                    if (count_golden_run) l2_enable_count = l2_enable_count + 1;
                end

                if (uut.compute_wait) begin
                    if (hidden_addr_r != 5'd31) fail("L2 compute_wait asserted away from 31");
                    if (prev_compute_wait) fail("L2 compute_wait lasted more than one cycle");
                end
            end

            if (have_previous_sample) begin
                if (prev_state == L1_COMPUTE && uut.state == L1_COMPUTE && !prev_compute_wait) begin
                    if (prev_pixel_addr < 10'd783) begin
                        if (pixel_addr !== (prev_pixel_addr + 10'd1)) fail("L1 pixel_addr did not increment by 1");
                    end else if (prev_pixel_addr == 10'd783) begin
                        if (uut.compute_wait !== 1'b1) fail("L1 did not enter compute_wait at 783");
                        if (pixel_addr !== 10'd783) fail("L1 pixel_addr changed entering wait");
                    end
                end

                if (prev_state == L2_COMPUTE && uut.state == L2_COMPUTE && !prev_compute_wait) begin
                    if (prev_hidden_addr < 5'd31) begin
                        if (hidden_addr_r !== (prev_hidden_addr + 5'd1)) fail("L2 hidden_addr_r did not increment by 1");
                    end else if (prev_hidden_addr == 5'd31) begin
                        if (uut.compute_wait !== 1'b1) fail("L2 did not enter compute_wait at 31");
                        if (hidden_addr_r !== 5'd31) fail("L2 hidden_addr_r changed entering wait");
                    end
                end

                if (prev_state == L1_COMPUTE && prev_compute_wait) begin
                    if (uut.state != L1_STORE) fail("L1 did not enter L1_STORE after wait");
                    if (uut.compute_wait !== 1'b0) fail("L1 compute_wait not cleared after wait");
                end

                if (prev_state == L2_COMPUTE && prev_compute_wait) begin
                    if (uut.state != L2_STORE) fail("L2 did not enter L2_STORE after wait");
                    if (uut.compute_wait !== 1'b0) fail("L2 compute_wait not cleared after wait");
                end

                if (prev_state == L1_STORE && uut.state == L1_COMPUTE) begin
                    if (prev_neuron_idx >= 31 || neuron_idx !== (prev_neuron_idx + 6'd1)) fail("L1 neuron_idx did not advance");
                    if (pixel_addr !== 10'd0) fail("L1 pixel_addr not reset");
                end

                if (prev_state == L1_STORE && uut.state == L2_COMPUTE) begin
                    if (prev_neuron_idx != 31) fail("L2 handoff before L1 neuron 31");
                    if (neuron_idx !== 6'd0) fail("neuron_idx not reset at handoff");
                    if (hidden_addr_r !== 5'd0) fail("hidden_addr_r not reset at handoff");
                    if (layer_sel !== 1'b1) fail("layer_sel not asserted at handoff");
                end

                if (prev_state == L2_STORE && uut.state == L2_COMPUTE) begin
                    if (prev_neuron_idx >= 9 || neuron_idx !== (prev_neuron_idx + 6'd1)) fail("L2 neuron_idx did not advance");
                    if (hidden_addr_r !== 5'd0) fail("L2 hidden_addr_r not reset");
                end

                if (prev_state == L2_STORE && uut.state == FINISH) begin
                    if (prev_neuron_idx != 9) fail("FSM entered FINISH early");
                end
                if (prev_state == FINISH && uut.state != IDLE) fail("FSM did not return to IDLE");
            end

            if (uut.state == L1_STORE) begin
                if (neuron_idx > 31) fail("L1 store invalid neuron_idx");
                if (hidden_we !== 1'b1) fail("hidden_we not asserted in L1_STORE");
                if (mac_clear !== 1'b1) fail("mac_clear not asserted in L1_STORE");
            end

            if (uut.state == L2_STORE) begin
                if (neuron_idx > 9) fail("L2 store invalid neuron_idx");
                if (l2_store !== 1'b1) fail("l2_store not asserted in L2_STORE");
                if (mac_clear !== 1'b1) fail("mac_clear not asserted in L2_STORE");
            end

            if (uut.state == FINISH && done !== 1'b1) fail("done not asserted in FINISH");

            prev_state = uut.state;
            prev_pixel_addr = pixel_addr;
            prev_hidden_addr = hidden_addr_r;
            prev_neuron_idx = neuron_idx;
            prev_compute_wait = uut.compute_wait;
            prev_done = done;
            have_previous_sample = 1'b1;
        end else begin
            have_previous_sample = 1'b0;
            prev_done = 1'b0;
            prev_compute_wait = 1'b0;
        end
    end

    initial begin
        #5000000;
        $display("FAIL: Global watchdog timeout");
        $fatal(1, "FSM timeout");
    end

    task apply_reset;
        begin
            @(negedge clk);
            rst = 1'b1; start = 1'b0;
            check_signals = 1'b0; count_golden_run = 1'b0;
            repeat (2) @(negedge clk);
            rst = 1'b0;
            repeat (1) @(negedge clk);
            have_previous_sample = 1'b0;
        end
    endtask

    task pulse_start;
        begin
            @(negedge clk); start = 1'b1;
            @(negedge clk); start = 1'b0;
        end
    endtask

    initial begin
        rst = 1'b1; start = 1'b0;

        $display("\n=== PHASE 1: Golden full inference run ===");
        repeat (3) @(negedge clk);
        rst = 1'b0; repeat (1) @(negedge clk);

        check_signals = 1'b1; count_golden_run = 1'b1;
        pulse_start();

        wait (done === 1'b1);
        repeat (3) @(negedge clk);
        count_golden_run = 1'b0; check_signals = 1'b0;

        if (l1_enable_count == 32*784) $display("PASS: L1 MAC-enable = %0d", l1_enable_count);
        else begin $display("FAIL: L1 MAC-enable = %0d", l1_enable_count); errors = errors + 1; end

        if (l2_enable_count == 10*32) $display("PASS: L2 MAC-enable = %0d", l2_enable_count);
        else begin $display("FAIL: L2 MAC-enable = %0d", l2_enable_count); errors = errors + 1; end

        if (count_mac_enable == EXPECT_MAC) $display("PASS: Total MAC-enable = %0d", count_mac_enable);
        else begin $display("FAIL: Total MAC-enable = %0d", count_mac_enable); errors = errors + 1; end

        if (count_mac_clear == EXPECT_CLEAR) $display("PASS: mac_clear = %0d", count_mac_clear);
        else begin $display("FAIL: mac_clear = %0d", count_mac_clear); errors = errors + 1; end

        if (count_hidden_we == 32) $display("PASS: hidden_we = %0d", count_hidden_we);
        else begin $display("FAIL: hidden_we = %0d", count_hidden_we); errors = errors + 1; end

        if (count_l2_store == 10) $display("PASS: l2_store = %0d", count_l2_store);
        else begin $display("FAIL: l2_store = %0d", count_l2_store); errors = errors + 1; end

        if (count_done == 1) $display("PASS: done asserted once");
        else begin $display("FAIL: done count = %0d", count_done); errors = errors + 1; end

        $display("\n=== PHASE 2: Spurious start while busy ===");
        apply_reset();
        check_signals = 1'b1;
        pulse_start();
        wait (uut.state == L1_COMPUTE);
        while (pixel_addr < 10'd100) @(negedge clk);
        pulse_start();
        repeat (5) @(negedge clk);
        if (uut.state == L1_COMPUTE && pixel_addr > 10'd100) $display("PASS: FSM ignored start while busy.");
        else begin $display("FAIL: FSM did not continue after spurious start."); errors = errors + 1; end

        $display("\n=== PHASE 3: Mid-computation reset ===");
        apply_reset();
        check_signals = 1'b1;
        pulse_start();
        wait (uut.state == L1_COMPUTE);
        while (pixel_addr < 10'd500) @(negedge clk);
        @(negedge clk); rst = 1'b1; start = 1'b0; check_signals = 1'b0;
        repeat (2) @(negedge clk); rst = 1'b0;
        repeat (2) @(negedge clk);
        
        // Explicit internal state and counter checks on reset
        if (uut.state == IDLE && mac_enable == 0 && pixel_addr == 0 && 
            uut.compute_wait == 0 && neuron_idx == 0 && hidden_addr_r == 0) 
            $display("PASS: FSM aborted and all internal registers cleared.");
        else begin $display("FAIL: FSM did not cleanly return to IDLE after reset."); errors = errors + 1; end

        if (hidden_we !== 0 || l2_store !== 0 || done !== 0 || mac_clear !== 0 || layer_sel !== 0) begin
            $display("FAIL: Control outputs not cleared after reset.");
            errors = errors + 1;
        end else begin
            $display("PASS: All control outputs cleared after reset.");
        end

        $display("\n==============================================");
        if (errors == 0) $display("ALL CONTROL_FSM TESTS PASSED");
        else $display("CONTROL_FSM TESTS FAILED: %0d error(s)", errors);
        $display("==============================================");
        $finish;
    end

endmodule
