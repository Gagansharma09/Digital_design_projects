# SENTINEL-single-native · Catalyzer implementation results

Source report: `SENTINEL-single-native_closure_report_2026-12-05.pdf`. Power and slack below use the report's original labels and units. Floorplan and placement power appear in nW, while clock-tree synthesis and routing power appear in mW. The stage summaries do not give the power-analysis conditions or timing corners.

| Stage | Runtime | Cells | Reported area (µm²) | Estimated power | Max slack (ns) | Min slack (ns) | Errors | Warnings |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Floorplan | 1 s | 505 | 712,043 | 71.7 nW | +51.553 | +2.971 | 0 | 2 |
| Placement | 2 s | 729 | 896,947 | 94.4 nW | +98.278 | +0.942 | 0 | 3 |
| Clock-tree synthesis | 1 s | 758 | 920,674 | 66.7 mW | +27.850 | +3.160 | 0 | 1 |
| Routing | 85 s | 784 | 942,559 | 71.5 mW | +20.786 | +3.248 | 0 | 15 |

- **Implementation summary:** 784 instances, 942,559 µm² reported implementation die area, 1m 29s wall time, 2m 46s CPU time, and at most two threads. Peak memory was 421.63 MB at each listed stage.
- **Clock tree:** one clock net, 29 buffers, maximum depth of four levels, and 4,471.08 µm average sink wire as reported.
- **Routing:** 0% overflow, 9.79% worst layer usage, and 325,414 µm of wire.
- **Submission layout:** top cell `OS0463`, 45 GDSII cells, 0.001 µm database units, and a 4,000 × 4,000 µm full-layout extent. The extent and implementation area come from different reports and describe different scopes. Project cells had zero off-grid points on the 0.005 µm submission grid.
- **Final DRC:** 0 violations, 0 guideline notes, 72 rules checked. The submission report verified that the DRC report corresponded to this GDS.

[Submission verification output](os0463_submission_checks.txt) · [Rule-by-rule DRC output](os0463_drc.txt)

The available reports establish the results above. They omit the v2 run configuration, the full execution transcript, timing-corner reports, and a separate LVS report.
