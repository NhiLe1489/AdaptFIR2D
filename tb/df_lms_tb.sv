`timescale 1ns/1ps

module df_lms_tb;

    parameter MU_SHIFT      = 19;
    parameter WEIGHT_W      = 16;
    parameter WEIGHT_FRAC_W = 14;

    localparam SHIFT_AMOUNT = MU_SHIFT - WEIGHT_FRAC_W;   // 5
    localparam WEIGHT_ONE   = (1 << WEIGHT_FRAC_W);       // 16384

    reg clk;
    reg rst_n;

    reg kernel_valid;
    reg frame_done;

    reg [7:0] k1, k2, k3;
    reg [7:0] k4, k5, k6;
    reg [7:0] k7, k8, k9;

    reg [7:0] desired_aligned;

    wire       filter_done;
    wire [7:0] pixel_out;

    integer test_num;
    integer pass_count;
    integer fail_count;

    integer i;

    // Expected values used by multi-iteration tests
    integer exp_w1, exp_w2, exp_w3;
    integer exp_w4, exp_w5, exp_w6;
    integer exp_w7, exp_w8, exp_w9;

    integer exp_y_acc;
    integer exp_y_int;
    integer exp_error;

    integer exp_dw1, exp_dw2, exp_dw3;
    integer exp_dw4, exp_dw5, exp_dw6;
    integer exp_dw7, exp_dw8, exp_dw9;


    // ============================================================
    // DUT
    // ============================================================

    df_lms #(
        .MU_SHIFT(MU_SHIFT),
        .WEIGHT_W(WEIGHT_W),
        .WEIGHT_FRAC_W(WEIGHT_FRAC_W)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),

        .kernel_valid(kernel_valid),
        .frame_done(frame_done),

        .k1(k1),
        .k2(k2),
        .k3(k3),

        .k4(k4),
        .k5(k5),
        .k6(k6),

        .k7(k7),
        .k8(k8),
        .k9(k9),

        .desired_aligned(desired_aligned),

        .filter_done(filter_done),
        .pixel_out(pixel_out)
    );


    // ============================================================
    // CLOCK
    // ============================================================

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end


    // ============================================================
    // TASK: PRINT TESTCASE
    // ============================================================

    task print_testcase;
        input [8*80-1:0] name;
        begin
            test_num = test_num + 1;

            $display("");
            $display("============================================================");
            $display("TESTCASE %0d: %0s", test_num, name);
            $display("============================================================");
        end
    endtask


    // ============================================================
    // TASK: CHECK INTEGER
    // ============================================================

    task check_value;
        input [8*50-1:0] signal_name;
        input integer expected;
        input integer actual;
        begin
            $display("%0s", signal_name);
            $display("  EXPECT = %0d", expected);
            $display("  ACTUAL = %0d", actual);

            if (actual === expected) begin
                $display("  RESULT = PASS");
                pass_count = pass_count + 1;
            end
            else begin
                $display("  RESULT = FAIL");
                fail_count = fail_count + 1;
            end
        end
    endtask


    // ============================================================
    // TASK: SET KERNEL
    // ============================================================

    task set_kernel;
        input [7:0] v1, v2, v3;
        input [7:0] v4, v5, v6;
        input [7:0] v7, v8, v9;
        begin
            k1 = v1;
            k2 = v2;
            k3 = v3;

            k4 = v4;
            k5 = v5;
            k6 = v6;

            k7 = v7;
            k8 = v8;
            k9 = v9;
        end
    endtask


    // ============================================================
    // TASK: RESET DUT
    // ============================================================

    task reset_dut;
        begin
            @(negedge clk);

            rst_n           = 1'b0;
            kernel_valid    = 1'b0;
            frame_done      = 1'b0;
            desired_aligned = 8'd0;

            set_kernel(
                0,0,0,
                0,0,0,
                0,0,0
            );

            @(posedge clk);
            #1;

            @(negedge clk);
            rst_n = 1'b1;
        end
    endtask


    // ============================================================
    // MAIN TEST
    // ============================================================

    initial begin

        test_num   = 0;
        pass_count = 0;
        fail_count = 0;

        rst_n           = 1'b0;
        kernel_valid    = 1'b0;
        frame_done      = 1'b0;
        desired_aligned = 8'd0;

        set_kernel(
            0,0,0,
            0,0,0,
            0,0,0
        );


        // ========================================================
        // TESTCASE 1
        // RESET AND INITIAL WEIGHTS
        // ========================================================

        print_testcase("RESET AND INITIAL WEIGHTS");

        repeat (2) @(posedge clk);
        #1;

        check_value("w1", 0, $signed(dut.w1));
        check_value("w2", 0, $signed(dut.w2));
        check_value("w3", 0, $signed(dut.w3));
        check_value("w4", 0, $signed(dut.w4));

        check_value("w5", WEIGHT_ONE, $signed(dut.w5));

        check_value("w6", 0, $signed(dut.w6));
        check_value("w7", 0, $signed(dut.w7));
        check_value("w8", 0, $signed(dut.w8));
        check_value("w9", 0, $signed(dut.w9));

        check_value("pixel_out",   0, pixel_out);
        check_value("filter_done", 0, filter_done);


        // ========================================================
        // TESTCASE 2
        // Q2.14 -> INTEGER CONVERSION
        //
        // Manually force weights:
        //
        // w1 = +0.5 = 8192
        // w2 = +0.25 = 4096
        // w3 = +1.0 = 16384
        //
        // k1 = 40
        // k2 = 80
        // k3 = 10
        //
        // y = 40*0.5 + 80*0.25 + 10*1
        //   = 20 + 20 + 10
        //   = 50
        //
        // Q-domain:
        //
        // y_acc =
        //      40*8192
        //    + 80*4096
        //    + 10*16384
        //    = 819200
        //
        // y_int = 819200 >>> 14 = 50
        // ========================================================

        print_testcase("Q2.14 TO INTEGER CONVERSION");

        reset_dut();

        @(negedge clk);

        dut.w1 = 16'sd8192;      // +0.5
        dut.w2 = 16'sd4096;      // +0.25
        dut.w3 = 16'sd16384;     // +1.0

        dut.w4 = 16'sd0;
        dut.w5 = 16'sd0;
        dut.w6 = 16'sd0;
        dut.w7 = 16'sd0;
        dut.w8 = 16'sd0;
        dut.w9 = 16'sd0;

        set_kernel(
            40, 80, 10,
             0,  0,  0,
             0,  0,  0
        );

        desired_aligned = 8'd50;
        kernel_valid    = 1'b1;
        frame_done      = 1'b0;

        #1;

        check_value("y_acc Q2.14", 819200, $signed(dut.y_acc));
        check_value("y_int",           50, $signed(dut.y_int));

        @(posedge clk);
        #1;

        check_value("pixel_out", 50, pixel_out);


        // ========================================================
        // TESTCASE 3
        // FRACTIONAL Q2.14 -> INTEGER TRUNCATION
        //
        // w1 = 0.5
        // k1 = 51
        //
        // y_real = 25.5
        //
        // y_acc = 51 * 8192 = 417792
        // y_int = 417792 >>> 14 = 25
        //
        // Therefore output truncates to 25.
        // ========================================================

        print_testcase("Q2.14 FRACTIONAL TRUNCATION");

        reset_dut();

        @(negedge clk);

        dut.w1 = 16'sd8192;      // 0.5
        dut.w2 = 16'sd0;
        dut.w3 = 16'sd0;
        dut.w4 = 16'sd0;
        dut.w5 = 16'sd0;
        dut.w6 = 16'sd0;
        dut.w7 = 16'sd0;
        dut.w8 = 16'sd0;
        dut.w9 = 16'sd0;

        set_kernel(
            51, 0, 0,
             0, 0, 0,
             0, 0, 0
        );

        desired_aligned = 8'd25;
        kernel_valid    = 1'b1;

        #1;

        check_value("y_acc", 417792, $signed(dut.y_acc));
        check_value("y_int",     25, $signed(dut.y_int));

        @(posedge clk);
        #1;

        check_value("pixel_out", 25, pixel_out);


        // ========================================================
        // TESTCASE 4
        // FULL 9-TAP MAC
        //
        // Set weights:
        //
        // w1 = +0.5
        // w2 = +0.25
        // w3 = -0.25
        // w4 = +0.5
        // w5 = +1.0
        // w6 = -0.5
        // w7 = +0.25
        // w8 = -0.25
        // w9 = +0.5
        //
        // Kernel:
        // 10 20 30
        // 40 50 60
        // 70 80 90
        //
        // y =
        //  10*0.5
        // +20*0.25
        // -30*0.25
        // +40*0.5
        // +50*1
        // -60*0.5
        // +70*0.25
        // -80*0.25
        // +90*0.5
        //
        // = 85
        // ========================================================

        print_testcase("FULL 9-TAP MAC OUTPUT");

        reset_dut();

        @(negedge clk);

        dut.w1 =  16'sd8192;
        dut.w2 =  16'sd4096;
        dut.w3 = -16'sd4096;

        dut.w4 =  16'sd8192;
        dut.w5 =  16'sd16384;
        dut.w6 = -16'sd8192;

        dut.w7 =  16'sd4096;
        dut.w8 = -16'sd4096;
        dut.w9 =  16'sd8192;

        set_kernel(
            10, 20, 30,
            40, 50, 60,
            70, 80, 90
        );

        desired_aligned = 8'd85;
        kernel_valid    = 1'b1;

        #1;

        check_value("y_int", 85, $signed(dut.y_int));

        @(posedge clk);
        #1;

        check_value("pixel_out", 85, pixel_out);


        // ========================================================
        // TESTCASE 5
        // OUTPUT NEGATIVE SATURATION
        //
        // w5 = -1.0
        // k5 = 100
        //
        // y_int = -100
        // pixel_out must saturate to 0
        // ========================================================

        print_testcase("PIXEL OUTPUT NEGATIVE SATURATION");

        reset_dut();

        @(negedge clk);

        dut.w1 = 0;
        dut.w2 = 0;
        dut.w3 = 0;
        dut.w4 = 0;
        dut.w5 = -16'sd16384;
        dut.w6 = 0;
        dut.w7 = 0;
        dut.w8 = 0;
        dut.w9 = 0;

        set_kernel(
            0,   0, 0,
            0, 100, 0,
            0,   0, 0
        );

        desired_aligned = 8'd0;
        kernel_valid    = 1'b1;

        #1;

        check_value("y_int", -100, $signed(dut.y_int));

        @(posedge clk);
        #1;

        check_value("pixel_out", 0, pixel_out);


        // ========================================================
        // TESTCASE 6
        // OUTPUT POSITIVE SATURATION
        //
        // w5 = 1.5 = 24576
        // k5 = 200
        //
        // y = 300
        // pixel_out must saturate to 255
        // ========================================================

        print_testcase("PIXEL OUTPUT POSITIVE SATURATION");

        reset_dut();

        @(negedge clk);

        dut.w1 = 0;
        dut.w2 = 0;
        dut.w3 = 0;
        dut.w4 = 0;
        dut.w5 = 16'sd24576;     // +1.5
        dut.w6 = 0;
        dut.w7 = 0;
        dut.w8 = 0;
        dut.w9 = 0;

        set_kernel(
            0,   0, 0,
            0, 200, 0,
            0,   0, 0
        );

        desired_aligned = 8'd0;
        kernel_valid    = 1'b1;

        #1;

        check_value("y_int", 300, $signed(dut.y_int));

        @(posedge clk);
        #1;

        check_value("pixel_out", 255, pixel_out);


        // ========================================================
        // TESTCASE 7
        // UPDATE ALL 9 WEIGHTS - POSITIVE ERROR
        //
        // Start:
        // w5 = 16384
        // others = 0
        //
        // Kernel:
        //  8 16 24
        // 32 40 48
        // 56 64 72
        //
        // y = 40
        // desired = 72
        // error = +32
        //
        // dw_i = (32 * ki) >>> 5
        //      = ki
        //
        // Therefore:
        //
        // w1 = 8
        // w2 = 16
        // ...
        // w5 = 16384 + 40 = 16424
        // ...
        // w9 = 72
        // ========================================================

        print_testcase("UPDATE ALL 9 WEIGHTS POSITIVE ERROR");

        reset_dut();

        @(negedge clk);

        set_kernel(
             8, 16, 24,
            32, 40, 48,
            56, 64, 72
        );

        desired_aligned = 8'd72;
        kernel_valid    = 1'b1;
        frame_done      = 1'b0;

        #1;

        check_value("error before update", 32, $signed(dut.error));

        check_value("dw1",  8, $signed(dut.dw1));
        check_value("dw2", 16, $signed(dut.dw2));
        check_value("dw3", 24, $signed(dut.dw3));
        check_value("dw4", 32, $signed(dut.dw4));
        check_value("dw5", 40, $signed(dut.dw5));
        check_value("dw6", 48, $signed(dut.dw6));
        check_value("dw7", 56, $signed(dut.dw7));
        check_value("dw8", 64, $signed(dut.dw8));
        check_value("dw9", 72, $signed(dut.dw9));

        @(posedge clk);
        #1;

        check_value("w1",     8, $signed(dut.w1));
        check_value("w2",    16, $signed(dut.w2));
        check_value("w3",    24, $signed(dut.w3));
        check_value("w4",    32, $signed(dut.w4));
        check_value("w5", 16424, $signed(dut.w5));
        check_value("w6",    48, $signed(dut.w6));
        check_value("w7",    56, $signed(dut.w7));
        check_value("w8",    64, $signed(dut.w8));
        check_value("w9",    72, $signed(dut.w9));


        // ========================================================
        // TESTCASE 8
        // UPDATE ALL 9 WEIGHTS - NEGATIVE ERROR
        //
        // Kernel:
        //  8 16 24
        // 32 40 48
        // 56 64 72
        //
        // Initial identity:
        // y = 40
        //
        // desired = 8
        // error = -32
        //
        // dw_i = (-32 * ki) >>> 5
        //      = -ki
        // ========================================================

        print_testcase("UPDATE ALL 9 WEIGHTS NEGATIVE ERROR");

        reset_dut();

        @(negedge clk);

        set_kernel(
             8, 16, 24,
            32, 40, 48,
            56, 64, 72
        );

        desired_aligned = 8'd8;
        kernel_valid    = 1'b1;

        #1;

        check_value("error before update", -32, $signed(dut.error));

        check_value("dw1",  -8, $signed(dut.dw1));
        check_value("dw2", -16, $signed(dut.dw2));
        check_value("dw3", -24, $signed(dut.dw3));
        check_value("dw4", -32, $signed(dut.dw4));
        check_value("dw5", -40, $signed(dut.dw5));
        check_value("dw6", -48, $signed(dut.dw6));
        check_value("dw7", -56, $signed(dut.dw7));
        check_value("dw8", -64, $signed(dut.dw8));
        check_value("dw9", -72, $signed(dut.dw9));

        @(posedge clk);
        #1;

        check_value("w1",    -8, $signed(dut.w1));
        check_value("w2",   -16, $signed(dut.w2));
        check_value("w3",   -24, $signed(dut.w3));
        check_value("w4",   -32, $signed(dut.w4));
        check_value("w5", 16344, $signed(dut.w5));
        check_value("w6",   -48, $signed(dut.w6));
        check_value("w7",   -56, $signed(dut.w7));
        check_value("w8",   -64, $signed(dut.w8));
        check_value("w9",   -72, $signed(dut.w9));


        // ========================================================
        // TESTCASE 9
        // LMS SHIFT / INTEGER -> Q2.14 DELTA CONVERSION
        //
        // error = 17
        // k1 = 13
        //
        // dw1_temp = 17 * 13 = 221
        //
        // SHIFT_AMOUNT = 19 - 14 = 5
        //
        // dw1 = 221 >>> 5 = 6
        //
        // This specifically checks truncation during LMS update.
        // ========================================================

        print_testcase("LMS SHIFT AND Q2.14 DELTA CONVERSION");

        reset_dut();

        @(negedge clk);

        // k5 = 0 => initial y = 0
        set_kernel(
            13, 0, 0,
             0, 0, 0,
             0, 0, 0
        );

        desired_aligned = 8'd17;
        kernel_valid    = 1'b1;

        #1;

        check_value("y_int",     0, $signed(dut.y_int));
        check_value("error",    17, $signed(dut.error));

        check_value("dw1_temp", 221, $signed(dut.dw1_temp));
        check_value("dw1",        6, $signed(dut.dw1));

        @(posedge clk);
        #1;

        check_value("w1", 6, $signed(dut.w1));


        // ========================================================
        // TESTCASE 10
        // MULTIPLE CONSECUTIVE LMS UPDATES
        //
        // This test does NOT reset between samples.
        //
        // It checks:
        //   - old weights are used for current output
        //   - error is calculated from current output
        //   - all 9 weights are updated
        //   - updated weights are used in next iteration
        // ========================================================

        print_testcase("MULTIPLE CONSECUTIVE LMS UPDATES");

        reset_dut();

        exp_w1 = 0;
        exp_w2 = 0;
        exp_w3 = 0;
        exp_w4 = 0;
        exp_w5 = WEIGHT_ONE;
        exp_w6 = 0;
        exp_w7 = 0;
        exp_w8 = 0;
        exp_w9 = 0;

        @(negedge clk);

        set_kernel(
             8, 16, 24,
            32, 40, 48,
            56, 64, 72
        );

        desired_aligned = 8'd72;
        kernel_valid    = 1'b1;
        frame_done      = 1'b0;


        // --------------------------------------------------------
        // Run 5 consecutive LMS iterations
        // --------------------------------------------------------

        for (i = 1; i <= 5; i = i + 1) begin

            // Calculate expected output using CURRENT weights
            exp_y_acc =
                  8 * exp_w1
                + 16 * exp_w2
                + 24 * exp_w3
                + 32 * exp_w4
                + 40 * exp_w5
                + 48 * exp_w6
                + 56 * exp_w7
                + 64 * exp_w8
                + 72 * exp_w9;

            exp_y_int = exp_y_acc >>> WEIGHT_FRAC_W;

            exp_error = 72 - exp_y_int;

            exp_dw1 = (exp_error *  8) >>> SHIFT_AMOUNT;
            exp_dw2 = (exp_error * 16) >>> SHIFT_AMOUNT;
            exp_dw3 = (exp_error * 24) >>> SHIFT_AMOUNT;
            exp_dw4 = (exp_error * 32) >>> SHIFT_AMOUNT;
            exp_dw5 = (exp_error * 40) >>> SHIFT_AMOUNT;
            exp_dw6 = (exp_error * 48) >>> SHIFT_AMOUNT;
            exp_dw7 = (exp_error * 56) >>> SHIFT_AMOUNT;
            exp_dw8 = (exp_error * 64) >>> SHIFT_AMOUNT;
            exp_dw9 = (exp_error * 72) >>> SHIFT_AMOUNT;

            $display("");
            $display("---------------- ITERATION %0d ----------------", i);

            #1;

            check_value("y_int", exp_y_int, $signed(dut.y_int));
            check_value("error", exp_error, $signed(dut.error));

            check_value("dw1", exp_dw1, $signed(dut.dw1));
            check_value("dw2", exp_dw2, $signed(dut.dw2));
            check_value("dw3", exp_dw3, $signed(dut.dw3));
            check_value("dw4", exp_dw4, $signed(dut.dw4));
            check_value("dw5", exp_dw5, $signed(dut.dw5));
            check_value("dw6", exp_dw6, $signed(dut.dw6));
            check_value("dw7", exp_dw7, $signed(dut.dw7));
            check_value("dw8", exp_dw8, $signed(dut.dw8));
            check_value("dw9", exp_dw9, $signed(dut.dw9));

            // Calculate expected NEXT weights
            exp_w1 = exp_w1 + exp_dw1;
            exp_w2 = exp_w2 + exp_dw2;
            exp_w3 = exp_w3 + exp_dw3;
            exp_w4 = exp_w4 + exp_dw4;
            exp_w5 = exp_w5 + exp_dw5;
            exp_w6 = exp_w6 + exp_dw6;
            exp_w7 = exp_w7 + exp_dw7;
            exp_w8 = exp_w8 + exp_dw8;
            exp_w9 = exp_w9 + exp_dw9;

            @(posedge clk);
            #1;

            check_value("w1", exp_w1, $signed(dut.w1));
            check_value("w2", exp_w2, $signed(dut.w2));
            check_value("w3", exp_w3, $signed(dut.w3));
            check_value("w4", exp_w4, $signed(dut.w4));
            check_value("w5", exp_w5, $signed(dut.w5));
            check_value("w6", exp_w6, $signed(dut.w6));
            check_value("w7", exp_w7, $signed(dut.w7));
            check_value("w8", exp_w8, $signed(dut.w8));
            check_value("w9", exp_w9, $signed(dut.w9));

            if (exp_y_int < 0)
                check_value("pixel_out", 0, pixel_out);
            else if (exp_y_int > 255)
                check_value("pixel_out", 255, pixel_out);
            else
                check_value("pixel_out", exp_y_int, pixel_out);

            @(negedge clk);
        end


        // ========================================================
        // TESTCASE 11
        // KERNEL INVALID
        //
        // pixel_out must be 0
        // weights must NOT update
        // ========================================================

        print_testcase("KERNEL INVALID HOLDS WEIGHTS");

        reset_dut();

        @(negedge clk);

        set_kernel(
            100,100,100,
            100,100,100,
            100,100,100
        );

        desired_aligned = 8'd255;
        kernel_valid    = 1'b0;
        frame_done      = 1'b0;

        @(posedge clk);
        #1;

        check_value("pixel_out",   0, pixel_out);
        check_value("filter_done", 0, filter_done);

        check_value("w1", 0, $signed(dut.w1));
        check_value("w2", 0, $signed(dut.w2));
        check_value("w3", 0, $signed(dut.w3));
        check_value("w4", 0, $signed(dut.w4));
        check_value("w5", WEIGHT_ONE, $signed(dut.w5));
        check_value("w6", 0, $signed(dut.w6));
        check_value("w7", 0, $signed(dut.w7));
        check_value("w8", 0, $signed(dut.w8));
        check_value("w9", 0, $signed(dut.w9));


        // ========================================================
        // TESTCASE 12
        // FILTER DONE
        // ========================================================

        print_testcase("FILTER DONE");

        @(negedge clk);

        kernel_valid = 1'b1;
        frame_done   = 1'b1;

        @(posedge clk);
        #1;

        check_value("filter_done", 1, filter_done);


        // ========================================================
        // SUMMARY
        // ========================================================

        $display("");
        $display("============================================================");
        $display("TEST SUMMARY");
        $display("============================================================");
        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);
        $display("============================================================");

        if (fail_count == 0)
            $display("ALL TESTS PASSED");
        else
            $display("SOME TESTS FAILED");

        $display("============================================================");

        #20;
        $finish;

    end

endmodule