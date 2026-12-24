# Benchmarks

This directory is the first stop for performance and comparison claims. The detailed evidence remains in [`../results/`](../results/) and the source observations remain in [`../data/observations/`](../data/observations/).

## Headline benchmark table

| Measurement | Result | Scope and evidence |
|---|---:|---|
| Float32 software accuracy | 95.84% | Full software baseline; see `data/observations/baseline_accuracy.csv` |
| Final fixed-point accuracy | 95.90% | Quantized software/reference result; see `data/observations/quantisation_report.csv` |
| Hardware/reference agreement | 20/20 = 100% | Selected 20-image board validation; `results/hardware-validation/hardware_test_log.csv` |
| Hardware label accuracy | 19/20 = 95% | Same selected 20-image board run; not a full-dataset claim |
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

## How to interpret the comparison

The useful comparison is not “FPGA is always faster than Python.” Python reports model-level inference and accuracy, while the FPGA reports deterministic fixed-point inference, resource use, cycle latency, and board-level communication overhead. The UART round trip is dominated by serial transfer; the accelerator's internal compute time is only 509.84 µs.

The hardware result is a validation sample of 20 deliberately exported vectors. It demonstrates agreement with the integer reference and successful physical operation, but it should not be presented as a statistically complete MNIST accuracy evaluation.

## Reproduction path

1. Run the software reference and quantization flow from the repository root.
2. Export the deterministic input vectors and memory files.
3. Run the RTL testbenches described in [`../tests/README.md`](../tests/README.md).
4. Use the committed bitstream and the execution procedure for board validation.
5. Preserve the resulting CSV/log output beside the corresponding result category; do not mix Vivado estimates with board measurements.
