# Smart Digital Lock System

An FPGA digital lock written in Verilog HDL. A finite state machine reads a 4-digit password, compares it with the stored one, and freezes the system after 3 wrong attempts to stop brute-force guessing.

**Live website:** https://fpga-smart-lock.vercel.app

Final project for Digital System Design (EET331), supervised by Dr. Noha Ramadan.

## Features

- 4-digit password stored in a 16-bit register (default `1234`)
- Password can be changed while running, using `prog_mode`
- 2-bit counter that tracks wrong attempts
- Freeze state after 3 wrong attempts, released by a hardware timer
- One digit per button press, however long `enter` is held
- 7-segment display output: `OPEN` when unlocked, `Err` on a wrong password or while frozen, dashes otherwise

## Files

| File | Description |
| --- | --- |
| [`digital_lock_advanced.v`](digital_lock_advanced.v) | The lock design |
| [`digital_lock_advanced_tb.v`](digital_lock_advanced_tb.v) | Self-checking testbench (7 test cases) |
| [`run.do`](run.do) | ModelSim script: compile, simulate, show waveforms |

## How it works

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> READ_1: enter
    READ_1 --> READ_2: enter
    READ_2 --> READ_3: enter
    READ_3 --> CHECK: enter
    CHECK --> UNLOCKED: correct
    CHECK --> WRONG: wrong
    UNLOCKED --> IDLE: after HOLD_CYCLES
    WRONG --> IDLE: after HOLD_CYCLES
    WRONG --> FREEZE: 3rd wrong attempt
    FREEZE --> IDLE: after FREEZE_CYCLES
    IDLE --> PROG_1: enter + prog_mode
    PROG_1 --> PROG_2: enter
    PROG_2 --> PROG_3: enter
    PROG_3 --> SAVE_PASS: enter
    SAVE_PASS --> IDLE
```

Each press of `enter` stores one digit from `digit_in`. `unlock` is high in `UNLOCKED`, `error` in `WRONG`, and `freeze_led` in `FREEZE`.

Two parameters set the timing: `HOLD_CYCLES` (default 8) and `FREEZE_CYCLES` (default 100). These suit simulation. On a real board, raise them to match the clock speed, and add button debouncing and a slower display scan clock.

## Ports

| Port | Direction | Width | Description |
| --- | --- | --- | --- |
| `clk` | input | 1 | System clock |
| `rst_n` | input | 1 | Asynchronous reset, active low |
| `digit_in` | input | 4 | Digit from the keypad |
| `enter` | input | 1 | Confirms the digit |
| `prog_mode` | input | 1 | Starts a password change |
| `unlock` | output | 1 | Opens the lock |
| `error` | output | 1 | Wrong password |
| `freeze_led` | output | 1 | System is frozen |
| `seg` | output | 7 | 7-segment segments |
| `an` | output | 4 | 7-segment digit select |

## Run the simulation

With ModelSim installed, type this in the ModelSim console from the project folder:

```
do run.do
```

The testbench prints PASS or FAIL for each check:

1. The default password `1234` unlocks
2. A wrong password raises `error`
3. The password changes to `9999`
4. The new password unlocks and the old one is rejected
5. Holding `enter` counts as one digit
6. Three wrong attempts freeze the lock, and it recovers afterwards
7. Reset restores `1234`

## License

[MIT](LICENSE)
