# Results

This directory contains the broader final evidence for the completed accelerator. It is intentionally split by evidence type so that software observations, RTL verification, Vivado reports, and physical-board measurements are not conflated.

## Evidence groups

- [`hardware-validation/`](hardware-validation/) — 20-image physical-board logs, including hardware predictions, reference agreement, classification correctness, cycle counts, and UART measurements.
- [`synthesis/`](synthesis/) — Vivado synthesis/implementation reports for utilization, timing, power, and DRC.
- [`verification/`](verification/) — aggregate RTL simulation pass log.

The focused 20-image interpretation and the Edge AI versus Cloud AI discussion are in [`../benchmarks/README.md`](../benchmarks/README.md). The original execution procedure is retained in [`../docs/execution-procedure.docx`](../docs/execution-procedure.docx).

## Broader project measurements

| Measurement | Result | Evidence and boundary |
|---|---:|---|
| Float32 software accuracy | 95.84% | Full software baseline; `../data/observations/baseline_accuracy.csv` |
| Final fixed-point accuracy | 95.90% | Quantized software/reference result; `../data/observations/quantisation_report.csv` |
| FPGA compute latency | 25,492 cycles / 509.84 µs | 50 MHz internal compute clock; hardware log and timing notes |
| Host UART round trip | 75.44 ms | 115200 baud, 784-byte request plus 3-byte response |
| UART theoretical wire floor | 68.32 ms | 7,870 bits at 115200 baud; excludes compute and host overhead |
| LUT utilization | 627 / 20,800 = 3.01% | Vivado synthesis utilization report |
| Flip-flop utilization | 367 / 41,600 = 0.88% | Vivado synthesis utilization report |
| BRAM utilization | 8.5 / 50 = 17.00% | Vivado synthesis utilization report |
| DSP utilization | 1 / 90 = 1.11% | Vivado synthesis utilization report |
| Timing closure | WNS +8.661 ns; TNS 0 | Routed timing summary |
| Estimated on-chip power | 0.093 W | Vivado routed power estimate; not USB-input power |
| Whole-board USB-input power | approximately 1.5 W | Project hardware measurement; includes board and USB path |

The 20-image result itself remains a benchmark sample rather than a full-dataset accuracy claim. The 95.84% and 95.90% accuracy figures are software/reference measurements and should not be substituted for the 20-image physical-board result.

## Reproduction path

1. Run the software reference and quantization flow from the repository root.
2. Export the deterministic input vectors and memory files.
3. Run the RTL testbenches described in [`../tests/README.md`](../tests/README.md).
4. Use the committed bitstream and execution procedure for board validation.
5. Preserve new CSV/log output beside the corresponding result category.

## Important reporting distinction

The routed Vivado power report estimates on-chip FPGA power. The approximately 1.5 W figure is a whole-board USB-input measurement from the project materials. They use different measurement boundaries and must be reported separately.
