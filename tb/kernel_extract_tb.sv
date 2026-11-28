`timescale 1ns/1ps

module kernel_extract_tb;

    // ** User modify ** //
    parameter IMG_W      = 256;
    parameter IMG_H      = 256;
    parameter NUM_PIXELS = IMG_W * IMG_H;

    reg clk;
    reg rst_n;

    reg [7:0] pixel_in;
    reg [7:0] desired_in;

    wire frame_done;
    wire kernel_valid;

    wire [7:0] k1, k2, k3;
    wire [7:0] k4, k5, k6;
    wire [7:0] k7, k8, k9;

    wire [7:0] desired_out;

    reg [7:0] noisy_mem [0:NUM_PIXELS-1];
    reg [7:0] clean_mem [0:NUM_PIXELS-1];

    integer i;


    //============================================================
    // DUT
    //============================================================
    kernel_extract #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),

        .pixel_in(pixel_in),
        .desired_in(desired_in),

        .frame_done(frame_done),
        .kernel_valid(kernel_valid),

        .k1(k1),
        .k2(k2),
        .k3(k3),
        .k4(k4),
        .k5(k5),
        .k6(k6),
        .k7(k7),
        .k8(k8),
        .k9(k9),

        .desired_out(desired_out)
    );


    //============================================================
    // CLOCK
    //============================================================
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end


    //============================================================
    // MAIN TEST
    //============================================================
    initial begin

        pixel_in   = 8'd0;
        desired_in = 8'd0;
        rst_n      = 1'b0;


        //========================================================
        // READ INPUT FILES
        //========================================================
	
	// ** Can modify ** //
        $readmemh("E:/Documents/MATLAB/capstone/noisy01.hex", noisy_mem);
        $readmemh("E:/Documents/MATLAB/capstone/clean01.hex", clean_mem);


        //========================================================
        // RESET
        //========================================================
        pixel_in   = noisy_mem[0];
        desired_in = clean_mem[0];

        @(negedge clk);
        rst_n = 1'b1;


        //========================================================
        // STREAM PIXELS (PIXEL 1 -> PIXEL 24)
        //========================================================
        for (i = 1; i < NUM_PIXELS; i = i + 1) begin
            @(posedge clk);
            pixel_in   = noisy_mem[i];
            desired_in = clean_mem[i];
        end

        repeat (2) @(posedge clk);
        $finish;
    end

endmodule