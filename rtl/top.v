module top #(
    parameter IMG_W         = 256,
    parameter IMG_H         = 256,

    parameter MU_SHIFT      = 19,            // 2 * mu = 2 ^ (-MU_SHIFT), mu = 2 ^ (-MU_SHIFT-1)
    parameter WEIGHT_W      = 16,            // filter weight size
    parameter WEIGHT_FRAC_W = 14             // Q2.14 fixed-point
)(
    input  wire         clk,
    input  wire         rst_n,

    input  wire [7:0]   pixel_in,
    input  wire [7:0]   desired_in,

    output wire         frame_done,         // receive all input pixels
    output wire         filter_done,        // finish filtering all pixels
    output wire         kernel_valid,       // valid kernel, not "line wrap" case

    output wire [7:0]   pixel_out
);

    wire [7:0] k1, k2, k3, k4, k5, k6, k7, k8, k9;
    wire [7:0] desired_aligned;

    kernel_extract #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H)
    )
    u_kernel_extract (
        .clk  (clk),
        .rst_n(rst_n),

        .pixel_in  (pixel_in),
        .desired_in(desired_in),

        .frame_done  (frame_done),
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

        .desired_out(desired_aligned)
    );

    df_lms #(
        .MU_SHIFT     (MU_SHIFT),
        .WEIGHT_W     (WEIGHT_W),
        .WEIGHT_FRAC_W(WEIGHT_FRAC_W)
    )
    u_df_lms (
        .clk  (clk),
        .rst_n(rst_n),
        
        .kernel_valid(kernel_valid),
        .frame_done  (frame_done),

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
        .pixel_out  (pixel_out)
    );

endmodule