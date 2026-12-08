`timescale 1ns/1ps

module tb_regression;

    parameter RANDOM_SAMPLES = 1000000;
    parameter RANDOM_SEED = 12345;

    reg clk = 0;
    reg rst_n = 0;
    reg [7:0] sample_x = 100;

    wire FAULT;

    sentinel_top dut (
        .clk(clk),
        .rst_n(rst_n),
        .sample_x(sample_x),
        .FAULT(FAULT)
    );

    always #100 clk = ~clk;

    // Independent integer reference model
    integer ref_mean;
    integer ref_dev;
    integer ref_warmup;
    integer ref_count;
    bit ref_seeded;
    bit ref_fault;

    longint unsigned samples = 0;
    longint unsigned checks = 0;
    integer failures = 0;
    integer resets = 0;

    // Functional coverage counters
    localparam COVERAGE_BINS = 30;

    longint unsigned coverage_hits [0:COVERAGE_BINS-1];
    string coverage_names [0:COVERAGE_BINS-1];

    reg [31:0] rng = RANDOM_SEED;

    integer random_value;
    integer stimulus;
    integer baseline;
    integer mode;
    integer i;
    integer j;
    integer covered;

    function automatic integer next_random();
        begin
            rng = rng ^ (rng << 13);
            rng = rng ^ (rng >> 17);
            rng = rng ^ (rng << 5);
            return int'(rng & 32'h7fffffff);
        end
    endfunction

    task automatic hit(input integer index);
        coverage_hits[index]++;
    endtask

    task automatic verify(
        input bit condition,
        input string description
    );
        checks++;

        if (!condition) begin
            failures++;

            $display(
                "FAIL sample=%0d input=%0d %s",
                samples, sample_x, description
            );

            $fatal(1, "Regression mismatch");
        end
    endtask

    task automatic compare_state;
        verify(
            int'(dut.mean_q) == ref_mean,
            $sformatf("Mean DUT=%0d REF=%0d",
                      dut.mean_q, ref_mean)
        );

        verify(
            int'(dut.deviation_q) == ref_dev,
            $sformatf("Deviation DUT=%0d REF=%0d",
                      dut.deviation_q, ref_dev)
        );

        verify(
            int'(dut.warmup_count) == ref_warmup,
            "Warmup counter mismatch"
        );

        verify(
            int'(dut.outlier_count) == ref_count,
            "Persistence counter mismatch"
        );

        verify(
            dut.seeded === ref_seeded,
            "Seeded state mismatch"
        );

        verify(
            FAULT === ref_fault,
            "Fault state mismatch"
        );
    endtask

    task automatic reset_model;
        ref_mean = 0;
        ref_dev = 16;
        ref_warmup = 0;
        ref_count = 0;
        ref_seeded = 0;
        ref_fault = 0;
    endtask

    task automatic reset_design;
        @(negedge clk);

        if (FAULT)
            hit(29);

        rst_n = 0;
        reset_model();

        repeat (2) @(posedge clk);
        #1;

        compare_state();

        resets++;
        hit(0);

        @(negedge clk);
        rst_n = 1;
    endtask

    task automatic golden_step(input integer x);

        integer scaled;
        integer difference;
        integer magnitude;
        integer threshold;
        integer deviation_difference;
        integer previous_count;

        bit rail;
        bit outlier;
        bit old_fault;

        scaled = x * 16;

        difference = scaled - ref_mean;

        magnitude =
            difference < 0 ? -difference : difference;

        threshold =
            4 * ((ref_dev < 16) ? 16 : ref_dev);

        rail = (x == 0 || x == 255);

        outlier =
            ref_seeded &&
            ref_warmup == 31 &&
            !rail &&
            magnitude > threshold;

        previous_count = ref_count;
        old_fault = ref_fault;

        // Coverage before state update
        if (x == 0) hit(1);
        if (x == 255) hit(2);

        if (!ref_seeded && rail) hit(3);
        if (!ref_seeded && !rail) hit(4);

        if (ref_warmup < 31) hit(5);
        if (ref_warmup == 30) hit(6);
        if (ref_warmup == 31) hit(7);

        if (ref_seeded && !rail &&
            ref_warmup == 31) begin

            if (magnitude < threshold) hit(8);
            if (magnitude == threshold) hit(9);
            if (magnitude > threshold) hit(10);

            if (ref_dev < 16) hit(11);
            if (ref_dev == 16) hit(12);
            if (ref_dev > 16) hit(13);
        end

        if (ref_warmup < 31)
            ref_warmup++;

        if (rail) begin
            ref_fault = 1;

            if (previous_count != 0)
                hit(27);

        end else if (!ref_seeded) begin
            ref_mean = scaled;
            ref_dev = 16;
            ref_seeded = 1;

        end else if (outlier) begin

            if (previous_count == 0) hit(14);
            if (previous_count == 1) hit(15);
            if (previous_count == 2) hit(16);
            if (previous_count == 3) hit(17);

            if (ref_count < 3)
                ref_count++;

            if (previous_count >= 2)
                ref_fault = 1;

            hit(18);

        end else begin

            if (previous_count != 0)
                hit(19);

            ref_count = 0;

            if (difference > 0) hit(20);
            if (difference < 0) hit(21);
            if (difference == 0) hit(22);

            deviation_difference =
                magnitude - ref_dev;

            if (deviation_difference > 0) hit(23);
            if (deviation_difference < 0) hit(24);
            if (deviation_difference == 0) hit(25);

            if (difference < 0 &&
                magnitude % 16 != 0)
                hit(26);

            // Integer division truncates toward zero.
            // Independent of RTL shift implementation.
            ref_mean =
                ref_mean + difference / 16;

            ref_dev =
                ref_dev + deviation_difference / 16;

        end

        if (old_fault && ref_fault)
            hit(28);

    endtask

    task automatic send_sample(input integer value);

        // Called at a falling edge; no extra active
        // clock cycles between consecutive samples.
        sample_x = 8'(value);

        golden_step(value);

        @(posedge clk);
        #1;

        samples++;
        compare_state();

        verify(
            ref_mean >= 0 && ref_mean <= 4080,
            "Mean outside valid range"
        );

        verify(
            ref_dev >= 0 && ref_dev <= 4080,
            "Deviation outside valid range"
        );

        @(negedge clk);

    endtask

    // ==========================================
    // SYSTEMVERILOG ASSERTIONS
    // ==========================================

    // Fault must remain latched until reset.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        FAULT |=> FAULT
    ) else $fatal(1, "Fault latch assertion");

    // Warmup counter must saturate.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.warmup_count == 31
        |=> dut.warmup_count == 31
    ) else $fatal(1, "Warmup saturation");

    // Seeded state must remain asserted.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.seeded |=> dut.seeded
    ) else $fatal(1, "Seeded latch");

    // Rail input must assert fault.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        (sample_x == 0 || sample_x == 255)
        |=> FAULT
    ) else $fatal(1, "Range fault assertion");

    // Outliers must freeze statistical state.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.outlier_event
        |=> $stable(dut.mean_q) &&
            $stable(dut.deviation_q)
    ) else $fatal(1, "Outlier freeze assertion");

    // Rail inputs must freeze statistical state.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.range_violation
        |=> $stable(dut.mean_q) &&
            $stable(dut.deviation_q)
    ) else $fatal(1, "Rail freeze assertion");

    // Third consecutive outlier sets fault.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.outlier_event &&
        dut.outlier_count >= 2
        |=> FAULT
    ) else $fatal(1, "Persistence assertion");

    // Normal seeded sample clears persistence.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.seeded &&
        !dut.range_violation &&
        !dut.outlier_event
        |=> dut.outlier_count == 0
    ) else $fatal(1, "Persistence reset assertion");

    // Persistence counter saturates on outliers.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.outlier_event &&
        dut.outlier_count == 3
        |=> dut.outlier_count == 3
    ) else $fatal(1, "Persistence saturation");

    // Mean must remain within ADC numerical range.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.mean_q <= 4080
    ) else $fatal(1, "Mean range assertion");

    // Deviation must remain within numerical range.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.deviation_q <= 4080
    ) else $fatal(1, "Deviation range assertion");

    // Rail samples must preserve persistence count.
    assert property (
        @(posedge clk) disable iff (!rst_n)
        dut.range_violation
        |=> $stable(dut.outlier_count)
    ) else $fatal(1, "Rail persistence assertion");

    // ==========================================
    // DIRECTED AND RANDOM REGRESSION
    // ==========================================

    initial begin

        coverage_names[0]  = "Reset";
        coverage_names[1]  = "Lower rail";
        coverage_names[2]  = "Upper rail";
        coverage_names[3]  = "Rail before seeding";
        coverage_names[4]  = "First valid sample";
        coverage_names[5]  = "Warmup active";
        coverage_names[6]  = "Warmup boundary";
        coverage_names[7]  = "Warmup complete";
        coverage_names[8]  = "Below threshold";
        coverage_names[9]  = "Equal threshold";
        coverage_names[10] = "Above threshold";
        coverage_names[11] = "Deviation below floor";
        coverage_names[12] = "Deviation equal floor";
        coverage_names[13] = "Deviation above floor";
        coverage_names[14] = "First outlier";
        coverage_names[15] = "Second outlier";
        coverage_names[16] = "Third outlier";
        coverage_names[17] = "Persistence saturation";
        coverage_names[18] = "Statistics frozen";
        coverage_names[19] = "Interrupted persistence";
        coverage_names[20] = "Positive mean update";
        coverage_names[21] = "Negative mean update";
        coverage_names[22] = "Zero mean update";
        coverage_names[23] = "Positive deviation update";
        coverage_names[24] = "Negative deviation update";
        coverage_names[25] = "Zero deviation update";
        coverage_names[26] = "Negative fractional rounding";
        coverage_names[27] = "Rail during persistence";
        coverage_names[28] = "Latched fault";
        coverage_names[29] = "Reset after fault";

        reset_model();

        $display("===== DIRECTED TESTS =====");

        // Constant baseline and threshold boundaries
        reset_design();

        repeat (40) send_sample(100);

        send_sample(104);
        send_sample(100);
        send_sample(99);
        send_sample(101);

        // Persistence and saturation
        reset_design();

        repeat (40) send_sample(100);

        send_sample(200);
        send_sample(100);

        repeat (6) send_sample(200);

        repeat (10) send_sample(100);

        // Rail samples before initialization
        reset_design();

        send_sample(0);
        send_sample(255);
        send_sample(100);

        repeat (40) send_sample(100);

        send_sample(200);
        send_sample(255);
        send_sample(200);

        // Positive and negative drift
        reset_design();

        for (i = 20; i < 230; i++)
            send_sample(i);

        for (i = 230; i > 20; i--)
            send_sample(i);

        // Alternating extremes during warmup
        reset_design();

        repeat (20) begin
            send_sample(1);
            send_sample(254);
        end

        // Exhaustive ADC input-code sweep
        reset_design();

        for (i = 0; i < 256; i++)
            send_sample(i);

        for (i = 255; i >= 0; i--)
            send_sample(i);

        $display("===== RANDOM REGRESSION =====");

        for (i = 0; i < RANDOM_SAMPLES; i++) begin

            // Periodically restart with a new baseline.
            if (i % 512 == 0) begin

                reset_design();

                baseline =
                    32 + next_random() % 192;

                repeat (40)
                    send_sample(baseline);

                mode = next_random() % 8;

            end

            random_value = next_random();

            case (mode)

                // Uniform ADC samples
                0: stimulus = random_value % 256;

                // Low-amplitude noise
                1: stimulus =
                    baseline + random_value % 7 - 3;

                // Positive drift
                2: stimulus =
                    baseline + (i % 128) / 4;

                // Negative drift
                3: stimulus =
                    baseline - (i % 128) / 4;

                // Bursts of outliers
                4: stimulus =
                    (i % 16 < 5) ?
                    baseline + 60 : baseline;

                // Intermittent rail failures
                5: stimulus =
                    (i % 17 == 0) ? 0 :
                    (i % 23 == 0) ? 255 :
                    baseline;

                // Alternating large deviations
                6: stimulus =
                    (i % 2 == 0) ?
                    baseline + 40 :
                    baseline - 40;

                // Constant signal
                default: stimulus = baseline;

            endcase

            if (stimulus < 0)
                stimulus = 0;

            if (stimulus > 255)
                stimulus = 255;

            send_sample(stimulus);

            if ((i + 1) % 100000 == 0)
                $display(
                    "Progress: %0d/%0d random samples",
                    i + 1, RANDOM_SAMPLES
                );

        end

        $display("===== FUNCTIONAL COVERAGE =====");

        covered = 0;

        for (j = 0; j < COVERAGE_BINS; j++) begin

            if (coverage_hits[j] > 0)
                covered++;

            $display(
                "%-32s : %0d %s",
                coverage_names[j],
                coverage_hits[j],
                coverage_hits[j] > 0 ?
                "COVERED" : "UNCOVERED"
            );

        end

        $display("===== FINAL SUMMARY =====");
        $display("Seed: %0d", RANDOM_SEED);
        $display("Samples: %0d", samples);
        $display("Checks: %0d", checks);
        $display("Resets: %0d", resets);
        $display("Failures: %0d", failures);

        $display(
            "Functional coverage: %0d/%0d (%0.2f%%)",
            covered, COVERAGE_BINS,
            100.0 * covered / COVERAGE_BINS
        );

        if (covered != COVERAGE_BINS)
            $fatal(1, "Functional coverage incomplete");

        if (failures != 0)
            $fatal(1, "Regression failed");

        $display("RESULT: FULL REGRESSION PASSED");

        $finish;

    end

endmodule
