# OS0463 regression

Run the supplied self-checking SystemVerilog testbench from the project directory with Verilator:

```sh
mkdir -p build
verilator --binary --timing --assert -Wno-fatal --top-module tb_regression \
    --Mdir build/os0463 src/sentinel_top.v tb/tb_regression.sv
./build/os0463/Vtb_regression
```

The testbench uses a 5 MHz clock, an independent integer reference model, assertions, directed cases, and 1,000,000 randomized iterations with default seed 12345.

## Local verification result

Verilator 5.046 completed the full regression with 1,079,280 samples, 8,646,000 checks, 1,960 resets, zero failures, and all 30 functional coverage bins hit. This is a simulation of the supplied single-channel source.
