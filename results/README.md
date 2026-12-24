# Results

This directory contains the final evidence for the completed accelerator. It is intentionally split by evidence type so that software observations, RTL verification, Vivado reports, and physical-board measurements are not conflated.

## Evidence groups

- [`hardware-validation/`](hardware-validation/) — 20-image physical-board logs, including hardware predictions, reference agreement, classification correctness, cycle counts, and UART measurements.
- [`synthesis/`](synthesis/) — Vivado synthesis/implementation reports for utilization, timing, power, and DRC.
- [`verification/`](verification/) — aggregate RTL simulation pass log.

The headline interpretation is summarized in [`../benchmarks/README.md`](../benchmarks/README.md). The original execution procedure is retained in [`../docs/execution-procedure.docx`](../docs/execution-procedure.docx).

## Important reporting distinction

The routed Vivado power report estimates on-chip FPGA power. The approximately 1.5 W figure is a whole-board USB-input measurement from the project materials. They use different measurement boundaries and must be reported separately.
