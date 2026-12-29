`timescale 1ns / 1ps
/*
 * Module: digital_lock_advanced_tb
 * Purpose: Self-checking verification of the Digital Lock System
 * Based on:
 * - Lecture D7 (Simulation & Testbenches)
 * - Lecture D9 (Verifying FSM Transitions)
 */

module digital_lock_advanced_tb;

    localparam HOLD_CYCLES   = 8;
    localparam FREEZE_CYCLES = 100;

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

    integer failures;

    // --- Unit Under Test (UUT) Instantiation ---
    digital_lock_advanced #(
        .HOLD_CYCLES(HOLD_CYCLES),
        .FREEZE_CYCLES(FREEZE_CYCLES)
    ) uut (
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

    // --- Simulation Monitor ---
    initial begin
        $monitor("Time=%0t | In=%h Enter=%b | Unlock=%b Error=%b Freeze=%b",
                 $time, digit_in, enter, unlock, error, freeze_led);
    end

    // --- Helper Task to Simulate Button Press ---
    task press_button;
        input [3:0] digit;
        begin
            @(negedge clk); // Synchronize with clock edge
            digit_in = digit;
            enter = 1;      // Press Button
            @(negedge clk);
            enter = 0;      // Release Button
            repeat(2) @(posedge clk); // Wait for processing
        end
    endtask

    // Enter a 4-digit code, first digit = code[15:12]
    task enter_code;
        input [15:0] code;
        begin
            press_button(code[15:12]);
            press_button(code[11:8]);
            press_button(code[7:4]);
            press_button(code[3:0]);
            #1; // Let the outputs settle after the clock edge
        end
    endtask

    // Compare the three status outputs with the expected values
    task check;
        input exp_unlock, exp_error, exp_freeze;
        input [8*40:1] name;
        begin
            if ({unlock, error, freeze_led} === {exp_unlock, exp_error, exp_freeze})
                $display("PASS: %0s", name);
            else begin
                failures = failures + 1;
                $display("FAIL: %0s (unlock=%b error=%b freeze=%b)",
                         name, unlock, error, freeze_led);
            end
        end
    endtask

    // Wait until "OPEn" / "Err" has finished
    task wait_hold;
        begin
            repeat(HOLD_CYCLES + 2) @(posedge clk);
            #1;
        end
    endtask

    task reset_lock;
        begin
            rst_n = 0;
            #20; rst_n = 1;
            #20;
        end
    endtask

    // --- Main Stimulus Block (The Test Cases) ---
    initial begin
        failures = 0;
        digit_in = 0; enter = 0; prog_mode = 0;
        reset_lock;

        $display("\n--- TEST 1: Default Password (1234) ---");
        enter_code(16'h1234);
        check(1, 0, 0, "1234 unlocks");
        wait_hold;
        check(0, 0, 0, "lock closes again");

        $display("\n--- TEST 2: Wrong Password (5678) ---");
        enter_code(16'h5678);
        check(0, 1, 0, "5678 is rejected");
        wait_hold;

        $display("\n--- TEST 3: Change Password to 9999 ---");
        prog_mode = 1;
        enter_code(16'h9999);
        prog_mode = 0;
        check(0, 0, 0, "programming gives no output");

        $display("\n--- TEST 4: New Password ---");
        enter_code(16'h9999);
        check(1, 0, 0, "9999 unlocks");
        wait_hold;
        enter_code(16'h1234);
        check(0, 1, 0, "old password is rejected");
        wait_hold;
        enter_code(16'h9999);       // Correct code clears the error counter
        wait_hold;

        $display("\n--- TEST 5: Holding the button counts once ---");
        @(negedge clk);
        digit_in = 4'h9; enter = 1;
        repeat(10) @(negedge clk);  // Held for 10 cycles
        enter = 0;
        press_button(4'h9);
        press_button(4'h9);
        press_button(4'h9);
        #1;
        check(1, 0, 0, "long press = one digit");
        wait_hold;

        $display("\n--- TEST 6: Security Lockout (3 Wrong Tries) ---");
        enter_code(16'h0000); wait_hold;
        enter_code(16'h0000); wait_hold;
        check(0, 0, 0, "no freeze after 2 wrong tries");
        enter_code(16'h0000);
        check(0, 1, 0, "3rd wrong try shows error");
        wait_hold;
        check(0, 0, 1, "then the lock freezes");

        enter_code(16'h9999);
        check(0, 0, 1, "keypad ignored while frozen");

        repeat(FREEZE_CYCLES) @(posedge clk);
        #1;
        check(0, 0, 0, "freeze ends");

        enter_code(16'h0000);
        wait_hold;
        check(0, 0, 0, "tries counter restarted");

        $display("\n--- TEST 7: Reset restores 1234 ---");
        reset_lock;
        enter_code(16'h1234);
        check(1, 0, 0, "1234 unlocks after reset");
        wait_hold;

        if (failures == 0)
            $display("\n=== ALL TESTS PASSED ===");
        else
            $display("\n=== %0d TEST(S) FAILED ===", failures);

        $stop; // Stop simulation
    end
endmodule
