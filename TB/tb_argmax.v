`timescale 1ns/1ps

module tb_argmax;

    parameter NUM_INPUTS = 10;
    parameter DATA_WIDTH = 20;

    reg  [NUM_INPUTS*DATA_WIDTH-1:0] data_in;
    wire [3:0] index_out;

    reg signed [DATA_WIDTH-1:0] values [0:NUM_INPUTS-1];

    integer i;
    integer j;
    integer errors;
    integer test_id;

    argmax #(
        .NUM_INPUTS(NUM_INPUTS),
        .DATA_WIDTH(DATA_WIDTH)
    ) dut (
        .data_in(data_in),
        .index_out(index_out)
    );

    task pack_and_check;
        input integer expected_index;
        input integer case_number;
        integer k;
        begin
            for (k = 0; k < NUM_INPUTS; k = k + 1)
                data_in[k*DATA_WIDTH +: DATA_WIDTH] = values[k];

            #1;

            if (index_out !== expected_index[3:0]) begin
                $display("FAIL argmax case %0d: expected index %0d, got %0d",
                         case_number, expected_index, index_out);
                errors = errors + 1;
            end else begin
                $display("PASS argmax case %0d: index_out = %0d",
                         case_number, index_out);
            end
        end
    endtask

    initial begin
        data_in = {NUM_INPUTS*DATA_WIDTH{1'b0}};
        errors = 0;
        test_id = 0;

        $display("==============================================");
        $display("ARGMAX TESTBENCH STARTED");
        $display("NUM_INPUTS=%0d, DATA_WIDTH=%0d", NUM_INPUTS, DATA_WIDTH);
        $display("==============================================");

        // Test 1-10: every possible index is the unique maximum.
        for (i = 0; i < NUM_INPUTS; i = i + 1) begin
            for (j = 0; j < NUM_INPUTS; j = j + 1)
                values[j] = (j * 13) - 60;
            values[i] = 20000 + i;
            test_id = test_id + 1;
            pack_and_check(i, test_id);
        end

        // Test 11: all values are negative, with index 6 highest.
        for (i = 0; i < NUM_INPUTS; i = i + 1)
            values[i] = -200 - i;
        values[6] = -10;
        test_id = test_id + 1;
        pack_and_check(6, test_id);

        // Test 12: equal maximum at indexes 2 and 7.
        // The RTL uses '>' rather than '>='; the first maximum wins.
        for (i = 0; i < NUM_INPUTS; i = i + 1)
            values[i] = -50;
        values[2] = 100;
        values[7] = 100;
        test_id = test_id + 1;
        pack_and_check(2, test_id);

        // Test 13: all values equal; index 0 should win.
        for (i = 0; i < NUM_INPUTS; i = i + 1)
            values[i] = 17;
        test_id = test_id + 1;
        pack_and_check(0, test_id);

        // Test 14: signed minimum and maximum values.
        for (i = 0; i < NUM_INPUTS; i = i + 1)
            values[i] = -(1 << (DATA_WIDTH-1));
        values[NUM_INPUTS-1] = (1 << (DATA_WIDTH-1)) - 1;
        test_id = test_id + 1;
        pack_and_check(NUM_INPUTS-1, test_id);

        // Test 15: a negative tie, first matching index wins.
        for (i = 0; i < NUM_INPUTS; i = i + 1)
            values[i] = -100;
        values[0] = -5;
        values[9] = -5;
        test_id = test_id + 1;
        pack_and_check(0, test_id);

        $display("");
        if (errors == 0)
            $display("ALL ARGMAX TESTS PASSED (%0d cases)", test_id);
        else
            $display("ARGMAX TESTS FAILED: %0d error(s) in %0d cases", errors, test_id);
        $finish;
    end

    initial begin
        #1000;
        $display("ERROR: argmax testbench timeout");
        $finish;
    end

endmodule
