# SENTINEL · Sensor Outlier Detection System

SENTINEL detects abnormal sensor readings in streaming RTL using an exponential moving average and an adaptive threshold. The original four-channel FPGA prototype is in this directory. The single-channel ASIC revision, **SENTINEL-single-native (OS0463)**, went through Catalyzer physical design and was **submitted to SCL Mohali for fabrication**.

## Project files

| Path | Contents |
| --- | --- |
| [src/](src/) | Original FPGA RTL |
| [tb/](tb/) | FPGA simulation testbench |
| [sim/tb_sim.sv](sim/tb_sim.sv) | Saved FPGA simulation transcript |
| [constrains](constrains) | FPGA pin mapping and 10 ns clock constraint |
| [reports/verification_logs/](reports/verification_logs/) | Earlier ASIC RTL verification runs |
| [physical_design/](physical_design/) | Earlier Catalyzer lint and CDC transcripts |
| [reports/catalyzer/](reports/catalyzer/) | Latest OS0463 implementation stage results and submission reports |

## Run the FPGA simulation

From this directory, with Icarus Verilog installed:

```sh
mkdir -p build
iverilog -g2012 -s tb_top_outlier_system_fpga -o build/fpga_smoke.vvp src/Sensor_Outlier_Detection_system.v tb/Sensor_Outlier_Detection_system.sv
vvp build/fpga_smoke.vvp | tee build/fpga_smoke.log
```

The testbench prints the per-channel flags, combined flag, and anomaly pulse and finishes at 820 ns. The checked-in FPGA top uses internal sample generation.

## Follow the OS0463 Catalyzer run

1. **Floorplan:** 505 cells in 712,043 µm².
2. **Placement:** 729 cells in 896,947 µm².
3. **Clock-tree synthesis:** one clock net with 29 buffers, then 758 cells in 920,674 µm².
4. **Routing:** 784 instances in 942,559 µm², 0% overflow, 325,414 µm of wire, 71.5 mW estimated total power, and reported max/min slack of +20.786/+3.248 ns.
5. **Submission checks:** the final GDSII used top cell `OS0463`. The generated SCL DRC report checked 72 rules and recorded zero violations.

The [full results](reports/catalyzer/) include stage runtimes, warnings, timing and power estimates, layout checks, and the original GDS checksums. The exact v2 launch sequence is unavailable in the exported reports.

For the earlier lint and CDC run, the checked-in transcripts record the following commands from the original Catalyzer project directory. These require the corresponding licensed environment and project files.

```sh
catalyzer -params params.json
```

```tcl
run_step lint.setup
run_step lint.run
run_step lint.check
run_step cdc.setup
run_step cdc.run
run_step cdc.check
```

## Earlier FPGA prototype notes

Sensor Outlier Detection System (RTL, FPGA-Based)

1. Overview

This repository presents a hardware-based multi-sensor outlier detection system implemented entirely at the register-transfer level (RTL) using synthesizable Verilog. The system is designed for real-time embedded applications where sensor data must be continuously monitored and abnormal readings must be detected with deterministic latency, low power consumption, and minimal hardware resources.

Sensor data is acquired using an ESP32 microcontroller, which interfaces with external sensors and streams digitized samples to the FPGA. The FPGA performs real-time statistical processing and outlier detection without storing historical data.

The design is suitable for industrial monitoring, embedded sensing, safety-critical systems, and low-latency anomaly detection applications.



2. Motivation

In practical embedded systems, sensor readings are often affected by noise, drift, aging, interference, or sudden environmental changes. These effects introduce abnormal values (outliers) that can degrade system performance or cause incorrect decisions.

Software-based outlier detection techniques suffer from:
	•	Non-deterministic execution time
	•	Increased latency
	•	Memory overhead due to historical data storage

Learning-based methods (e.g., neural networks) require significant hardware resources, memory, and power, making them unsuitable for small or real-time embedded platforms.

This work addresses these limitations by implementing a lightweight, streaming, hardware-only outlier detection engine using exponential moving average (EMA) statistics.



3. System Architecture

3.1 Data Acquisition
	•	External sensors are connected to an ESP32 microcontroller.
	•	The ESP32 performs sensor interfacing and digitization.
	•	Sensor samples are transmitted from ESP32 to FPGA using a serial interface (e.g., UART/SPI).
	•	The FPGA receives continuous streams of digitized sensor data along with valid signals.

The FPGA does not perform sensor interfacing; it focuses exclusively on deterministic real-time data analysis.



3.2 Processing Pipeline (FPGA)

All processing blocks operate in a single synchronous clock domain to ensure deterministic timing behavior.

The pipeline consists of:
	1.	Sensor sample input
	2.	EMA-based mean estimation
	3.	EMA-based variance estimation
	4.	Adaptive threshold generation
	5.	Outlier decision logic
	6.	Output flag generation

Each sensor channel is processed independently, allowing parallel operation and eliminating cross-channel interference.



4. Outlier Detection Algorithm

The system implements a statistical outlier detection algorithm based on exponential moving averages.

4.1 EMA Mean Estimation

The running mean is updated as:

\mu(n) = \mu(n-1) + \alpha \left[x(n) - \mu(n-1)\right]

where:
	•	x(n) is the current sensor sample
	•	\mu(n) is the updated mean
	•	\alpha = \frac{1}{2^{SHIFT}} is the smoothing factor

The EMA approach allows real-time tracking of the signal’s central tendency without storing past samples.

⸻

4.2 EMA Variance Estimation

The running variance is updated as:

\sigma^2(n) = \sigma^2(n-1) + \alpha \left[(x(n)-\mu(n))^2 - \sigma^2(n-1)\right]

This formulation enables real-time estimation of signal dispersion using fixed-point arithmetic and avoids the need for historical buffers.

⸻

4.3 Adaptive Thresholding

An adaptive threshold is generated using the estimated variance:

T(n) = k \cdot \sigma^2(n)

where k is a programmable sensitivity factor.



4.4 Outlier Decision Rule

A sample is classified as an outlier if:

(x(n) - \mu(n))^2 > T(n)

The decision is registered to produce stable and synchronous output flags.



5. RTL Implementation

The design is implemented using modular, synthesizable Verilog and consists of the following core units:
	•	ema_mean_u: EMA mean estimation
	•	ema_variance_u: Pipelined EMA variance estimation
	•	threshold_gen_u: Adaptive threshold generator
	•	outlier_cmp_u: Outlier comparator

Key design characteristics:
	•	Fully streaming architecture
	•	No block RAM usage
	•	Fixed-point arithmetic
	•	Shift-based division (hardware efficient)
	•	Deterministic latency



6. Implementation Results

The design was synthesized and analyzed on a Xilinx FPGA platform.

Resource Utilization
	•	LUT usage: 2.88%
	•	DSP usage: 6.06%
	•	BRAM usage: 0%
	•	Registers: Low utilization

Performance
	•	Clock frequency: 100 MHz (timing met)
	•	Worst negative slack: +7.93 ns
	•	Latency: One sample per cycle (streaming)

Power
	•	Total power consumption: 0.124 W

These results demonstrate that the proposed architecture achieves reliable outlier detection with very low hardware and power overhead.


7. Verification

Functional verification was performed using cycle-accurate RTL simulation.
	•	Normal sensor inputs result in stable mean and variance tracking.
	•	Injected abnormal samples produce immediate outlier flags.
	•	Output signals are free of glitches and timing uncertainty.

The design behaves deterministically under all tested conditions.

8. Applications

The proposed system is suitable for:
	•	Industrial condition monitoring
	•	Embedded and IoT sensor platforms
	•	Safety-critical monitoring systems
	•	Real-time anomaly detection in resource-constrained devices

