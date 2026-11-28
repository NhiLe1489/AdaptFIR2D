module kernel_extract #(
    parameter IMG_W = 256,
    parameter IMG_H = 256
)(
    input  wire         clk,
    input  wire         rst_n,

    input  wire [7:0]   pixel_in,
    input  wire [7:0]   desired_in,

    output reg          frame_done,
    output reg          kernel_valid,

    output reg  [7:0]   k1, k2, k3, k4, k5, k6, k7, k8, k9,
    output reg  [7:0]   desired_out
);

    // desired_fifo stores nearest DESIRED_FIFO_W desired_in values
    localparam DESIRED_FIFO_W = IMG_W + 1;

    // ============================================================
    // INTERNAL SIGNALS
    // ============================================================

    reg [7:0] fifo1 [0:IMG_W-1];                        // 256 elements
    reg [7:0] fifo2 [0:IMG_W-1];                       
    
    reg [7:0] desired_fifo [0:DESIRED_FIFO_W-1];        // 257 elements

    // Coordinates of pixel_in (right-bottom kernel), not pixel to filter (kernel center)
    reg [7:0] x_in, y_in;

    // FIFO pointers
    reg [7:0] fifo1_ptr, fifo2_ptr;
    reg [8:0] desired_ptr;


    // ============================================================
    // SEQUENTIAL CIRCUIT
    // ============================================================

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x_in         <= 8'd0;
            y_in         <= 8'd0;

            fifo1_ptr    <= 8'd0;
            fifo2_ptr    <= 8'd0;
            desired_ptr  <= 9'd0;

            frame_done   <= 1'b0;
            kernel_valid <= 1'b0;

            k1 <= 8'd0; 
            k2 <= 8'd0;
            k3 <= 8'd0;
    
            k4 <= 8'd0;
            k5 <= 8'd0;
            k6 <= 8'd0;
    
            k7 <= 8'd0;
            k8 <= 8'd0;
            k9 <= 8'd0;  
            
            desired_out <= 8'd0;

        end else begin
            // Update registers
            k3 <= fifo2[fifo2_ptr]; 
            k2 <= k3;
            k1 <= k2;

            k6 <= fifo1[fifo1_ptr];
            k5 <= k6;
            k4 <= k5;

            k9 <= pixel_in;
            k8 <= k9;
            k7 <= k8;

            fifo1[fifo1_ptr] <= pixel_in;
            fifo2[fifo2_ptr] <= fifo1[fifo1_ptr];

            desired_fifo[desired_ptr] <= desired_in;
            desired_out               <= desired_fifo[desired_ptr];

            // Update pointers
            if (fifo1_ptr == IMG_W-1)
                fifo1_ptr <= 8'd0;
            else
                fifo1_ptr <= fifo1_ptr + 1'b1;

            if (fifo2_ptr == IMG_W-1)
                fifo2_ptr <= 8'd0;
            else
                fifo2_ptr <= fifo2_ptr + 1'b1;

            if (desired_ptr == DESIRED_FIFO_W-1)
                desired_ptr <= 9'd0;
            else
                desired_ptr <= desired_ptr + 1'b1;

            // Update pixel coordinates
            if (x_in == IMG_W-1) begin
                x_in <= 0;

                if (y_in == IMG_H-1)
                    y_in <= 0;
                else
                    y_in <= y_in + 1'b1;

            end else begin
                x_in <= x_in + 1'b1;
            end

            // Update kernel_valid and frame_done
            if ((x_in >= 2) && (y_in >= 2))
                kernel_valid <= 1'b1;
            else
                kernel_valid <= 1'b0;

            if ((x_in == IMG_W-1) && (y_in == IMG_H-1))
                frame_done <= 1'b1;
            else
                frame_done <= 1'b0;
        end
    end

endmodule