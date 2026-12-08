# RTL sources

- [Single-channel OS0463 RTL](sentinel_top.v) implements the submitted architecture with an 8-bit sample input, Q8.4 state, and a sticky fault output.
- [Four-channel RTL](four_channel/sentinel_all_refactored.v) is the separate refactored SENTINEL-lite design. It shares the module name `sentinel_top`, so compile the two source sets independently.

The [Catalyzer and DRC reports](../reports/catalyzer/) cover the single-channel OS0463 design.
