`timescale 1ns/1ps

module tb_hidden_mem;

    localparam DEPTH = 32;
    localparam CLK_PERIOD_NS = 10;

    reg clk;
    reg we;
    reg [4:0] addr_w;
    reg [4:0] addr_r;
    reg signed [7:0] data_in;
    wire signed [7:0] data_out;

    reg signed [7:0] expected_mem [0:DEPTH-1];

    integer i;
    integer errors;
    integer checks;
    reg signed [7:0] saved_value;

    hidden_mem dut (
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
            addr_w = target_addr[4:0];
            addr_r = 5'd0;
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
            addr_r = target_addr[4:0];

            @(posedge clk);
            #1;
            checks = checks + 1;

            if (data_out !== expected_mem[target_addr]) begin
                $display("FAIL hidden_mem address %0d: expected 0x%02h (%0d), got 0x%02h (%0d)",
                         target_addr, expected_mem[target_addr], expected_mem[target_addr],
                         data_out, data_out);
                errors = errors + 1;
            end else begin
                $display("PASS hidden_mem address %0d: data_out=0x%02h (%0d)",
                         target_addr, data_out, data_out);
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        we = 1'b0;
        addr_w = 5'd0;
        addr_r = 5'd0;
        data_in = 8'sd0;
        errors = 0;
        checks = 0;

        $display("==============================================");
        $display("HIDDEN MEMORY TESTBENCH STARTED");
        $display("Depth=32, signed data width=8 bits");
        $display("==============================================");

        // Write distinct signed values to every address.
        for (i = 0; i < DEPTH; i = i + 1)
            write_entry(i, (i * 37) + 13);

        // Read all 32 entries, including address 0 and address 31.
        for (i = 0; i < DEPTH; i = i + 1)
            read_and_check(i);

        // Confirm write-enable low prevents a write.
        saved_value = expected_mem[5];
        @(negedge clk);
        we = 1'b0;
        addr_w = 5'd5;
        addr_r = 5'd5;
        data_in = 8'sd99;
        @(posedge clk);
        #1;
        checks = checks + 1;
        if (data_out !== saved_value) begin
            $display("FAIL hidden_mem: read value changed with write enable low.");
            errors = errors + 1;
        end else begin
            $display("PASS hidden_mem: write enable low preserves stored value.");
        end

        // Read the same location again to ensure the attempted write
        // did not modify the stored value.
        read_and_check(5);

        // Overwrite one location with a negative value and verify it.
        write_entry(31, -128);
        expected_mem[31] = -128;
        read_and_check(31);

        $display("");
        if (errors == 0)
            $display("ALL HIDDEN MEMORY TESTS PASSED (%0d checks)", checks);
        else
            $display("HIDDEN MEMORY TESTS FAILED: %0d error(s) in %0d checks", errors, checks);
        $finish;
    end

    initial begin
        #100000;
        $display("ERROR: hidden_mem testbench timeout");
        $finish;
    end

endmodule
