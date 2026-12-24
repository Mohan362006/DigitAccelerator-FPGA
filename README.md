# FPGA MNIST Digit-Recognition Accelerator

A completed Verilog implementation of a quantized **784 → 32 → 10** MNIST multilayer perceptron for a Xilinx Artix-7 FPGA. The repository contains the software reference flow, fixed-point export, RTL, simulation testbenches, Basys 3 hardware artifacts, and measured validation reports.

## Start here

If you are reviewing the project, begin with:

1. [`benchmarks/`](benchmarks/) — the 20-image hardware analysis and the tangible Edge AI versus Cloud AI comparison.
2. [`results/`](results/) — the broader software, hardware, synthesis, timing, power, resource, and verification evidence.
3. [`tests/`](tests/) — the RTL testbench inventory and simulation guidance.
4. [`docs/reproducibility.md`](docs/reproducibility.md) — the recommended order for reproducing the software and RTL checks.

## What was built

The design performs MNIST inference using signed 8-bit fixed-point values and an FSM-controlled datapath. It includes image, weight, bias, and hidden-layer memories; MAC computation; ReLU; argmax; UART receive/transmit; a cycle counter; and a seven-segment display driver. A 100 MHz board clock is divided internally to a 50 MHz compute clock.

| Area | Completed implementation |
|---|---|
| Software | Keras training/reference model, quantization, integer reference, memory-file export |
| RTL | 12 Verilog modules in [`rtl/`](rtl/) |
| Verification | 12 focused testbenches in [`tests/rtl/`](tests/rtl/) |
| FPGA artifact | Basys 3 bitstream in [`hardware/`](hardware/) |
| Constraints | Basys 3 XDC in [`constraints/`](constraints/) |
| Evidence | Validation logs and Vivado reports in [`results/`](results/) |

## Key measured results

- Float32 software baseline accuracy: **95.84%**.
- Frozen fixed-point convention: **95.90%**, with zero observed clipping events in the final quantization report.
- Hardware/reference agreement: **20/20 (100%)** selected physical test images.
- Hardware classification correctness on those images: **19/20 (95%)**.
- Compute latency: **25,492 cycles = 509.84 µs at 50 MHz**.
- Host UART round trip: **75.44 ms**; theoretical 115200-baud wire floor: **68.32 ms**.
- Synthesis utilization: **627 LUTs, 367 FFs, 8.5 BRAM, and 1 DSP48**.
- Timing closure: **WNS +8.661 ns, TNS 0**.

The Vivado power report and the whole-board USB-input measurement are different quantities: the routed report estimates approximately **0.093 W on-chip power**, while project hardware notes report approximately **1.5 W at USB input**. Detailed metrics are collected in [`results/README.md`](results/README.md).

## Repository layout

```text
.
├── benchmarks/              # 20-image analysis and Edge AI vs Cloud AI comparison
├── results/                 # broader evidence, grouped by result type
│   ├── hardware-validation/
│   ├── synthesis/
│   └── verification/
├── tests/rtl/               # Verilog testbenches
├── rtl/                     # synthesizable Verilog source
├── python/                  # training, quantization, reference, export, UART host
├── data/                    # model arrays, input vectors, observations, memory files
├── hardware/                # final FPGA bitstream
├── constraints/             # board pin and timing constraints
└── docs/                    # execution procedure and technical notes
```

## Quick start

From the repository root, install the dependencies needed for the step you want to run. The training and quantization scripts require NumPy; training additionally requires TensorFlow/Keras. The UART host requires `pyserial` and optionally Matplotlib for its demo plot.

```bash
python3 python/integer_reference.py
python3 python/export_test_vectors.py
```

For RTL simulation, use a Verilog simulator from the repository root so the `$readmemh` paths resolve consistently. For example, with Icarus Verilog:

```bash
iverilog -g2012 -o /tmp/tb_mac -s tb_mac_unit \
  rtl/mac_unit.v tests/rtl/tb_mac_unit.v
vvp /tmp/tb_mac
```

The complete test inventory and top-level simulation considerations are documented in [`tests/README.md`](tests/README.md). Hardware programming and UART operation are documented in [`docs/execution-procedure.docx`](docs/execution-procedure.docx) and [`docs/reproducibility.md`](docs/reproducibility.md).

## Numerical convention

Inputs, first-layer weights/biases, and second-layer weights/biases are stored as signed 8-bit values. Inputs/W1/b1 use Q1.7 (scale 128); hidden activations use Q5.2 (scale 4); W2/b2 use Q1.6 (scale 64). The hidden-to-output path uses a right shift of 12 and a layer-2 bias multiplier of 4. See [`docs/numerical-spec.md`](docs/numerical-spec.md) for the frozen convention and rationale.

## Scope and limitations

The 20-image hardware run is a validation sample, not a replacement for a full MNIST test-set evaluation. UART framing is intentionally minimal: the host sends 784 bytes and receives three response bytes, with no header or checksum. The final reports distinguish FPGA compute time, UART transfer time, on-chip power estimation, and USB-input board power.

## License

No license has been added yet. Add an appropriate license before redistributing the source for reuse.
