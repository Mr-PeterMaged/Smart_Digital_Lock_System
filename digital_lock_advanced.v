/*
 * Module: digital_lock_advanced
 * Based on: 
 * - Lecture D7 (Flip-Flops & Registers)
 * - Lecture D8 (Counters)
 * - Lecture D9 (Finite State Machines - FSM)
 */
module digital_lock_advanced_tb;

module digital_lock_advanced (
    input wire clk,                 // System Clock
    input wire rst_n,               // Asynchronous Active Low Reset (Lecture D7)
    input wire [3:0] digit_in,      // User Input (Hex Keypad)
    input wire enter,               // Confirmation Button
    input wire prog_mode,           // Mode Select (Feature)
    
    output reg unlock,              // Output: Solenoid Control
    output reg error,               // Output: Red LED
    output reg freeze_led,          // Output: Alarm LED
    output reg [6:0] seg,           // 7-Segment Segments
    output reg [3:0] an             // 7-Segment Anodes
);

    // --- Internal Registers (Lecture D8) ---
    reg [15:0] current_password;    // 16-bit Register to store Password
    reg [15:0] entered_pass;        // 16-bit Register for User Input
    reg [1:0]  wrong_tries;         // 2-bit Counter for Security (Lecture D8)
    reg [31:0] freeze_timer;        // Counter for Freeze Duration

    // --- FSM States Definition (Lecture D9 - State Encoding) ---
    // We used 'localparam' as recommended for State Machines
    localparam IDLE      = 4'd0;
    localparam READ_1    = 4'd1;
    localparam READ_2    = 4'd2;
    localparam READ_3    = 4'd3;
    localparam CHECK     = 4'd5;    // Compare State
    localparam FREEZE    = 4'd6;    // Security State
    
    localparam PROG_1    = 4'd7;    // Programming States
    localparam PROG_2    = 4'd8;
    localparam PROG_3    = 4'd9;
    localparam SAVE_PASS = 4'd10; 

    reg [3:0] state, next_state;    // Current State & Next State Signals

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
            entered_pass <= 0;
            wrong_tries <= 0;
            freeze_timer <= 0;
        end else begin
            // Synchronous State Transition
            state <= next_state;

            // Data Path Logic (Registers & Counters - Lecture D8)
            if (enter) begin
                case (state)
                    IDLE:   entered_pass[15:12] <= digit_in; 
                    READ_1: entered_pass[11:8]  <= digit_in; 
                    READ_2: entered_pass[7:4]   <= digit_in; 
                    READ_3: entered_pass[3:0]   <= digit_in; 
                    
                    PROG_1: entered_pass[11:8]  <= digit_in; 
                    PROG_2: entered_pass[7:4]   <= digit_in; 
                    PROG_3: entered_pass[3:0]   <= digit_in; 
                endcase
            end

            // Save New Password
            if (state == SAVE_PASS) begin
                current_password <= entered_pass;
                wrong_tries <= 0; 
            end

            // Timer Counter
            if (state == FREEZE)
                freeze_timer <= freeze_timer + 1;
            else
                freeze_timer <= 0;

            // Error Counter
            if (state == CHECK) begin
                if (entered_pass != current_password) begin
                    if (wrong_tries < 3) 
                        wrong_tries <= wrong_tries + 1;
                end else begin
                    wrong_tries <= 0; 
                end
            end
        end
    end

    // -----------------------------------------------------------------
    // Part 2: Combinational Logic (Next State Logic)
    // Reference: Lecture D9 (Finite State Machine Design)
    // -----------------------------------------------------------------
    always @(*) begin
        // Default assignments to prevent Latches (Lecture D7 warning)
        next_state = state;
        unlock = 0;
        error = 0;
        freeze_led = 0;

        case (state)
            IDLE: begin
                if (enter) begin
                    if (prog_mode) next_state = PROG_1; 
                    else next_state = READ_1;           
                end
            end
            
            // Sequence Detector Logic (Similar to "Sequence Detector" in Lecture D9)
            READ_1: if (enter) next_state = READ_2;
            READ_2: if (enter) next_state = READ_3;
            READ_3: if (enter) next_state = CHECK; 

            PROG_1: if (enter) next_state = PROG_2;
            PROG_2: if (enter) next_state = PROG_3;
            PROG_3: if (enter) next_state = SAVE_PASS; 

            CHECK: begin
                if (entered_pass == current_password) begin
                    unlock = 1;
                    next_state = IDLE;
                end else begin
                    error = 1;
                    if (wrong_tries >= 2) 
                        next_state = FREEZE;
                    else
                        next_state = IDLE;
                end
            end

            SAVE_PASS: next_state = IDLE; 

            FREEZE: begin
                freeze_led = 1; 
                if (freeze_timer >= 100) 
                    next_state = IDLE;
            end
            
            default: next_state = IDLE;
        endcase
    end

    // -----------------------------------------------------------------
    // Part 3: Display Controller (Output Logic)
    // -----------------------------------------------------------------
    reg [1:0] scan_count;
    always @(posedge clk) scan_count <= scan_count + 1; // 2-bit Counter

    always @(*) begin
        // Anode Selector
        case (scan_count)
            2'b00: an = 4'b0111; 
            2'b01: an = 4'b1011;
            2'b10: an = 4'b1101;
            2'b11: an = 4'b1110; 
        endcase

        // Decoder Logic
        if (unlock) begin
            case (scan_count)
                2'b00: seg = SEG_O;
                2'b01: seg = SEG_P;
                2'b10: seg = SEG_E;
                2'b11: seg = SEG_N;
            endcase
        end else if (error || state == FREEZE) begin
            case (scan_count)
                2'b00: seg = SEG_E;
                2'b01: seg = SEG_R;
                2'b10: seg = SEG_R;
                2'b11: seg = SEG_OFF;
            endcase
        end else begin
            seg = SEG_DASH; 
        end
    end

endmodule