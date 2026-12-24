`timescale 1ns/1ps

module tb_image_mem;

    localparam DEPTH = 784;
    localparam CLK_PERIOD_NS = 10;

    reg clk;
    reg we;
    reg [9:0] addr_w;
    reg [9:0] addr_r;
    reg signed [7:0] data_in;
    wire signed [7:0] data_out;

    reg signed [7:0] expected_mem [0:DEPTH-1];

    integer i;
    integer errors;
    integer checks;
    reg signed [7:0] saved_value;

    image_mem dut (
        .clk(clk),
        .we(we),
        .addr_w(addr_w),
        .addr_r(addr_r),
        .data_in(data_in),
        .data_out(data_out)
    );

    initial clk = 1'b0;
    always #(CLK_PERIOD_NS/2) clk = ~clk;

    task write_entry;
        input integer target_addr;
        input integer value;
        begin
            @(negedge clk);
            we = 1'b1;
            addr_w = target_addr[9:0];
            addr_r = 10'd0;
            data_in = value;
            expected_mem[target_addr] = value;

            @(posedge clk);
            #1;

            @(negedge clk);
            we = 1'b0;
        end
    endtask

    task read_and_check;
        input integer target_addr;
        begin
            @(negedge clk);
            we = 1'b0;
            addr_r = target_addr[9:0];

            @(posedge clk);
            #1;
            checks = checks + 1;

            if (data_out !== expected_mem[target_addr]) begin
                $display("FAIL image_mem address %0d: expected 0x%02h (%0d), got 0x%02h (%0d)",
                         target_addr, expected_mem[target_addr], expected_mem[target_addr],
                         data_out, data_out);
                errors = errors + 1;
            end else begin
                $display("PASS image_mem address %0d: data_out=0x%02h (%0d)",
                         target_addr, data_out, data_out);
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        we = 1'b0;
        addr_w = 10'd0;
        addr_r = 10'd0;
        data_in = 8'sd0;
        errors = 0;
        checks = 0;

        $display("==============================================");
        $display("IMAGE MEMORY TESTBENCH STARTED");
        $display("Depth=784, signed data width=8 bits");
        $display("Note: image_mem RTL calls $readmemh(\"data/input-vectors/image_0.mem\", mem).");
        $display("Keep data/input-vectors/image_0.mem available in the simulator working directory.");
        $display("This test overwrites all 784 entries with a deterministic pattern.");
        $display("==============================================");

        // Write a reproducible pattern to every legal image address.
        // Assigning to the signed 8-bit memory intentionally exercises
        // both positive and negative stored values after truncation.
        for (i = 0; i < DEPTH; i = i + 1)
            write_entry(i, (i * 37) + 13);

        // Read every location back, including addresses 0 and 783.
        for (i = 0; i < DEPTH; i = i + 1)
            read_and_check(i);

        // Verify write enable is honored. Attempt to overwrite address 783
        // with write enable low; then read it twice to detect any change.
        saved_value = expected_mem[783];

        @(negedge clk);
        we = 1'b0;
        addr_w = 10'd783;
        addr_r = 10'd783;
        data_in = 8'sd99;
        @(posedge clk);
        #1;
        checks = checks + 1;

        if (data_out !== saved_value) begin
            $display("FAIL image_mem: unexpected value at address 783 with write enable low.");
            errors = errors + 1;
        end else begin
            $display("PASS image_mem: write enable low preserves address 783.");
        end

        read_and_check(783);
        read_and_check(0);

        $display("");
        if (errors == 0)
            $display("ALL IMAGE MEMORY TESTS PASSED (%0d checks)", checks);
        else
            $display("IMAGE MEMORY TESTS FAILED: %0d error(s) in %0d checks", errors, checks);
        $finish;
    end

    initial begin
        #100000000;
        $display("ERROR: image_mem testbench timeout");
        $finish;
    end

endmodule
