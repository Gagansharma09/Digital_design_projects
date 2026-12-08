# SENTINEL: Sensor Outlier Detection Hardware

A streaming hardware engine that flags abnormal sensor readings in real time. It tracks a running mean and variance with exponential moving averages (EMA) and raises a flag when a sample falls outside an adaptive threshold. It uses no sample buffers, a single clock domain and fixed-point shift-based arithmetic.

The project has two versions.

| Version | Folder | What it is | Status |
|---|---|---|---|
| v1: SENTINEL-lite | [`v1_SENTINEL-lite/`](v1_SENTINEL-lite/) | Four-channel design. FPGA prototype (Xilinx, 100 MHz) plus RTL verification of the ASIC version: a 1,000,000-round randomized VCS regression with 0 failures, a Verilator regression, lint and CDC | Archived as it was |
| v2: SENTINEL-single-native | `v2_SENTINEL-single-native/` (to be added) | New architecture, taken through the full RTL-to-GDSII flow and submitted to SCL Mohali for fabrication under the Chips to Startup (C2S) programme as chip **OS0463** | Being documented |

## v1 at a glance

- **RTL** (`src/`): four-channel FPGA version, with EMA mean, pipelined EMA variance, adaptive threshold and an outlier comparator per channel.
- **Verification** (`reports/verification_logs/`): randomized regressions on the SENTINEL-lite ASIC RTL covering 25 assertion types at 100% assertion coverage.
- **Lint and CDC** (`physical_design/lint`, `physical_design/cdc`): debugging reports from the Compcarta Catalyzer flow, which ended at 0 errors and 0 warnings.

The v1 files were moved into this folder unchanged, except that server usernames and a license-server address in two logs were replaced with placeholders.

## v2

Coming soon: RTL, testbench, constraints, and physical-design and sign-off results.
