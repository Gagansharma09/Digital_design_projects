# Earthquake Detection System

A SystemVerilog finite-state machine (FSM) that listens for P-wave and S-wave detection flags, measures the interval between them, and raises an alert. The FSM accepts digital flags from upstream detection logic.

## How it works

1. After reset, the FSM monitors `p_wave_detect` and captures the 32-bit `time_counter` when it handles a P-wave event.
2. It waits for `s_wave_detect` and captures the second timestamp. If the wait counter exceeds the configurable `TIMEOUT`, the FSM returns to monitoring without issuing an alert.
3. It computes `delta_t = t2 - t1` in counter ticks, pulses `alert`, and returns to monitoring.

```text
IDLE → MONITOR → P_DETECT → WAIT_S → S_DETECT → CALC → ALERT → RESET → MONITOR
                              └── timeout ────────────────────────→ RESET
```

## Project files

| File | Purpose |
| --- | --- |
| [src/seismic_fpga_core.sv](src/seismic_fpga_core.sv) | Synthesizable `seismic_fsm` RTL |
| [tb/tb_seismic_fpga_core.sv](tb/tb_seismic_fpga_core.sv) | Randomized stimulus, timestamp scoreboard, and SystemVerilog assertions |
| [docs/sim](docs/sim) | Archived simulation output |

## Run the simulation

From the `Earthquake_Detection_System` directory, use Verilator with timing and assertions enabled:

```sh
mkdir -p build
verilator --binary --timing --assert -Wno-fatal --top-module seismic_fsm_tb \
  --Mdir build/seismic src/seismic_fpga_core.sv tb/tb_seismic_fpga_core.sv
./build/seismic/Vseismic_fsm_tb
```

In EDA Playground, put the RTL in the Design pane and the testbench in the Testbench pane, then select a SystemVerilog simulator that supports concurrent assertions.

The testbench runs 15 randomized events and logs waveform flag activity, alerts, and timestamp checks. `[PASS] Correct delta_t` marks a matching timestamp check. `[FAIL]` and `[ASSERT FAIL]` identify scoreboard or assertion failures.

A local run with Verilator 5.046 built successfully, then stopped at a scoreboard mismatch. The testbench expected `delta_t = 37` and the RTL reported `74`.
