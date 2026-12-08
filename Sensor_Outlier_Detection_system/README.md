# SENTINEL · Sensor Outlier Detection Hardware

SENTINEL detects anomalous sensor samples in streaming RTL using fixed-point exponential moving averages (EMAs). The four-channel v1 FPGA prototype and its archived verification results are available here. The v2 design, SENTINEL-single-native, completed the RTL-to-GDSII flow and was **submitted to SCL Mohali for fabrication** under the Chips to Startup (C2S) programme as chip **OS0463**.

## Project structure

| Path under [v1_SENTINEL-lite/](v1_SENTINEL-lite/) | Contents |
| --- | --- |
| [src/](v1_SENTINEL-lite/src/) | Synthesizable FPGA RTL with top module `top_outlier_system_fpga` |
| [tb/](v1_SENTINEL-lite/tb/) | FPGA smoke test with a 100 MHz clock and active-low reset |
| [sim/tb_sim.sv](v1_SENTINEL-lite/sim/tb_sim.sv) | Saved simulation transcript |
| [sim_waveform.sv](v1_SENTINEL-lite/sim_waveform.sv) | Archived waveform file placeholder |
| [constrains](v1_SENTINEL-lite/constrains) | FPGA pin assignments and 10 ns clock constraint, under the original filename |
| [reports/verification_logs/](v1_SENTINEL-lite/reports/verification_logs/) | Four VCS regressions and one Verilator regression for the ASIC RTL |
| [physical_design/](v1_SENTINEL-lite/physical_design/) | Lint and CDC debug transcripts and final tool results |
| [README.md](v1_SENTINEL-lite/README.md) | Original project write-up and reported FPGA metrics |

## 1. Follow a sample through the FPGA RTL

1. The checked-in top accepts `clk` and active-low `rst_n`. The internal `sensor_reader_u` generates four 10-bit sample streams. The original project write-up describes ESP32 acquisition as the system architecture. The checked-in top exposes only the clock and reset inputs.
2. Each channel tracks a running mean in `ema_mean_u` and a pipelined estimate of the squared deviation in `ema_variance_u`. EMA smoothing uses power-of-two shifts and keeps state without a historical sample buffer.
3. `threshold_gen_u` derives the adaptive threshold from the running variance. `outlier_cmp_u` compares the squared deviation against that threshold.
4. The top exports four `outlier_flags`, their OR reduction `outlier_any`, and a one-cycle `anomaly_pulse` on a rising edge of `outlier_any`.

## 2. Run the FPGA smoke test

From the repository root, with Icarus Verilog installed:

```sh
cd Sensor_Outlier_Detection_system/v1_SENTINEL-lite
mkdir -p build
iverilog -g2012 -s tb_top_outlier_system_fpga \
  -o build/fpga_smoke.vvp \
  src/Sensor_Outlier_Detection_system.v tb/Sensor_Outlier_Detection_system.sv
vvp build/fpga_smoke.vvp | tee build/fpga_smoke.log
```

The testbench releases reset at 20 ns, prints `FLAGS`, `ANY`, and `PULSE` on each rising clock edge, and finishes at 820 ns. The command above was checked against the archived RTL and completed at 820 ns. This testbench prints the signals for inspection and has no self-checking assertions.

## 3. Review the FPGA implementation results

The original Xilinx FPGA write-up reports the following metrics. The archive contains the pin and clock constraints. The original Vivado project, device part number, run commands, and exported implementation reports are unavailable here.

| Metric | Reported value |
| --- | ---: |
| Target clock | 100 MHz |
| Timing slack | +7.93 ns |
| LUT utilization | 2.88% |
| DSP utilization | 6.06% |
| BRAM utilization | 0% |
| Register utilization | Described as low |
| Total power | 0.124 W |

## 4. Review the ASIC RTL regressions

These five logs come from the separate SENTINEL-lite ASIC RTL and testbench. The original VCS and Verilator launch commands and corresponding ASIC source files are unavailable in this archive. The logs record seed `12345`, state width 38, and storage architecture 0. The VCS runs used Synopsys VCS X-2025.06-SP1.

| Checked-in run | Samples | Checks | Failures |
| --- | ---: | ---: | ---: |
| [VCS · 1,000 rounds](v1_SENTINEL-lite/reports/verification_logs/vcs_1000_rounds.log) | 5,232 | 191,011 | 0 |
| [VCS · 10,000 rounds](v1_SENTINEL-lite/reports/verification_logs/vcs_10000_rounds.log) | 41,232 | 1,507,368 | 0 |
| [VCS · 100,000 rounds](v1_SENTINEL-lite/reports/verification_logs/vcs_100000_rounds.log) | 401,232 | 14,670,751 | 0 |
| [VCS · 1,000,000 rounds](v1_SENTINEL-lite/reports/verification_logs/vcs_1000000_rounds.log) | 4,001,232 | 146,309,022 | 0 |
| [Verilator](v1_SENTINEL-lite/reports/verification_logs/verilator_regression.log) | 1,632 | 58,333 | 0 |

All five runs passed, exercised all 25 applicable assertion types, and reported zero gaps in the selected functional coverage. The logs include per-assertion and per-channel counts for scenarios such as reset, warmup, valid gaps, range violations, isolated outliers, persistence, and fault clearing. The Verilator transcript also records 1,660 checked cycles and a VCD output at `outputs/tb_sentinel_sim.vcd`.

From the archived v1 directory, extract the result summaries with:

```sh
for log in reports/verification_logs/*.log; do
  printf '\n%s\n' "$log"
  grep -E 'Processed samples|Total checks|Total failures|Exercised types|Assertion coverage|Functional gaps|RESULT:' "$log"
done
```

## 5. Review the lint and CDC flow

The following commands are recorded in the [lint transcript](v1_SENTINEL-lite/physical_design/lint/lint_logs) and [CDC transcript](v1_SENTINEL-lite/physical_design/cdc/cdc_logs). They require the original licensed EDA environment, ASIC sources, and project configuration.

Standalone Assayer lint, run from the ASIC project root:

```sh
assayer -x "read_filelist -sv inputs/src.f; set_top sentinel_top; elab; verify; report_violations; report_summary; write_report -format text sentinel_lint.rpt"
```

Start the integrated flow with `catalyzer -params params.json` and run these commands at its prompt:

```tcl
run_step lint.setup
run_step lint.run
run_step lint.check

run_step cdc.setup
run_step cdc.run
run_step cdc.check
```

| Check | Final recorded result |
| --- | --- |
| Standalone Assayer lint | PASS, 0 errors, 0 warnings, 0 informational findings |
| Integrated Catalyzer lint | PASS, 0 errors and 0 warnings |
| Integrated Catalyzer CDC | Completed with 0 errors and 0 warnings |

The logs retain the debugging history. The lint transcript records style fixes including source headers. The initial CDC attempt stopped during Yosys parsing of SystemVerilog, before CDC analysis could run. The final report records the completed CDC check.

## v2 · SENTINEL-single-native

OS0463 has been submitted to SCL Mohali for fabrication. The v2 RTL, testbench, constraints, physical-design reports, and sign-off results have yet to be added to this repository.
