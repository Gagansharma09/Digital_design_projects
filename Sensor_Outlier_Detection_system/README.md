# SENTINEL-single-native · OS0463

OS0463 completed the Catalyzer RTL-to-GDSII flow and was **submitted to SCL Mohali for fabrication** through the Chips to Startup (C2S) programme. The results below come from the 5 December 2026 implementation and submission reports.

## Design files

- [Architecture and package interface](ARCHITECTURE.md)
- [RTL directory](src/)
- [Testbench directory](tb/)

## Catalyzer implementation

| Step | Cells | Reported area (µm²) | Max slack (ns) | Min slack (ns) | Errors | Warnings |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Floorplan | 505 | 712,043 | +51.553 | +2.971 | 0 | 2 |
| Placement | 729 | 896,947 | +98.278 | +0.942 | 0 | 3 |
| Clock-tree synthesis | 758 | 920,674 | +27.850 | +3.160 | 0 | 1 |
| Routing | 784 | 942,559 | +20.786 | +3.248 | 0 | 15 |

1. **Floorplan.** Catalyzer recorded 505 cells and a 1 s runtime.
2. **Placement.** The placed design had 729 cells and a 2 s runtime.
3. **Clock-tree synthesis.** The clock tree used one clock net and 29 buffers, with a maximum depth of four levels.
4. **Routing.** Catalyzer reported 0% overflow, 9.79% worst layer usage, 325,414 µm of wire, and 71.5 mW estimated power. Routing took 85 s of the 89 s total wall time.
5. **Submission verification.** The 45-cell GDSII database used top cell `OS0463` and a 4,000 × 4,000 µm full-layout extent. The project cells passed the 0.005 µm grid check. The final SCL DRC checked **72 rules with 0 violations and 0 guideline notes**.

## Reports

- [Detailed Catalyzer implementation report](reports/catalyzer/README.md)
- [GDSII submission checks and file hashes](reports/catalyzer/os0463_submission_checks.txt)
- [Final DRC report and rule list](reports/catalyzer/os0463_drc.txt)

The exported results omit the exact run commands and configuration, timing corners, and a separate LVS result.
