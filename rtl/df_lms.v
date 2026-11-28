module df_lms #(
    parameter MU_SHIFT          = 19,      // Shift amount in NON fixed-point case

    parameter WEIGHT_W          = 16,
    parameter WEIGHT_FRAC_W     = 14       // Weight representation: fixed-point Q2.14
)(
    input  wire        clk,
    input  wire        rst_n,

    input  wire        kernel_valid,
    input  wire        frame_done,

    input  wire [7:0]  k1, k2, k3, k4, k5, k6, k7, k8, k9,
    input  wire [7:0]  desired_aligned,

    output reg         filter_done,
    output reg  [7:0]  pixel_out
);

    // ============================================================
    // WIDTH PARAMETERS
    // Sum of 9 products, each product is 25-bit needs:
    //     25 + ceil(num_of_bit(9)) = 25 + 4 = 29
    // ============================================================

    localparam SHIFT_AMOUNT = MU_SHIFT - WEIGHT_FRAC_W;                 // 5 = 19 - 14

    // Range of weights
    localparam signed [WEIGHT_W-1:0] WEIGHT_MAX = {1'b0, {(WEIGHT_W-1){1'b1}}};
    localparam signed [WEIGHT_W-1:0] WEIGHT_MIN = {1'b1, {(WEIGHT_W-1){1'b0}}};

    // 9-bit k * 16-bit w = 25-bit signed mult. result
    localparam MULT_W = 9 + WEIGHT_W;                                   // 25 bits

    // ceil(log2(NUM_TAPS)) extra bits for accumulation
    localparam ACC_EXTRA_W = 4;                                         // 4 bits for 9 taps
 
    // 25-bit product + 4-bit accumulation growth = 29 bits
    localparam Y_ACC_W = MULT_W + ACC_EXTRA_W;                          // 29 bits

    // Size of num after convert Fixed-Point -> Integer
    localparam Y_INT_W = Y_ACC_W - WEIGHT_FRAC_W;                       // 15 bits

    // Size of error = desired_aligned - y_int
    // One extra bit is kept for subtraction
    localparam ERROR_W = Y_INT_W + 1;                                   // 16 bits

    // Size of dw_temp = error * signed_k
    localparam DW_TEMP_W = ERROR_W + 9;                                 // 25 bits

    // Size of dw = dw_temp >>> SHIFT_AMOUNT
    localparam DW_W = DW_TEMP_W - SHIFT_AMOUNT;                         // 20 bits

    // Size of w_temp = dw + w
    localparam W_TEMP_W = ((DW_W > WEIGHT_W) ? DW_W : WEIGHT_W) + 1;    // 21 bits

    // Fixed-point representation of real number 1.0
    localparam signed [WEIGHT_W-1:0] WEIGHT_ONE =
        {{(WEIGHT_W-1){1'b0}}, 1'b1} <<< WEIGHT_FRAC_W;                 // 16'd1 * 2^14 


    // ============================================================
    // INTERNAL SIGNALS
    // ============================================================

    // filter weights
    reg signed [WEIGHT_W-1:0] w1, w2, w3, w4, w5;
    reg signed [WEIGHT_W-1:0] w6, w7, w8, w9;

    reg signed [WEIGHT_W-1:0] w1_next, w2_next, w3_next, w4_next, w5_next;
    reg signed [WEIGHT_W-1:0] w6_next, w7_next, w8_next, w9_next;

    // k (8-bit unsigned) * weight (16-bit signed Q2.14) -> need sign-extend k
    reg signed [8:0] signed_k1, signed_k2, signed_k3;
    reg signed [8:0] signed_k4, signed_k5, signed_k6;
    reg signed [8:0] signed_k7, signed_k8, signed_k9;

    // 9-bit k * 16-bit w = 25-bit signed mult. result
    reg signed [MULT_W-1:0] m1, m2, m3, m4, m5;
    reg signed [MULT_W-1:0] m6, m7, m8, m9;

    // y_acc: fixed-point output
    reg signed [Y_ACC_W-1:0] y_acc;

    // y_int: integer output
    reg signed [Y_INT_W-1:0] y_int;

    reg        [7:0]         y_out;
    reg signed [ERROR_W-1:0] error;

    // 16-bit error * 9-bit signed_k = 25-bit signed result
    reg signed [DW_TEMP_W-1:0] dw1_temp, dw2_temp, dw3_temp;
    reg signed [DW_TEMP_W-1:0] dw4_temp, dw5_temp, dw6_temp;
    reg signed [DW_TEMP_W-1:0] dw7_temp, dw8_temp, dw9_temp;

    // 25-bit dw_temp >>> 5 -> 20 bits delta weight
    reg signed [DW_W-1:0] dw1, dw2, dw3, dw4, dw5;
    reg signed [DW_W-1:0] dw6, dw7, dw8, dw9;

    // temporary updated weights before saturation
    reg signed [W_TEMP_W-1:0] w1_temp, w2_temp, w3_temp, w4_temp, w5_temp;
    reg signed [W_TEMP_W-1:0] w6_temp, w7_temp, w8_temp, w9_temp;


    // ============================================================
    // SEQUENTIAL CIRCUIT
    // ============================================================

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            filter_done <= 1'b0;
            pixel_out   <= 8'd0;

            w1 <= {WEIGHT_W{1'b0}};
            w2 <= {WEIGHT_W{1'b0}};
            w3 <= {WEIGHT_W{1'b0}};
            w4 <= {WEIGHT_W{1'b0}};
            w5 <= {WEIGHT_W{1'b0}};                 // 1 << 14 = 16384 in Q2.14
            w6 <= {WEIGHT_W{1'b0}};
            w7 <= {WEIGHT_W{1'b0}};
            w8 <= {WEIGHT_W{1'b0}};
            w9 <= {WEIGHT_W{1'b0}};

        end else begin
            if (kernel_valid) begin
                filter_done <= frame_done;
                pixel_out   <= y_out;
            end else begin
                filter_done <= 1'b0;
                pixel_out   <= 8'd0;
            end

            w1 <= w1_next;
            w2 <= w2_next;
            w3 <= w3_next;
            w4 <= w4_next;
            w5 <= w5_next;
            w6 <= w6_next;
            w7 <= w7_next;
            w8 <= w8_next;
            w9 <= w9_next;
        end
    end


    // ============================================================
    // CALCULATE OUTPUT
    // ============================================================

    always @(*) begin
        // Unsigned pixels [0,255] -> positive signed values [0,255]
        signed_k1 = {1'b0, k1};
        signed_k2 = {1'b0, k2};
        signed_k3 = {1'b0, k3};
        signed_k4 = {1'b0, k4};
        signed_k5 = {1'b0, k5};
        signed_k6 = {1'b0, k6};
        signed_k7 = {1'b0, k7};
        signed_k8 = {1'b0, k8};
        signed_k9 = {1'b0, k9};

        m1 = signed_k1 * w1;
        m2 = signed_k2 * w2;
        m3 = signed_k3 * w3;
        m4 = signed_k4 * w4;
        m5 = signed_k5 * w5;
        m6 = signed_k6 * w6;
        m7 = signed_k7 * w7;
        m8 = signed_k8 * w8;
        m9 = signed_k9 * w9;

        y_acc = m1 + m2 + m3 + m4 + m5
                  + m6 + m7 + m8 + m9;

        // Convert Q*.14 back to integer pixel domain (y_int = y_acc / 2^14)
        y_int = y_acc >>> WEIGHT_FRAC_W;

        // Saturate filter output to [0,255]
        if (y_int < 0)
            y_out = 8'd0;
        else if (y_int > 255)
            y_out = 8'hFF;
        else
            y_out = y_int[7:0];

        // 16-bit signed error, 8-bit unsigned desired_aligned, 15-bit signed y_int
        error = $signed({1'b0, desired_aligned}) - y_int;
    end


    // ============================================================
    // SATURATE WEIGHTS FUNCTION
    // ============================================================

    function signed [WEIGHT_W-1:0] saturate_weight;
        input signed [W_TEMP_W-1:0] weight_temp;
        begin
            if (weight_temp > WEIGHT_MAX)
                saturate_weight = WEIGHT_MAX;
            else if (weight_temp < WEIGHT_MIN)
                saturate_weight = WEIGHT_MIN;
            else
                saturate_weight = weight_temp[WEIGHT_W-1:0];
        end
    endfunction


    // ============================================================
    // UPDATE WEIGHTS
    // ============================================================

    always @(*) begin
        // Default values
        w1_next = w1;
        w2_next = w2;
        w3_next = w3;
        w4_next = w4;
        w5_next = w5;
        w6_next = w6;
        w7_next = w7;
        w8_next = w8;
        w9_next = w9;

        dw1_temp = {DW_TEMP_W{1'b0}};
        dw2_temp = {DW_TEMP_W{1'b0}};
        dw3_temp = {DW_TEMP_W{1'b0}};
        dw4_temp = {DW_TEMP_W{1'b0}};
        dw5_temp = {DW_TEMP_W{1'b0}};
        dw6_temp = {DW_TEMP_W{1'b0}};
        dw7_temp = {DW_TEMP_W{1'b0}};
        dw8_temp = {DW_TEMP_W{1'b0}};
        dw9_temp = {DW_TEMP_W{1'b0}};

        dw1 = {DW_W{1'b0}};
        dw2 = {DW_W{1'b0}};
        dw3 = {DW_W{1'b0}};
        dw4 = {DW_W{1'b0}};
        dw5 = {DW_W{1'b0}};
        dw6 = {DW_W{1'b0}};
        dw7 = {DW_W{1'b0}};
        dw8 = {DW_W{1'b0}};
        dw9 = {DW_W{1'b0}};

        w1_temp = {W_TEMP_W{1'b0}};
        w2_temp = {W_TEMP_W{1'b0}};
        w3_temp = {W_TEMP_W{1'b0}};
        w4_temp = {W_TEMP_W{1'b0}};
        w5_temp = {W_TEMP_W{1'b0}};
        w6_temp = {W_TEMP_W{1'b0}};
        w7_temp = {W_TEMP_W{1'b0}};
        w8_temp = {W_TEMP_W{1'b0}};
        w9_temp = {W_TEMP_W{1'b0}};

        // Calculate when kernel is valid
        if (kernel_valid) begin
            // 2^-19 * 2^14 = 2^-5
            // integer >>> 19 = Q2.14 >>> 5
            dw1_temp = error * signed_k1;
            dw2_temp = error * signed_k2;
            dw3_temp = error * signed_k3;
            dw4_temp = error * signed_k4;
            dw5_temp = error * signed_k5;
            dw6_temp = error * signed_k6;
            dw7_temp = error * signed_k7;
            dw8_temp = error * signed_k8;
            dw9_temp = error * signed_k9;

            dw1 = dw1_temp >>> SHIFT_AMOUNT;
            dw2 = dw2_temp >>> SHIFT_AMOUNT;
            dw3 = dw3_temp >>> SHIFT_AMOUNT;
            dw4 = dw4_temp >>> SHIFT_AMOUNT;
            dw5 = dw5_temp >>> SHIFT_AMOUNT;
            dw6 = dw6_temp >>> SHIFT_AMOUNT;
            dw7 = dw7_temp >>> SHIFT_AMOUNT;
            dw8 = dw8_temp >>> SHIFT_AMOUNT;
            dw9 = dw9_temp >>> SHIFT_AMOUNT;

            w1_temp = w1 + dw1;
            w2_temp = w2 + dw2;
            w3_temp = w3 + dw3;
            w4_temp = w4 + dw4;
            w5_temp = w5 + dw5;
            w6_temp = w6 + dw6;
            w7_temp = w7 + dw7;
            w8_temp = w8 + dw8;
            w9_temp = w9 + dw9;

            // Saturation to signed fixed-point range
            w1_next = saturate_weight(w1_temp);
            w2_next = saturate_weight(w2_temp);
            w3_next = saturate_weight(w3_temp);
            w4_next = saturate_weight(w4_temp);
            w5_next = saturate_weight(w5_temp);
            w6_next = saturate_weight(w6_temp);
            w7_next = saturate_weight(w7_temp);
            w8_next = saturate_weight(w8_temp);
            w9_next = saturate_weight(w9_temp);
        end
    end

endmodule