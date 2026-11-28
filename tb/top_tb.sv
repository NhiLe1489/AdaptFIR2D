`timescale 1ns/1ps

module top_tb;

    parameter IMG_W         = 256;
    parameter IMG_H         = 256;

    parameter MU_SHIFT      = 19;
    parameter WEIGHT_W      = 16;	
    parameter WEIGHT_FRAC_W = 14;	

    parameter NUM_PIXELS = IMG_W * IMG_H;

    reg clk;
    reg rst_n;

    reg [7:0] pixel_in;
    reg [7:0] desired_in;

    wire frame_done;
    wire filter_done;
    wire kernel_valid;
    wire [7:0] pixel_out;

    // +1 because input HEX files contain one blank line at the end
    reg [7:0] noisy_mem [0:NUM_PIXELS];
    reg [7:0] clean_mem [0:NUM_PIXELS];

    // Final output image
    // output_mem[pixel_index] = filtered pixel
    reg [7:0] output_mem [0:NUM_PIXELS-1];

    integer i;
    integer output_file;

    integer valid_count;

    integer test_num;
    integer pass_count;
    integer fail_count;

    // ============================================================
    // DELAYED VALID / FRAME SIGNAL
    //
    // kernel_valid at clock N indicates that the kernel generated
    // by kernel_extract at clock N is valid.
    //
    // df_lms processes that kernel at clock N+1
    // and updates pixel_out at clock N+1.
    //
    // Therefore kernel_valid_d is used to identify which pixel_out
    // belongs to which kernel.
    // ============================================================

    reg       kernel_valid_d;
    reg       frame_done_d;

    // ============================================================
    // DUT
    // ============================================================

    top #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),

        .MU_SHIFT(MU_SHIFT),
        .WEIGHT_W(WEIGHT_W),
        .WEIGHT_FRAC_W(WEIGHT_FRAC_W)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),

        .pixel_in(pixel_in),
        .desired_in(desired_in),

        .frame_done(frame_done),
        .filter_done(filter_done),
        .kernel_valid(kernel_valid),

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
    // TASK: CHECK VALUE
    // ============================================================

    task check_value;
        input [8*40-1:0] signal_name;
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
    // TASK: CHECK FIRST KERNEL
    // ============================================================

    task check_first_kernel;
        begin
            $display("FIRST KERNEL:");

            $display(
                "  EXPECT = [%0d %0d %0d]",
                noisy_mem[0],
                noisy_mem[1],
                noisy_mem[2]
            );

            $display(
                "           [%0d %0d %0d]",
                noisy_mem[IMG_W],
                noisy_mem[IMG_W+1],
                noisy_mem[IMG_W+2]
            );

            $display(
                "           [%0d %0d %0d]",
                noisy_mem[2*IMG_W],
                noisy_mem[2*IMG_W+1],
                noisy_mem[2*IMG_W+2]
            );

            $display(
                "  ACTUAL = [%0d %0d %0d]",
                dut.u_kernel_extract.k1,
                dut.u_kernel_extract.k2,
                dut.u_kernel_extract.k3
            );

            $display(
                "           [%0d %0d %0d]",
                dut.u_kernel_extract.k4,
                dut.u_kernel_extract.k5,
                dut.u_kernel_extract.k6
            );

            $display(
                "           [%0d %0d %0d]",
                dut.u_kernel_extract.k7,
                dut.u_kernel_extract.k8,
                dut.u_kernel_extract.k9
            );

            if (
                (dut.u_kernel_extract.k1 === noisy_mem[0]) &&
                (dut.u_kernel_extract.k2 === noisy_mem[1]) &&
                (dut.u_kernel_extract.k3 === noisy_mem[2]) &&

                (dut.u_kernel_extract.k4 === noisy_mem[IMG_W]) &&
                (dut.u_kernel_extract.k5 === noisy_mem[IMG_W+1]) &&
                (dut.u_kernel_extract.k6 === noisy_mem[IMG_W+2]) &&

                (dut.u_kernel_extract.k7 === noisy_mem[2*IMG_W]) &&
                (dut.u_kernel_extract.k8 === noisy_mem[2*IMG_W+1]) &&
                (dut.u_kernel_extract.k9 === noisy_mem[2*IMG_W+2])
            ) begin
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
    // MAIN TEST
    // ============================================================

    initial begin

        test_num   = 0;
        pass_count = 0;
        fail_count = 0;

        valid_count = 0;

        kernel_valid_d = 1'b0;
        frame_done_d   = 1'b0;

        rst_n      = 1'b0;
        pixel_in   = 8'd0;
        desired_in = 8'd0;

        // --------------------------------------------------------
        // INITIALIZE OUTPUT MEMORY
        // --------------------------------------------------------

        for (i = 0; i < NUM_PIXELS; i = i + 1)
            output_mem[i] = 8'd0;

        // --------------------------------------------------------
        // READ INPUT FILES
        // --------------------------------------------------------

        $readmemh(
            "E:/Documents/MATLAB/capstone/noisy01.hex",         /** User modify **/
            noisy_mem
        );

        $readmemh(
            "E:/Documents/MATLAB/capstone/clean01.hex",         /** User modify **/
            clean_mem
        );

        // --------------------------------------------------------
        // OPEN OUTPUT FILE
        // --------------------------------------------------------

        output_file = $fopen(
            "E:/Documents/MATLAB/capstone/rtl_filtered01.hex",  /** User modify **/
            "w"
        );

        if (output_file == 0) begin
            $display("ERROR: Cannot open output file!");
            $finish;
        end

        // ========================================================
        // TESTCASE 1: RESET
        // ========================================================

        print_testcase("TOP RESET");

        repeat (2) @(posedge clk);
        #1;

        check_value("kernel_valid", 0, kernel_valid);
        check_value("frame_done",   0, frame_done);
        check_value("filter_done",  0, filter_done);
        check_value("pixel_out",    0, pixel_out);

        check_value(
            "initial w5",
            (1 << WEIGHT_FRAC_W),
            $signed(dut.u_df_lms.w5)
        );

        // ========================================================
        // RELEASE RESET
        // ========================================================

        @(negedge clk);

        rst_n      = 1'b1;

        // ========================================================
        // PUT FIRST PIXEL BEFORE FIRST PROCESSING EDGE
        // ========================================================

        pixel_in   = noisy_mem[0];
        desired_in = clean_mem[0];

        // ========================================================
        // STREAM COMPLETE IMAGE
        //
        // One input pixel per clock.
        //
        // Input is changed at negedge.
        // DUT consumes it at following posedge.
        // ========================================================

        for (i = 0; i < NUM_PIXELS; i = i + 1) begin

            // ----------------------------------------------------
            // DUT consumes pixel i
            // ----------------------------------------------------

            @(posedge clk);

            #1;

            // ----------------------------------------------------
            // pixel_out at this point belongs to the kernel
            // whose kernel_valid was asserted during the
            // PREVIOUS clock.
            //
            // kernel_valid_d stores that previous valid state.
            // ----------------------------------------------------

            if (kernel_valid_d) begin

                /*
                 * The valid kernel was generated when the
                 * bottom-right pixel was (i-1).
                 *
                 * For a 3x3 kernel:
                 *
                 * center_index =
                 *     bottom_right_index - IMG_W - 1
                 *
                 * Therefore:
                 *
                 * center_index =
                 *     (i-1) - IMG_W - 1
                 *   = i - IMG_W - 2
                 */

                if ((i - IMG_W - 2) >= 0 &&
                    (i - IMG_W - 2) < NUM_PIXELS) begin

                    output_mem[i - IMG_W - 2] = pixel_out;

                    valid_count = valid_count + 1;
                end
            end

            // ----------------------------------------------------
            // SAVE CURRENT kernel_valid FOR NEXT CLOCK
            //
            // At this point #1 allows DUT NBA updates to complete.
            // No extra processing clock is inserted.
            // ----------------------------------------------------

            kernel_valid_d = kernel_valid;
            frame_done_d   = frame_done;

            // ----------------------------------------------------
            // FIRST VALID KERNEL
            //
            // First valid 3x3 kernel:
            //
            // [  0    1    2  ]
            // [256  257  258  ]
            // [512  513  514  ]
            //
            // Generated when input index = 514.
            // ----------------------------------------------------

            if (i == (2*IMG_W + 2)) begin

                print_testcase("FIRST VALID KERNEL");

                check_value(
                    "kernel_valid",
                    1,
                    kernel_valid
                );

                check_first_kernel();

                print_testcase("FIRST DESIRED ALIGNMENT");

                check_value(
                    "desired_aligned",
                    clean_mem[IMG_W+1],
                    dut.desired_aligned
                );
            end

            // ----------------------------------------------------
            // PREPARE NEXT INPUT AT NEGEDGE
            //
            // This avoids changing synchronous inputs at posedge.
            // ----------------------------------------------------

            if (i < NUM_PIXELS-1) begin

                @(negedge clk);

                pixel_in   = noisy_mem[i+1];
                desired_in = clean_mem[i+1];

            end

        end

        // ========================================================
        // PIPELINE FLUSH
        //
        // The last valid kernel is generated at the posedge that
        // consumes pixel NUM_PIXELS-1.
        //
        // df_lms processes that kernel on the NEXT
        // posedge because its inputs are registered in
        // kernel_extract.
        //
        // Therefore one clock is required to obtain the final
        // pixel_out.
        // ========================================================

        @(posedge clk);
        #1;

        if (kernel_valid_d) begin

            /*
             * At this clock:
             *
             * previous kernel bottom-right = NUM_PIXELS-1
             *
             * center = NUM_PIXELS-1 - IMG_W - 1
             */

            output_mem[NUM_PIXELS - IMG_W - 2] = pixel_out;

            valid_count = valid_count + 1;
        end

        // ========================================================
        // TESTCASE: LAST INPUT / LAST FILTER OUTPUT
        // ========================================================

        print_testcase("LAST INPUT / LAST FILTER OUTPUT");

        check_value(
            "frame_done",
            1,
            frame_done_d
        );

        check_value(
            "kernel_valid",
            1,
            kernel_valid_d
        );

        check_value(
            "filter_done",
            1,
            filter_done
        );

        // ========================================================
        // TESTCASE: NUMBER OF VALID KERNELS
        // ========================================================

        print_testcase("TOTAL NUMBER OF VALID KERNELS");

        check_value(
            "valid_count",
            (IMG_W-2)*(IMG_H-2),
            valid_count
        );

        // ========================================================
        // WRITE COMPLETE OUTPUT IMAGE
        //
        // output_mem already contains:
        //
        //   00     -> border
        //   pixel  -> valid filtered pixel
        //
        // Exactly 65536 lines are written.
        // ========================================================

        $display("");
        $display("Writing output image...");

        for (i = 0; i < NUM_PIXELS; i = i + 1) begin
            $fdisplay(
                output_file,
                "%02x",
                output_mem[i]
            );
        end

        $display("Output image written: %0d pixels", NUM_PIXELS);

        // ========================================================
        // FINAL WEIGHTS
        // ========================================================

        $display("");
        $display("============================================================");
        $display("FINAL LMS WEIGHTS");
        $display("============================================================");

        $display(
            "w1=%0d  w2=%0d  w3=%0d",
            $signed(dut.u_df_lms.w1),
            $signed(dut.u_df_lms.w2),
            $signed(dut.u_df_lms.w3)
        );

        $display(
            "w4=%0d  w5=%0d  w6=%0d",
            $signed(dut.u_df_lms.w4),
            $signed(dut.u_df_lms.w5),
            $signed(dut.u_df_lms.w6)
        );

        $display(
            "w7=%0d  w8=%0d  w9=%0d",
            $signed(dut.u_df_lms.w7),
            $signed(dut.u_df_lms.w8),
            $signed(dut.u_df_lms.w9)
        );

        // ========================================================
        // SUMMARY
        // ========================================================

        $display("");
        $display("============================================================");
        $display("TEST SUMMARY");
        $display("============================================================");

        $display("PASS = %0d", pass_count);
        $display("FAIL = %0d", fail_count);
        $display("VALID KERNELS = %0d", valid_count);
        $display(
            "EXPECTED VALID KERNELS = %0d",
            (IMG_W-2)*(IMG_H-2)
        );

        if (fail_count == 0)
            $display("OVERALL RESULT = PASS");
        else
            $display("OVERALL RESULT = FAIL");

        $display("============================================================");

        // ========================================================
        // CLOSE OUTPUT FILE
        // ========================================================

        $fclose(output_file);

        #20;
        $finish;

    end

endmodule