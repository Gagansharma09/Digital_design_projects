// ============================================================================
// sentinel_all.v - SENTINEL-lite spec v0.2 (4 channels, squarer-free |signed_difference| detector)
// Plain Verilog-2001 (works in Icarus Verilog and Yosys).
//
//   sentinel_next : combinational next-state of ONE channel word  (written once)
//   sentinel_core : round-robin state storage around sentinel_next
//                     STATE_ARCHITECTURE=0  addressed registers + 4:1 read mux
//                     STATE_ARCHITECTURE=1  circular "state state_ring" (no read mux, hold-mux only at head)
//   sentinel_top  : core with hard-wired configuration  (use this for cell counting)
//
// Samples must be presented in channel order 0,1,2,3,0,1,... (internal pointer).
// One sample may be accepted every clock; state updates at the clock edge.
//
// Spec (see sentinel_golden.py):
//   extended_sample = input_sample<<FRACTIONAL_BIT_WIDTH ; signed_difference = extended_sample-mean_estimate ; absolute_difference = |signed_difference| ; outlier_threshold = k*max(deviation_estimate,floor), k=(3,4,5,6)[THRESHOLD_MULTIPLIER_SELECT]
//   outlier_detected = absolute_difference>outlier_threshold & !warmup_active ; mean_estimate += rtz(signed_difference>>EMA_SHIFT_AMOUNT) ; deviation_estimate += rtz((absolute_difference-deviation_estimate)>>EMA_SHIFT_AMOUNT)   (skipped if frozen)
// ============================================================================
// ----------------------------------------------------------------------------
// Per-channel next-state logic
// State word layout (LSB first):
//   mean_estimate[FIXED_POINT_BIT_WIDTH] | deviation_estimate[FIXED_POINT_BIT_WIDTH] | outlier_count[4] | clear_count[4] | initialized | fault_active | sticky_flags[4] {step_detected,flat,range,persistent_outlier}
//   | (ENABLE_FLATLINE_DETECTION) previous_sample[SAMPLE_BIT_WIDTH] | flatline_count[FLATLINE_COUNTER_BIT_WIDTH]
// ----------------------------------------------------------------------------
`timescale 1ns/1ps
module sentinel_top #(
    parameter SAMPLE_BIT_WIDTH = 8,
    parameter FRACTIONAL_BIT_WIDTH = 4,
    parameter STATE_ARCHITECTURE = 0,
    parameter ENABLE_FLATLINE_DETECTION = 0,
    parameter FLATLINE_COUNTER_BIT_WIDTH = 6,
    parameter EMA_SHIFT_AMOUNT = 4,
    parameter THRESHOLD_MULTIPLIER_SELECT = 1,
    parameter MINIMUM_DEVIATION_CODES = 1,
    parameter WARMUP_ROUNDS = 31,
    parameter OUTLIER_PERSISTENCE_THRESHOLD = 3,
    parameter STEP_DETECTION_THRESHOLD = 15,
    parameter FAULT_CLEAR_THRESHOLD = 8,
    parameter FREEZE_ON_OUTLIER = 1,
    parameter ENABLE_RANGE_DETECTION = 1,
    parameter FLATLINE_DETECTION_THRESHOLD = 0,
    parameter CHANNEL_ENABLE_MASK = 15
) (
    input  wire          clk,
    input  wire          rst_n,
    input  wire          sample_valid,
    input  wire [SAMPLE_BIT_WIDTH-1:0] sample_x,
    output wire [3:0]    STATUS,
    output wire          ANY_FAULT
);
localparam FIXED_POINT_BIT_WIDTH     = SAMPLE_BIT_WIDTH + FRACTIONAL_BIT_WIDTH;
localparam FLATLINE_STATE_BIT_WIDTH = (ENABLE_FLATLINE_DETECTION ? (SAMPLE_BIT_WIDTH + FLATLINE_COUNTER_BIT_WIDTH) : 0);
localparam STATE_WORD_BIT_WIDTH    = 2*FIXED_POINT_BIT_WIDTH + 14 + FLATLINE_STATE_BIT_WIDTH;
localparam [2:0]     EMA_SHIFT_CONFIG     = EMA_SHIFT_AMOUNT;
localparam [1:0]     MULTIPLIER_SELECT_CONFIG    = THRESHOLD_MULTIPLIER_SELECT;
localparam [FIXED_POINT_BIT_WIDTH-1:0]   DEVIATION_FLOOR_CONFIG = MINIMUM_DEVIATION_CODES << FRACTIONAL_BIT_WIDTH;
localparam [3:0]     PERSISTENCE_THRESHOLD_CONFIG     = OUTLIER_PERSISTENCE_THRESHOLD;
localparam [3:0]     STEP_THRESHOLD_CONFIG     = STEP_DETECTION_THRESHOLD;
localparam [3:0]     CLEAR_THRESHOLD_CONFIG     = FAULT_CLEAR_THRESHOLD;
localparam [FLATLINE_COUNTER_BIT_WIDTH-1:0] FLATLINE_THRESHOLD_CONFIG    = FLATLINE_DETECTION_THRESHOLD;
localparam [4:0]     WARMUP_CONFIG  = WARMUP_ROUNDS;
localparam [3:0]     CHANNEL_ENABLE_CONFIG    = CHANNEL_ENABLE_MASK;
wire [STATE_WORD_BIT_WIDTH-1:0] unused_debug_word;
wire [1:0]    unused_debug_channel;
sentinel_core #(.SAMPLE_BIT_WIDTH(SAMPLE_BIT_WIDTH), .FRACTIONAL_BIT_WIDTH(FRACTIONAL_BIT_WIDTH), .STATE_ARCHITECTURE(STATE_ARCHITECTURE), .ENABLE_FLATLINE_DETECTION(ENABLE_FLATLINE_DETECTION), .FLATLINE_COUNTER_BIT_WIDTH(FLATLINE_COUNTER_BIT_WIDTH)) u_core (
    .clk(clk), .rst_n(rst_n), .sample_valid(sample_valid), .sample_x(sample_x),
    .config_channel_enable(CHANNEL_ENABLE_CONFIG), .config_ema_shift(EMA_SHIFT_CONFIG), .config_multiplier_select(MULTIPLIER_SELECT_CONFIG), .config_deviation_floor(DEVIATION_FLOOR_CONFIG),
    .config_persistence_threshold(PERSISTENCE_THRESHOLD_CONFIG), .config_step_threshold(STEP_THRESHOLD_CONFIG), .config_clear_threshold(CLEAR_THRESHOLD_CONFIG),
    .config_freeze_on_outlier(FREEZE_ON_OUTLIER != 0), .config_range_enable(ENABLE_RANGE_DETECTION != 0),
    .config_flatline_threshold(FLATLINE_THRESHOLD_CONFIG), .config_warmup_rounds(WARMUP_CONFIG),
    .status(STATUS), .any_fault(ANY_FAULT),
    .dbg_word(unused_debug_word), .dbg_ch(unused_debug_channel));
endmodule

module sentinel_next #(
    parameter SAMPLE_BIT_WIDTH = 8,
    parameter FRACTIONAL_BIT_WIDTH = 4,
    parameter ENABLE_FLATLINE_DETECTION = 0,
    parameter FLATLINE_COUNTER_BIT_WIDTH = 6,
    parameter FIXED_POINT_BIT_WIDTH = SAMPLE_BIT_WIDTH + FRACTIONAL_BIT_WIDTH,
    parameter FLATLINE_STATE_BIT_WIDTH = (ENABLE_FLATLINE_DETECTION ? (SAMPLE_BIT_WIDTH + FLATLINE_COUNTER_BIT_WIDTH) : 0),
    parameter STATE_WORD_BIT_WIDTH = 2*FIXED_POINT_BIT_WIDTH + 14 + FLATLINE_STATE_BIT_WIDTH
) (
    input  wire [STATE_WORD_BIT_WIDTH-1:0]  current_state_word,
    input  wire [SAMPLE_BIT_WIDTH-1:0]  input_sample,
    input  wire           warmup_active,
    input  wire           channel_enabled,
    input  wire [2:0]     config_ema_shift,
    input  wire [1:0]     config_multiplier_select,
    input  wire [FIXED_POINT_BIT_WIDTH-1:0]   config_deviation_floor,
    input  wire [3:0]     config_persistence_threshold,
    input  wire [3:0]     config_step_threshold,
    input  wire [3:0]     config_clear_threshold,
    input  wire           config_freeze_on_outlier,
    input  wire           config_range_enable,
    input  wire [FLATLINE_COUNTER_BIT_WIDTH-1:0] config_flatline_threshold,
    output wire [STATE_WORD_BIT_WIDTH-1:0]  next_state_word,
    output wire           fault_bit
);
localparam STATE_PADDING_BIT_WIDTH = SAMPLE_BIT_WIDTH + FLATLINE_COUNTER_BIT_WIDTH;
// unpack (zero padded so the flat fields exist even when ENABLE_FLATLINE_DETECTION=0)
wire [STATE_WORD_BIT_WIDTH+STATE_PADDING_BIT_WIDTH-1:0] padded_state_word = {{STATE_PADDING_BIT_WIDTH{1'b0}}, current_state_word};
wire [FIXED_POINT_BIT_WIDTH-1:0]   mean_estimate     = padded_state_word[FIXED_POINT_BIT_WIDTH-1:0];
wire [FIXED_POINT_BIT_WIDTH-1:0]   deviation_estimate      = padded_state_word[2*FIXED_POINT_BIT_WIDTH-1:FIXED_POINT_BIT_WIDTH];
wire [3:0]     outlier_count     = padded_state_word[2*FIXED_POINT_BIT_WIDTH+3:2*FIXED_POINT_BIT_WIDTH];
wire [3:0]     clear_count  = padded_state_word[2*FIXED_POINT_BIT_WIDTH+7:2*FIXED_POINT_BIT_WIDTH+4];
wire           initialized = padded_state_word[2*FIXED_POINT_BIT_WIDTH+8];
wire           fault_active  = padded_state_word[2*FIXED_POINT_BIT_WIDTH+9];
wire [3:0]     sticky_flags = padded_state_word[2*FIXED_POINT_BIT_WIDTH+13:2*FIXED_POINT_BIT_WIDTH+10];
wire [SAMPLE_BIT_WIDTH-1:0]  previous_sample   = padded_state_word[2*FIXED_POINT_BIT_WIDTH+14 +: SAMPLE_BIT_WIDTH];
wire [FLATLINE_COUNTER_BIT_WIDTH-1:0] flatline_count   = padded_state_word[2*FIXED_POINT_BIT_WIDTH+14+SAMPLE_BIT_WIDTH +: FLATLINE_COUNTER_BIT_WIDTH];
// deviation
wire [FIXED_POINT_BIT_WIDTH-1:0]   extended_sample  = {input_sample, {FRACTIONAL_BIT_WIDTH{1'b0}}};
wire [FIXED_POINT_BIT_WIDTH:0]     signed_difference   = {1'b0, extended_sample} - {1'b0, mean_estimate};          // two's complement, FIXED_POINT_BIT_WIDTH+1 bits
wire           difference_negative = signed_difference[FIXED_POINT_BIT_WIDTH];
wire [FIXED_POINT_BIT_WIDTH:0]     absolute_difference_extended = difference_negative ? (~signed_difference + 1'b1) : signed_difference;
wire [FIXED_POINT_BIT_WIDTH-1:0]   absolute_difference  = absolute_difference_extended[FIXED_POINT_BIT_WIDTH-1:0];
// range check (LO = 0, HI = all ones)
wire range_fault = (config_range_enable != 1'b0) && ((input_sample == {SAMPLE_BIT_WIDTH{1'b0}}) || (&input_sample));
// threshold = k * max(deviation_estimate, floor), k = 3,4,5,6 by shifts/adds
wire [FIXED_POINT_BIT_WIDTH-1:0]   selected_deviation = (deviation_estimate > config_deviation_floor) ? deviation_estimate : config_deviation_floor;
wire [FIXED_POINT_BIT_WIDTH+2:0]   extended_deviation   = {3'b000, selected_deviation};
wire [FIXED_POINT_BIT_WIDTH+2:0]   threshold_term_one   = (config_multiplier_select == 2'd0) ? (extended_deviation << 1) : (extended_deviation << 2);
wire [FIXED_POINT_BIT_WIDTH+2:0]   threshold_term_two   = (config_multiplier_select == 2'd1) ? {(FIXED_POINT_BIT_WIDTH+3){1'b0}} :
(config_multiplier_select == 2'd3) ? (extended_deviation << 1) : extended_deviation;
wire [FIXED_POINT_BIT_WIDTH+2:0]   outlier_threshold  = threshold_term_one + threshold_term_two;
wire           exceeds_threshold = ({3'b000, absolute_difference} > outlier_threshold);
// outlier_detected / policy
wire           evaluation_enabled    = channel_enabled & ~range_fault & initialized;
wire           outlier_detected = evaluation_enabled & exceeds_threshold & ~warmup_active;
wire [3:0]     incremented_outlier_count  = (&outlier_count) ? outlier_count : outlier_count + 4'd1;
wire           persistent_outlier = outlier_detected & (incremented_outlier_count >= config_persistence_threshold);
wire           step_detected    = outlier_detected & (config_step_threshold != 4'd0) & (incremented_outlier_count >= config_step_threshold);
wire           update_enabled     = evaluation_enabled & (outlier_detected ? (~step_detected & ~config_freeze_on_outlier) : 1'b1);
// flatline tracker (non-range samples only)
wire           same_sample      = initialized & (input_sample == previous_sample);
wire [FLATLINE_COUNTER_BIT_WIDTH-1:0] incremented_flatline_count  = (&flatline_count) ? flatline_count : flatline_count + 1'b1;
wire [FLATLINE_COUNTER_BIT_WIDTH-1:0] next_flatline_count = same_sample ? incremented_flatline_count : {FLATLINE_COUNTER_BIT_WIDTH{1'b0}};
wire           flatline_detected  = (ENABLE_FLATLINE_DETECTION != 0) & channel_enabled & ~range_fault & initialized &
(config_flatline_threshold != {FLATLINE_COUNTER_BIT_WIDTH{1'b0}}) & (next_flatline_count >= config_flatline_threshold);
// EMA updates (round toward zero)
wire [FIXED_POINT_BIT_WIDTH-1:0]   mean_update_step    = absolute_difference >> config_ema_shift;
wire [FIXED_POINT_BIT_WIDTH-1:0]   updated_mean = difference_negative ? (mean_estimate - mean_update_step) : (mean_estimate + mean_update_step);
wire           deviation_increasing     = (absolute_difference >= deviation_estimate);
wire [FIXED_POINT_BIT_WIDTH-1:0]   absolute_deviation_error  = deviation_increasing ? (absolute_difference - deviation_estimate) : (deviation_estimate - absolute_difference);
wire [FIXED_POINT_BIT_WIDTH-1:0]   deviation_update_step    = absolute_deviation_error >> config_ema_shift;
wire [FIXED_POINT_BIT_WIDTH-1:0]   updated_deviation  = deviation_increasing ? (deviation_estimate + deviation_update_step) : (deviation_estimate - deviation_update_step);
// fault_active bookkeeping
wire           set_fault = channel_enabled & (range_fault | flatline_detected | persistent_outlier);
wire [3:0]     incremented_clear_count = (&clear_count) ? clear_count : clear_count + 4'd1;
reg  [FIXED_POINT_BIT_WIDTH-1:0]   next_mean, next_deviation;
reg  [3:0]     next_outlier_count, next_clear_count, next_sticky_flags;
reg            next_initialized, next_fault;
reg  [SAMPLE_BIT_WIDTH-1:0]  next_previous_sample;
reg  [FLATLINE_COUNTER_BIT_WIDTH-1:0] next_flatline_counter;
always @* begin
    next_mean = mean_estimate; next_deviation = deviation_estimate; next_outlier_count = outlier_count; next_clear_count = clear_count; next_sticky_flags = sticky_flags;
    next_initialized = initialized; next_fault = fault_active; next_previous_sample = previous_sample; next_flatline_counter = flatline_count;
    if (channel_enabled) begin
        if (!range_fault) begin
            if (!initialized) begin
                next_mean = extended_sample; next_deviation = config_deviation_floor; next_outlier_count = 4'd0; next_initialized = 1'b1;
            end else begin
                next_outlier_count = outlier_detected ? (step_detected ? 4'd0 : incremented_outlier_count) : 4'd0;
                if (step_detected) next_mean = extended_sample;
                if (update_enabled) begin next_mean = updated_mean; next_deviation = updated_deviation; end
            end
            if (ENABLE_FLATLINE_DETECTION != 0) begin next_previous_sample = input_sample; next_flatline_counter = next_flatline_count; end
        end
        if (set_fault) begin
            next_fault = 1'b1; next_clear_count = 4'd0;
        end else if (outlier_detected) begin
            next_clear_count = 4'd0;
        end else begin
            next_clear_count = incremented_clear_count;
            if (fault_active && (incremented_clear_count >= config_clear_threshold)) next_fault = 1'b0;
        end
        next_sticky_flags = sticky_flags | {step_detected, flatline_detected, range_fault, persistent_outlier};
    end
end
wire [STATE_WORD_BIT_WIDTH+STATE_PADDING_BIT_WIDTH-1:0] packed_next_state = {next_flatline_counter, next_previous_sample, next_sticky_flags, next_fault, next_initialized,
next_clear_count, next_outlier_count, next_deviation, next_mean};
assign next_state_word      = packed_next_state[STATE_WORD_BIT_WIDTH-1:0];
assign fault_bit = channel_enabled & next_fault;
endmodule

// ----------------------------------------------------------------------------
// Core: round-robin pointer, warmup_active-up round counter, status flops, state storage
// ----------------------------------------------------------------------------
module sentinel_core #(
    parameter SAMPLE_BIT_WIDTH = 8,
    parameter FRACTIONAL_BIT_WIDTH = 4,
    parameter STATE_ARCHITECTURE = 0,                // 0 = addressed registers, 1 = state state_ring
    parameter ENABLE_FLATLINE_DETECTION = 0,
    parameter FLATLINE_COUNTER_BIT_WIDTH = 6,
    parameter FIXED_POINT_BIT_WIDTH = SAMPLE_BIT_WIDTH + FRACTIONAL_BIT_WIDTH,
    parameter FLATLINE_STATE_BIT_WIDTH = (ENABLE_FLATLINE_DETECTION ? (SAMPLE_BIT_WIDTH + FLATLINE_COUNTER_BIT_WIDTH) : 0),
    parameter STATE_WORD_BIT_WIDTH = 2*FIXED_POINT_BIT_WIDTH + 14 + FLATLINE_STATE_BIT_WIDTH
) (
    input  wire           clk,
    input  wire           rst_n,
    input  wire           sample_valid,
    input  wire [SAMPLE_BIT_WIDTH-1:0]  sample_x,
    input  wire [3:0]     config_channel_enable,
    input  wire [2:0]     config_ema_shift,
    input  wire [1:0]     config_multiplier_select,
    input  wire [FIXED_POINT_BIT_WIDTH-1:0]   config_deviation_floor,
    input  wire [3:0]     config_persistence_threshold,
    input  wire [3:0]     config_step_threshold,
    input  wire [3:0]     config_clear_threshold,
    input  wire           config_freeze_on_outlier,
    input  wire           config_range_enable,
    input  wire [FLATLINE_COUNTER_BIT_WIDTH-1:0] config_flatline_threshold,
    input  wire [4:0]     config_warmup_rounds,
    output wire [3:0]     status,
    output wire           any_fault,
    output wire [STATE_WORD_BIT_WIDTH-1:0]  dbg_word,    // most recently processed channel word (simulation aid)
    output wire [1:0]     dbg_ch
);
reg  [1:0] channel_index;
reg  [4:0] warmup_round_count;
reg  [3:0] fault_status_register;
wire       warmup_active   = (warmup_round_count < config_warmup_rounds);
wire       current_channel_enabled = config_channel_enable[channel_index];
wire [STATE_WORD_BIT_WIDTH-1:0] selected_state_word;
wire [STATE_WORD_BIT_WIDTH-1:0] next_state_word;
wire          fault_bit;
sentinel_next #(.SAMPLE_BIT_WIDTH(SAMPLE_BIT_WIDTH), .FRACTIONAL_BIT_WIDTH(FRACTIONAL_BIT_WIDTH), .ENABLE_FLATLINE_DETECTION(ENABLE_FLATLINE_DETECTION), .FLATLINE_COUNTER_BIT_WIDTH(FLATLINE_COUNTER_BIT_WIDTH)) u_next (
    .current_state_word(selected_state_word), .input_sample(sample_x), .warmup_active(warmup_active), .channel_enabled(current_channel_enabled),
    .config_ema_shift(config_ema_shift), .config_multiplier_select(config_multiplier_select), .config_deviation_floor(config_deviation_floor), .config_persistence_threshold(config_persistence_threshold),
    .config_step_threshold(config_step_threshold), .config_clear_threshold(config_clear_threshold), .config_freeze_on_outlier(config_freeze_on_outlier),
    .config_range_enable(config_range_enable), .config_flatline_threshold(config_flatline_threshold),
    .next_state_word(next_state_word), .fault_bit(fault_bit));
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            channel_index <= 2'd0; warmup_round_count <= 5'd0; fault_status_register <= 4'd0;
        end else if (sample_valid) begin
            channel_index <= channel_index + 2'd1;
            if (channel_index == 2'd3 && warmup_round_count != 5'd31) warmup_round_count <= warmup_round_count + 5'd1;
            fault_status_register[channel_index] <= fault_bit;
        end
    end
    assign status    = fault_status_register;
    assign any_fault = |fault_status_register;
    assign dbg_ch    = channel_index - 2'd1;
    generate
        if (STATE_ARCHITECTURE == 0) begin : addressed_registers
            reg [STATE_WORD_BIT_WIDTH-1:0] channel_zero_state, channel_one_state, channel_two_state, channel_three_state;
            assign selected_state_word = (channel_index == 2'd0) ? channel_zero_state : (channel_index == 2'd1) ? channel_one_state :
            (channel_index == 2'd2) ? channel_two_state : channel_three_state;
            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    channel_zero_state <= {STATE_WORD_BIT_WIDTH{1'b0}}; channel_one_state <= {STATE_WORD_BIT_WIDTH{1'b0}}; channel_two_state <= {STATE_WORD_BIT_WIDTH{1'b0}}; channel_three_state <= {STATE_WORD_BIT_WIDTH{1'b0}};
                end else if (sample_valid) begin
                    case (channel_index)
                        2'd0: channel_zero_state <= next_state_word;
                        2'd1: channel_one_state <= next_state_word;
                        2'd2: channel_two_state <= next_state_word;
                        default: channel_three_state <= next_state_word;
                    endcase
                end
            end
            wire [1:0] previous_channel_index = channel_index - 2'd1;
            assign dbg_word = (previous_channel_index == 2'd0) ? channel_zero_state : (previous_channel_index == 2'd1) ? channel_one_state :
            (previous_channel_index == 2'd2) ? channel_two_state : channel_three_state;
        end else begin : circular_state_ring
            reg [4*STATE_WORD_BIT_WIDTH-1:0] state_ring;
            assign selected_state_word = state_ring[STATE_WORD_BIT_WIDTH-1:0];
            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) state_ring <= {(4*STATE_WORD_BIT_WIDTH){1'b0}};
                else if (sample_valid) state_ring <= {next_state_word, state_ring[4*STATE_WORD_BIT_WIDTH-1:STATE_WORD_BIT_WIDTH]};
            end
            assign dbg_word = state_ring[4*STATE_WORD_BIT_WIDTH-1 -: STATE_WORD_BIT_WIDTH];
        end
    endgenerate
endmodule

// ----------------------------------------------------------------------------
// Top with hard-wired configuration (cell-count reference)
// ----------------------------------------------------------------------------
