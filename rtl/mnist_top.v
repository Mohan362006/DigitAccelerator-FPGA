 `timescale 1ns/1ps

module mnist_top (
    input  wire       clk,          // Physical 100 MHz from board
    input  wire       rst,          // Physical Reset button
    input  wire       uart_rx_pin,
    output wire       uart_tx_pin,
    output wire [6:0] seg,
    output wire [3:0] an,
    output wire [7:0] led
);

    // --- Pure Verilog Clock Divider (100 MHz -> 50 MHz) ---
    reg clk_50_reg = 0;
    always @(posedge clk) begin
        clk_50_reg <= ~clk_50_reg;
    end
    wire clk_50 = clk_50_reg;
    
    // We no longer need the MMCM lock signal, just pass reset through
    wire rst_50 = rst;

    // --- UART Signals ---
    wire [7:0] rx_data;
    wire       rx_valid;
    wire       tx_busy;
    reg [9:0]  byte_count;
    wire       image_write;
    wire       start;

    // --- FSM Signals ---
    reg fsm_busy; 
    wire       mac_enable, mac_clear, hidden_we, l2_store, done, layer_sel;
    wire [9:0]  pixel_addr;
    wire [14:0] weight_addr;
    wire [5:0]  neuron_idx;
    wire [4:0]  hidden_addr_w, hidden_addr_r;

    // --- Memory Outputs ---
    wire signed [7:0] image_data, weight_data, bias_data, hidden_data;
    
    // --- Math Signals ---
    wire signed [7:0] mac_pixel_in;
    wire signed [19:0] mac_result, l1_acc, l2_acc, l1_relu;
    wire signed [7:0] hidden_data_in;

    reg signed [19:0] logits [0:9];
    wire [199:0] logits_bus;
    wire [3:0] predicted_digit;

    // --- Cycle Counter Signals ---
    wire [31:0] cycle_count;

    // --- TX FSM Signals ---
    reg [2:0] tx_state;
    reg [1:0] tx_count;
    reg [7:0] tx_byte;
    reg       tx_start_reg;
    wire      tx_start = tx_start_reg;
    wire [7:0] tx_data = tx_byte;
    integer   j;

    localparam [2:0] TX_IDLE=3'd0, TX_START=3'd1, TX_BUSY=3'd2, TX_WAIT=3'd3;

    // Busy flag protects image_mem (Runs on clk_50)
    always @(posedge clk_50) begin
        if (rst_50) fsm_busy <= 1'b0;
        else if (start) fsm_busy <= 1'b1;
        else if (done) fsm_busy <= 1'b0;
    end

    assign start = rx_valid && (byte_count == 10'd783) && !fsm_busy;
    assign image_write = rx_valid && (byte_count < 10'd784) && !fsm_busy;

    always @(posedge clk_50) begin
        if (rst_50) byte_count <= 10'd0;
        else if (rx_valid && !fsm_busy) begin
            if (byte_count == 10'd783) byte_count <= 10'd0;
            else byte_count <= byte_count + 10'd1;
        end
    end

    // --- Instantiations (ALL RUN ON clk_50) ---
    uart_rx #(
        .CLK_PER_BIT(434)
    ) u_uart_rx (
        .clk(clk_50), .rst(rst_50), .rx_line(uart_rx_pin), 
        .rx_data(rx_data), .rx_valid(rx_valid)
    );
    
    uart_tx #(
        .CLK_PER_BIT(434)
    ) u_uart_tx (
        .clk(clk_50), .rst(rst_50), .tx_start(tx_start), .tx_data(tx_data), 
        .tx_line(uart_tx_pin), .tx_busy(tx_busy)
    );

    control_fsm u_control_fsm (
        .clk(clk_50), .rst(rst_50), .start(start),
        .mac_enable(mac_enable), .mac_clear(mac_clear), .hidden_we(hidden_we),
        .l2_store(l2_store), .done(done), .layer_sel(layer_sel),
        .pixel_addr(pixel_addr), .weight_addr(weight_addr), .neuron_idx(neuron_idx),
        .hidden_addr_w(hidden_addr_w), .hidden_addr_r(hidden_addr_r)
    );

    cycle_counter u_cycle_counter (
        .clk(clk_50), .rst(rst_50), 
        .start_count(start), 
        .stop_count(done), 
        .cycle_count(cycle_count)
    );

    image_mem u_image_mem (
        .clk(clk_50), .we(image_write), .addr_w(byte_count), .addr_r(pixel_addr), 
        .data_in(rx_data), .data_out(image_data)
    );
    
    weight_mem u_weight_mem (
        .clk(clk_50), .addr(weight_addr), .data_out(weight_data)
    );

    wire [5:0] bias_addr = layer_sel ? (neuron_idx + 6'd32) : neuron_idx;
    bias_mem u_bias_mem (
        .clk(clk_50), .addr(bias_addr), .data_out(bias_data)
    );

    hidden_mem u_hidden_mem (
        .clk(clk_50), .we(hidden_we), .addr_w(hidden_addr_w), .addr_r(hidden_addr_r), 
        .data_in(hidden_data_in), .data_out(hidden_data)
    );

    assign mac_pixel_in = layer_sel ? hidden_data : image_data;
    
    mac_unit u_mac_unit (
        .clk(clk_50), .rst(rst_50), .clear(mac_clear), .enable(mac_enable), 
        .pixel_val(mac_pixel_in), .weight_val(weight_data), .result(mac_result)
    );

    // Layer 1 Bias + ReLU + Rescale
    assign l1_acc = mac_result + ($signed(bias_data) * 20'sd128);
    assign l1_relu = (l1_acc < 20'sd0) ? 20'sd0 : l1_acc;
    wire signed [19:0] hidden_shifted = l1_relu >>> 12;
    assign hidden_data_in = (hidden_shifted > 20'sd127) ? 8'sd127 : hidden_shifted[7:0];

    // Layer 2 Bias
    assign l2_acc = mac_result + ($signed(bias_data) * 20'sd4);

    always @(posedge clk_50) begin
        if (rst_50) begin
            for (j = 0; j < 10; j = j + 1) logits[j] <= 20'sd0;
        end else if (l2_store) begin
            logits[neuron_idx[3:0]] <= l2_acc;
        end
    end

    genvar i;
    generate
        for (i = 0; i < 10; i = i + 1) begin : gen_logits_bus
            assign logits_bus[(i * 20) +: 20] = logits[i];
        end
    endgenerate

    argmax u_argmax (
        .data_in(logits_bus), .index_out(predicted_digit)
    );
    
    seven_seg_driver #(
        .CLK_FREQ(50_000_000),
        .REFRESH_RATE(1000)
    ) u_seven_seg_driver (
        .clk(clk_50), .rst(rst_50), .digit_in(predicted_digit), .seg(seg), .an(an)
    );

    // Debug LEDs: [3:0] digit, [7] busy, [6] done
    assign led = {fsm_busy, done, 2'b00, predicted_digit};

    // --- UART TX FSM ---
    always @(posedge clk_50) begin
        if (rst_50) begin
            tx_state <= TX_IDLE; tx_count <= 2'd0; tx_byte <= 8'h00; tx_start_reg <= 1'b0;
        end else begin
            tx_start_reg <= 1'b0;
            case (tx_state)
                TX_IDLE: if (done) begin
                    tx_byte <= {4'd0, predicted_digit}; 
                    tx_count <= 2'd0; 
                    tx_state <= TX_START;
                end
                TX_START: begin tx_start_reg <= 1'b1; tx_state <= TX_BUSY; end
                TX_BUSY: if (tx_busy) tx_state <= TX_WAIT;
                TX_WAIT: if (!tx_busy) begin
                    if (tx_count == 2'd0) begin 
                        tx_count <= 2'd1; 
                        tx_byte <= cycle_count[15:8]; // Send High Byte
                        tx_state <= TX_START; 
                    end else if (tx_count == 2'd1) begin 
                        tx_count <= 2'd2; 
                        tx_byte <= cycle_count[7:0];  // Send Low Byte
                        tx_state <= TX_START; 
                    end else begin
                        tx_state <= TX_IDLE;
                    end
                end
            endcase
        end
    end
endmodule

 