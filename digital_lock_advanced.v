/*
 * Module: digital_lock_advanced
 * Based on:
 * - Lecture D7 (Flip-Flops & Registers)
 * - Lecture D8 (Counters)
 * - Lecture D9 (Finite State Machines - FSM)
 */

module digital_lock_advanced #(
    parameter HOLD_CYCLES   = 8,    // How long "OPEn" / "Err" stays (clock cycles)
    parameter FREEZE_CYCLES = 100   // Lockout duration (clock cycles)
) (
    input wire clk,                 // System Clock
    input wire rst_n,               // Asynchronous Active Low Reset (Lecture D7)
    input wire [3:0] digit_in,      // User Input (Hex Keypad)
    input wire enter,               // Confirmation Button
    input wire prog_mode,           // Mode Select (Feature)

    output reg unlock,              // Output: Solenoid Control
    output reg error,               // Output: Red LED
    output reg freeze_led,          // Output: Alarm LED
    output reg [6:0] seg,           // 7-Segment Segments (active low)
    output reg [3:0] an             // 7-Segment Anodes (active low)
);

    // --- Internal Registers (Lecture D8) ---
    reg [15:0] current_password;    // 16-bit Register to store Password
    reg [15:0] entered_pass;        // 16-bit Register for User Input
    reg [1:0]  wrong_tries;         // 2-bit Counter for Security (Lecture D8)
    reg [31:0] timer;               // Time spent in the current state
    reg        enter_prev;          // Value of 'enter' in the previous cycle
    reg [1:0]  scan_count;          // Display digit selector

    // --- FSM States Definition (Lecture D9 - State Encoding) ---
    // We used 'localparam' as recommended for State Machines
    localparam IDLE      = 4'd0;
    localparam READ_1    = 4'd1;
    localparam READ_2    = 4'd2;
    localparam READ_3    = 4'd3;
    localparam CHECK     = 4'd4;    // Compare State
    localparam UNLOCKED  = 4'd5;    // Door is open
    localparam WRONG     = 4'd6;    // Wrong password
    localparam FREEZE    = 4'd7;    // Security State
    localparam PROG_1    = 4'd8;    // Programming States
    localparam PROG_2    = 4'd9;
    localparam PROG_3    = 4'd10;
    localparam SAVE_PASS = 4'd11;

    reg [3:0] state, next_state;    // Current State & Next State Signals

    // One-cycle pulse per button press, however long the button is held
    wire enter_pulse = enter & ~enter_prev;

    // --- 7-Segment Encoding Parameters ---
    localparam SEG_O = 7'b1000000;
    localparam SEG_P = 7'b0001100;
    localparam SEG_E = 7'b0000110;
    localparam SEG_N = 7'b0101011;
    localparam SEG_R = 7'b0101111;
    localparam SEG_DASH = 7'b0111111;
    localparam SEG_OFF  = 7'b1111111;

    // -----------------------------------------------------------------
    // Part 1: Sequential Logic (State Memory & Data Path)
    // Reference: Lecture D7 (Slide on D Flip-Flop with Async Reset)
    // -----------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            // Asynchronous Reset Logic
            state <= IDLE;
            current_password <= 16'h1234; // Default Password
            entered_pass <= 16'h0000;
            wrong_tries <= 2'd0;
            timer <= 32'd0;
            enter_prev <= 1'b0;
            scan_count <= 2'd0;
        end else begin
            // Synchronous State Transition
            state <= next_state;
            enter_prev <= enter;
            scan_count <= scan_count + 2'd1;

            // Timer: restarts every time the state changes
            if (state != next_state)
                timer <= 32'd0;
            else
                timer <= timer + 32'd1;

            // Data Path Logic (Registers & Counters - Lecture D8)
            if (enter_pulse) begin
                case (state)
                    IDLE:    entered_pass[15:12] <= digit_in;
                    READ_1:  entered_pass[11:8]  <= digit_in;
                    READ_2:  entered_pass[7:4]   <= digit_in;
                    READ_3:  entered_pass[3:0]   <= digit_in;

                    PROG_1:  entered_pass[11:8]  <= digit_in;
                    PROG_2:  entered_pass[7:4]   <= digit_in;
                    PROG_3:  entered_pass[3:0]   <= digit_in;
                    default: ;
                endcase
            end

            // Save New Password
            if (state == SAVE_PASS) begin
                current_password <= entered_pass;
                wrong_tries <= 2'd0;
            end

            // Error Counter
            if (state == CHECK) begin
                if (entered_pass == current_password)
                    wrong_tries <= 2'd0;
                else if (wrong_tries < 2'd3)
                    wrong_tries <= wrong_tries + 2'd1;
            end

            // A finished lockout gives the user 3 new tries
            if (state == FREEZE && next_state == IDLE)
                wrong_tries <= 2'd0;
        end
    end

    // -----------------------------------------------------------------
    // Part 2: Combinational Logic (Next State & Outputs)
    // Reference: Lecture D9 (Finite State Machine Design)
    // -----------------------------------------------------------------
    always @(*) begin
        // Default assignments to prevent Latches (Lecture D7 warning)
        next_state = state;
        unlock = 1'b0;
        error = 1'b0;
        freeze_led = 1'b0;

        case (state)
            IDLE: begin
                if (enter_pulse) begin
                    if (prog_mode) next_state = PROG_1;
                    else next_state = READ_1;
                end
            end

            // Sequence Detector Logic (Similar to "Sequence Detector" in Lecture D9)
            READ_1: if (enter_pulse) next_state = READ_2;
            READ_2: if (enter_pulse) next_state = READ_3;
            READ_3: if (enter_pulse) next_state = CHECK;

            PROG_1: if (enter_pulse) next_state = PROG_2;
            PROG_2: if (enter_pulse) next_state = PROG_3;
            PROG_3: if (enter_pulse) next_state = SAVE_PASS;

            CHECK: begin
                if (entered_pass == current_password)
                    next_state = UNLOCKED;
                else
                    next_state = WRONG;
            end

            UNLOCKED: begin
                unlock = 1'b1;
                if (timer >= HOLD_CYCLES - 1)
                    next_state = IDLE;
            end

            WRONG: begin
                error = 1'b1;
                if (timer >= HOLD_CYCLES - 1) begin
                    if (wrong_tries == 2'd3)
                        next_state = FREEZE;
                    else
                        next_state = IDLE;
                end
            end

            SAVE_PASS: next_state = IDLE;

            FREEZE: begin
                freeze_led = 1'b1;
                if (timer >= FREEZE_CYCLES - 1)
                    next_state = IDLE;
            end

            default: next_state = IDLE;
        endcase
    end

    // -----------------------------------------------------------------
    // Part 3: Display Controller (Output Logic)
    // -----------------------------------------------------------------
    always @(*) begin
        // Anode Selector
        case (scan_count)
            2'b00:   an = 4'b0111;
            2'b01:   an = 4'b1011;
            2'b10:   an = 4'b1101;
            default: an = 4'b1110;
        endcase

        // Decoder Logic
        if (unlock) begin                           // "OPEn"
            case (scan_count)
                2'b00:   seg = SEG_O;
                2'b01:   seg = SEG_P;
                2'b10:   seg = SEG_E;
                default: seg = SEG_N;
            endcase
        end else if (error || freeze_led) begin     // "Err "
            case (scan_count)
                2'b00:   seg = SEG_E;
                2'b01:   seg = SEG_R;
                2'b10:   seg = SEG_R;
                default: seg = SEG_OFF;
            endcase
        end else begin                              // "----"
            seg = SEG_DASH;
        end
    end

endmodule
