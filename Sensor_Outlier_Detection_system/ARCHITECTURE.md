# OS0463 architecture

The submitted `sentinel-top` design is a single-channel digital sensor outlier detector. It accepts an 8-bit sensor sample, applies an adaptive statistical threshold, and uses consecutive outlier decisions to generate a sticky fault indication. The submission specifies a 5 MHz clock and SCL 1.2 µm CMOS.

```mermaid
flowchart LR
    sample["8-bit sample"] --> threshold["Adaptive statistical threshold"]
    threshold --> consecutive["Consecutive outlier detection"]
    consecutive --> fault["Sticky fault output"]
```

## Package interface

| Signal | Function | 40-pin CoB assignment |
| --- | --- | --- |
| `CLK` | 5 MHz clock | 5 |
| `RST_N` | Active-low reset | 3 |
| `SAMPLE_X[0:7]` | Sensor input, bit 0 through bit 7 | 40, 37, 35, 33, 30, 27, 25, 23 |
| `FAULT` | Sticky fault indication | 4 |
| `VDD` | 5 V supply | 2, 12, 22, 32 |
| `VSS` | Ground | 9, 19, 29, 39 |

Source: OS0463 tapeout submission form. The pin assignments describe the submitted package interface. The [RTL](src/sentinel_top.v) keeps Q8.4 estimates of the mean and absolute deviation, each updated with a smoothing factor of 1/16. The first non-rail sample seeds the mean. Once the warmup counter reaches 31, a sample is an outlier if its absolute difference from the mean is strictly greater than four times the deviation estimate, floored at one sample unit before multiplication. An outlier freezes the statistics and advances a saturating streak counter. The third outlier in a streak sets the sticky fault. Samples of 0 or 255 set the fault immediately and hold the statistics and streak count. An ordinary in-range sample clears the streak, and reset clears the fault. See the [regression testbench](tb/tb_regression.sv) for the reference model and assertions. The [Catalyzer reports](reports/catalyzer/) document physical implementation and GDSII submission checks.
