`timescale 1ns/1ps

module tb_weight_mem;

    localparam integer DEPTH = 25408;

    reg clk;
    reg [14:0] addr;
    wire signed [7:0] data_out;

    // Independent reference array loaded from the same parameter
    // file. It lets the testbench check DUT address selection and
    // synchronous read timing. It does NOT independently validate
    // that data/weights/weights.mem contains the correct trained parameters.
    reg signed [7:0] reference_mem [0:DEPTH-1];

    integer i;
    integer errors;
    integer negative_count;
    integer zero_count;
    integer positive_count;

    // Device under test
    weight_mem dut (
        .clk      (clk),
        .addr     (addr),
        .data_out (data_out)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // Read an address and compare the synchronous DUT result with
    // the corresponding entry loaded by the testbench.
    task check_address;
        input [14:0] test_addr;
        begin
            @(negedge clk);
            addr = test_addr;

            @(posedge clk);
            #1;

            if ((^reference_mem[test_addr]) === 1'bx) begin
                errors = errors + 1;
                if (errors <= 10)
                    $display("FAIL: reference entry at address %0d is X/Z",
                             test_addr);
            end
            else if (data_out !== reference_mem[test_addr]) begin
                errors = errors + 1;
                if (errors <= 10) begin
                    $display("FAIL: address=%0d expected=%0d (0x%02h) actual=%0d (0x%02h)",
                             test_addr,
                             reference_mem[test_addr],
                             reference_mem[test_addr],
                             data_out,
                             data_out);
                end
            end
        end
    endtask

    initial begin
        clk = 1'b0;
        addr = 15'd0;
        errors = 0;
        negative_count = 0;
        zero_count = 0;
        positive_count = 0;

        $display("");
        $display("========================================");
        $display("       WEIGHT MEMORY TESTBENCH");
        $display("========================================");
        $display("Expected memory depth: %0d entries", DEPTH);
        $display("Required file: data/weights/weights.mem");

        // The DUT also runs $readmemh("data/weights/weights.mem", mem).
        // The file must be available in the simulator's working
        // directory or at the path configured for the simulation.
        $readmemh("data/weights/weights.mem", reference_mem);

        // Allow the initial memory-loading operations to complete.
        #1;

        // Fail early if the reference file is absent, malformed,
        // or has fewer than DEPTH initialized entries.
        for (i = 0; i < DEPTH; i = i + 1) begin
            if ((^reference_mem[i]) === 1'bx) begin
                $display("");
                $display("FAIL: data/weights/weights.mem has an unknown/uninitialized entry.");
                $display("First detected address: %0d", i);
                $display("Check the file path and ensure it contains %0d valid entries.",
                         DEPTH);
                $finish;
            end

            if (reference_mem[i] < 0)
                negative_count = negative_count + 1;
            else if (reference_mem[i] == 0)
                zero_count = zero_count + 1;
            else
                positive_count = positive_count + 1;
        end

        $display("PASS: All %0d reference entries contain known 8-bit values.",
                 DEPTH);
        $display("Signed-data distribution: negative=%0d zero=%0d positive=%0d",
                 negative_count, zero_count, positive_count);

        // Test first, last, and layer-boundary addresses.
        // W1 occupies addresses 0 through 25087.
        // W2 begins at 25088 and ends at 25407.
        $display("");
        $display("Checking memory boundaries and layer boundary...");
        check_address(15'd0);
        check_address(15'd1);
        check_address(15'd25087);
        check_address(15'd25088);
        check_address(15'd25406);
        check_address(15'd25407);

        // Exhaustively check every legal address in sequence.
        // 25,408 synchronous reads are practical in simulation.
        $display("");
        $display("Checking all %0d addresses sequentially...", DEPTH);

        for (i = 0; i < DEPTH; i = i + 1)
            check_address(i);

        // Check a few nonsequential accesses to ensure address
        // changes are followed correctly.
        $display("");
        $display("Checking nonsequential address accesses...");
        check_address(15'd12345);
        check_address(15'd25088);
        check_address(15'd17);
        check_address(15'd25407);
        check_address(15'd0);

        $display("");
        $display("========================================");
        $display("Total comparison errors: %0d", errors);

        if (errors == 0)
            $display("PASS: ALL WEIGHT MEMORY TESTS PASSED");
        else
            $display("FAIL: WEIGHT MEMORY VERIFICATION FAILED");

        $display("========================================");
        $finish;
    end

    initial begin
        #10000000;
        $display("FAIL: Weight memory testbench timeout");
        $finish;
    end

endmodule
