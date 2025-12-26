`timescale 1ns / 1ps
/*
 * Module: digital_lock_advanced_tb
 * Purpose: Verification of the Digital Lock System
 * Based on: 
 * - Lecture D7 (Simulation & Testbenches)
 * - Lecture D9 (Verifying FSM Transitions)
 */

module digital_lock_advanced_tb;

    // --- Signal Definitions (Lecture D7) ---
    // Inputs are defined as 'reg' because we drive them in 'initial' block
    reg clk;
    reg rst_n;
    reg [3:0] digit_in;
    reg enter;
    reg prog_mode;

    // Outputs are defined as 'wire' because they are driven by the UUT
    wire unlock;
    wire error;
    wire freeze_led;
    wire [6:0] seg;
    wire [3:0] an;

    // --- Unit Under Test (UUT) Instantiation ---
    // Connecting testbench signals to the design ports
    digital_lock_advanced uut (
        .clk(clk),
        .rst_n(rst_n),
        .digit_in(digit_in),
        .enter(enter),
        .prog_mode(prog_mode),
        .unlock(unlock),
        .error(error),
        .freeze_led(freeze_led),
        .seg(seg),
        .an(an)
    );

    // --- Clock Generation (Lecture D7) ---
    // Generating a periodic clock signal (Period = 10ns)
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // --- Simulation Monitor (Optional Debugging) ---
    // Prints changes to the console (Transcript)
    initial begin
        $monitor("Time=%0t | State inputs: In=%h Enter=%b | Outputs: Unlock=%b Error=%b Freeze=%b",
                 $time, digit_in, enter, unlock, error, freeze_led);
    end

    // --- Helper Task to Simulate Button Press ---
    // Makes the test code cleaner and easier to read
    task press_button;
        input [3:0] digit;
        begin
            @(negedge clk);          // Synchronize with clock edge
            digit_in = digit;
            enter = 1;               // Press Button
            @(negedge clk);
            enter = 0;               // Release Button
            repeat (2) @(posedge clk); // Wait for processing
        end
    endtask

    // --- Main Stimulus Block (The Test Cases) ---
    initial begin
        // 1. Initialization
        clk = 0; rst_n = 0; digit_in = 0; enter = 0; prog_mode = 0;

        // 2. Apply Reset (Lecture D7 - Reset timing)
        #20; rst_n = 1; #20;

        // -----------------------------------------------------------
        // TEST CASE 1: Default Password Verification (1234)
        // Checks normal FSM transition: IDLE -> READ -> CHECK -> UNLOCK
        // -----------------------------------------------------------
        $display("\n--- TEST 1: Default Password (1234) ---");

        press_button(4'h1);
        press_button(4'h2);
        press_button(4'h3);
        press_button(4'h4);

        repeat (5) @(posedge clk); // Wait for FSM to react

        // -----------------------------------------------------------
        // TEST CASE 2: Wrong Password Detection (5678)
        // Checks FSM transition: IDLE -> READ -> CHECK -> ERROR
        // -----------------------------------------------------------
        $display("\n--- TEST 2: Wrong Password (5678) ---");

        press_button(4'h5);
        press_button(4'h6);
        press_button(4'h7);
        press_button(4'h8);

        repeat (5) @(posedge clk);

        // -----------------------------------------------------------
        // TEST CASE 3: Change Password Sequence (Dynamic Feature)
        // Checks transition to PROG states
        // -----------------------------------------------------------
        $display("\n--- TEST 3: Change Password Sequence ---");
        prog_mode = 1; // Enable Programming Mode

        press_button(4'h9);
        press_button(4'h9);
        press_button(4'h9);
        press_button(4'h9);

        prog_mode = 0; // Disable Programming Mode
        repeat (5) @(posedge clk);
        $display("Password change sequence completed.");

        // -----------------------------------------------------------
        // TEST CASE 4: Verify New Password (9999)
        // Ensures the Register was updated correctly
        // -----------------------------------------------------------
        $display("\n--- TEST 4: Try New Password (9999) ---");

        press_button(4'h9);
        press_button(4'h9);
        press_button(4'h9);
        press_button(4'h9);

        repeat (5) @(posedge clk);

        // -----------------------------------------------------------
        // TEST CASE 5: Security Lockout (3 Wrong Tries)
        // Verifies the Counter Logic and Freeze State
        // -----------------------------------------------------------
        $display("\n--- TEST 5: Security Lockout (3 Wrong Tries) ---");

        // Try 1 (Wrong)
        press_button(4'h0); press_button(4'h0);
        press_button(4'h0); press_button(4'h0);
        repeat (2) @(posedge clk);

        // Try 2 (Wrong)
        press_button(4'h0); press_button(4'h0);
        press_button(4'h0); press_button(4'h0);
        repeat (2) @(posedge clk);

        // Try 3 (Wrong) -> Should trigger FREEZE
        press_button(4'h0); press_button(4'h0);
        press_button(4'h0); press_button(4'h0);
        repeat (10) @(posedge clk);

        $display("Check Waveform for FREEZE LED assertion.");

        $stop; // Stop simulation
    end

endmodule
