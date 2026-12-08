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

Source: OS0463 tapeout submission form. The pin assignments describe the submitted package interface. Refer to the matching RTL and verification sources for threshold equations, fixed-point widths, outlier streak length, and cycle-level behavior. The [Catalyzer reports](reports/catalyzer/) document physical implementation and GDSII submission checks.
