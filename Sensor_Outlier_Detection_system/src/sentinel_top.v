`timescale 1ns/1ps

module sentinel_top (
    input  wire       clk,
    input  wire       rst_n,
    input  wire [7:0] sample_x,
    output reg        FAULT
);

    // Q8.4 fixed-point state
    reg [11:0] mean_q;
    reg [11:0] deviation_q;
    reg [4:0] warmup_count;
    reg [1:0] outlier_count;
    reg       seeded;

    wire [11:0] sample_scaled = {sample_x, 4'b0000};

    // Signed difference and absolute deviation
    wire signed [12:0] difference =
        $signed({1'b0, sample_scaled}) - $signed({1'b0, mean_q});
    wire [11:0] absolute_difference =
        difference[12] ? -difference : difference;

    // Adaptive threshold: 4 * max(deviation, 1.0)
    wire [11:0] deviation_selected =
        (deviation_q < 12'd16) ? 12'd16 : deviation_q;
    wire [13:0] threshold = {deviation_selected, 2'b00};
    wire range_violation = (sample_x == 8'd0) || (sample_x == 8'd255);
    wire outlier_event =
        seeded &&
        (warmup_count == 5'd31) &&
        !range_violation &&
        ({2'b00, absolute_difference} > threshold);

    // EMA mean update: alpha = 1/16, rounding toward zero
    wire signed [12:0] mean_step =
        (difference + (difference[12] ? 13'sd15 : 13'sd0)) >>> 4;

    // EMA absolute deviation update
    wire signed [12:0] deviation_difference =
        $signed({1'b0, absolute_difference}) - $signed({1'b0, deviation_q});
    wire signed [12:0] deviation_step =
        (deviation_difference +
         (deviation_difference[12] ? 13'sd15 : 13'sd0)) >>> 4;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            mean_q       <= 12'd0;
            deviation_q  <= 12'd16;
            warmup_count <= 5'd0;
            outlier_count <= 2'd0;
            seeded       <= 1'b0;
            FAULT        <= 1'b0;
        end else begin
            if (warmup_count != 5'd31)
                warmup_count <= warmup_count + 1'b1;

            if (range_violation) begin
                FAULT <= 1'b1;
            end else if (!seeded) begin
                mean_q      <= sample_scaled;
                deviation_q <= 12'd16;
                seeded      <= 1'b1;
            end else if (outlier_event) begin
                // Freeze statistics on outlier
                if (outlier_count != 2'd3)
                    outlier_count <= outlier_count + 1'b1;
                if (outlier_count >= 2'd2)
                    FAULT <= 1'b1;
            end else begin
                outlier_count <= 2'd0;
                mean_q        <= mean_q + mean_step;
                deviation_q   <= deviation_q + deviation_step;
            end
        end
    end
endmodule
