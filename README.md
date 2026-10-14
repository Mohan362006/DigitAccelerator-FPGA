# Digit-recognition-accelerator-using-FPGA
# FPGA-Based MNIST Digit Recognition Accelerator

An FPGA-based handwritten digit recognition accelerator using a **784–32–10 Multi-Layer Perceptron (MLP)**, implemented in Verilog and targeting the Xilinx Artix-7 FPGA family.

The project explores how a neural network trained in software can be converted into a resource-efficient digital hardware accelerator using fixed-point arithmetic, parallel multiply-accumulate operations, and finite-state-machine-based control.

> **Project status:** Under development. Hardware implementation, verification, and performance results will be documented as they are completed.

## Overview

Handwritten digit recognition is a classic machine learning task. Although a neural network can perform inference in software, implementing it on an FPGA provides an opportunity to study digital design, hardware acceleration, numerical precision, and hardware–software integration.

This project aims to implement neural network inference directly in FPGA hardware rather than executing the trained model using a software framework.

The network takes a 28 × 28 grayscale image of a handwritten digit and predicts one of ten classes, from 0 to 9.

## Network Architecture

| Component | Configuration |
|---|---|
| Dataset | MNIST |
| Input image | 28 × 28 pixels |
| Input features | 784 |
| Hidden layer | 32 neurons |
| Hidden activation | ReLU |
| Output layer | 10 neurons |
| Output activation | None; class selected using argmax |
| Network architecture | 784 → 32 → 10 |
| Training framework | Python, TensorFlow / Keras |
| Hardware description language | Verilog |
| Target FPGA family | Xilinx Artix-7 |
| Numerical representation | Fixed-point, planned Q1.7-based implementation |

The model is trained in software. Its weights and biases are then quantized and exported for use by the Verilog inference engine.

The final fixed-point format, bias representation, rounding rules, and accumulator widths will be established through numerical analysis and verification.

## Planned Hardware Architecture

The hardware accelerator is intended to contain the following functional blocks:

- **Input and image memory:** Stores the 784 pixel values for an input image.
- **Weight and bias memory:** Stores the trained and quantized network parameters.
- **Multiply-Accumulate (MAC) units:** Perform the multiplication and accumulation operations required by the neural network.
- **Hidden-layer computation:** Calculates the 32 hidden neuron outputs.
- **ReLU activation:** Sets negative hidden-layer activations to zero.
- **Output-layer computation:** Calculates the ten output scores.
- **Argmax unit:** Selects the digit corresponding to the highest output score.
- **Control FSM:** Coordinates memory access, computation, and completion signalling.
- **UART interface (planned):** Transfers image data and recognition results between a host computer and the FPGA.
- **Display interface (planned):** Provides a way to display the predicted digit, depending on the final board configuration.

The initial architecture considers eight parallel MAC units. Their final organization will depend on FPGA resource usage, memory bandwidth, and timing results.

## Tools and Technologies

| Tool / Technology | Purpose |
|---|---|
| Python | Model preparation, quantization, and reference calculations |
| TensorFlow / Keras | Neural network training and evaluation |
| Verilog | RTL implementation |
| Icarus Verilog / GTKWave | RTL simulation and waveform inspection |
| Xilinx Vivado | Synthesis, implementation, timing analysis, and FPGA programming |
| Git / GitHub | Version control and project documentation |

Tool availability may vary during development.

## Project Workflow

1. **Train the model:** Train and evaluate the MLP on the MNIST dataset.
2. **Quantize the parameters:** Convert floating-point weights and biases into a suitable fixed-point representation.
3. **Build a software reference:** Implement integer inference that reproduces the intended hardware arithmetic.
4. **Export parameters and test vectors:** Generate memory initialization files and test inputs.
5. **Develop the RTL modules:** Implement and simulate the computational and control blocks.
6. **Integrate the accelerator:** Connect the memory, MAC units, activation logic, output selection, and control FSM.
7. **Verify the design:** Compare RTL predictions and intermediate results against the integer reference.
8. **Synthesize and implement:** Evaluate resource utilization and timing in Vivado.
9. **Test on hardware:** Program the target FPGA and validate recognition using known test images.

### Training and exporting weights

The training script uses the 784–32–10 architecture described above and saves
the floating-point model parameters and MNIST test vectors for the FPGA
reference flow. Install TensorFlow and NumPy, then run it from the `python`
directory:

```powershell
cd python
python train_model.py
```

The MNIST dataset is downloaded by Keras on the first run. The script writes:

- `mnist_784_32_10.keras`: the trained Keras model.
- `W1.npy`, `b1.npy`, `W2.npy`, and `b2.npy`: floating-point weights and biases.
- `x_test.npy` and `y_test.npy`: normalized test inputs and labels.
- `baseline_accuracy.csv`: TensorFlow version, training settings, and test metrics.

The dense-layer arrays have shapes `(784, 32)`, `(32,)`, `(32, 10)`, and
`(10,)`, respectively. Quantization is intentionally handled by a later
stage of the FPGA reference flow.

## Verification and Evaluation

The design will be evaluated at multiple levels:

- **Floating-point model accuracy:** Establishes the baseline performance of the trained neural network.
- **Quantized model accuracy:** Measures the effect of converting the network to fixed-point arithmetic.
- **Integer reference correctness:** Validates the software implementation of the intended hardware arithmetic.
- **RTL functional correctness:** Checks that simulated hardware matches the integer reference.
- **FPGA resource utilization:** Records LUT, flip-flop, BRAM, and DSP usage where applicable.
- **Timing performance:** Records the achieved clock frequency and timing-analysis results.
- **Inference latency:** Measures computation cycles separately from image-transfer and display overhead.
- **Hardware validation:** Records results from actual FPGA tests when hardware testing becomes available.

No final accuracy, latency, resource utilization, or timing figures are claimed until they have been measured and documented.

## Repository Structure

The repository is intended to organize the project as follows:

```text
mnist-fpga-accelerator/
├── README.md
├── docs/
│   ├── PROJECT_STATUS.md
│   ├── IMPLEMENTATION_PLAN.md
│   ├── DECISIONS.md
│   └── VERIFICATION_PLAN.md
├── python/
│   ├── train_model.py
│   ├── quantize_model.py
│   └── integer_reference.py
├── rtl/
│   ├── mac_unit.v
│   ├── weight_mem.v
│   ├── image_mem.v
│   ├── relu.v
│   ├── argmax.v
│   ├── control_fsm.v
│   └── mnist_top.v
├── tb/
│   └── testbenches
├── constraints/
├── scripts/
├── results/
└── .gitignore
```

This is the intended organization; the actual repository may differ as implementation progresses.

## Learning Objectives

This project is intended to develop practical understanding of:

- Neural network inference at the RTL level.
- Fixed-point arithmetic and quantization.
- Signed arithmetic, accumulator sizing, and overflow prevention.
- MAC-unit design and parallel computation.
- Memory organization and data movement in FPGA systems.
- Finite-state-machine design and control sequencing.
- RTL simulation, verification, and debugging.
- FPGA synthesis, timing analysis, and resource optimization.
- Hardware–software interfaces and performance measurement.

## Current Status

The project is being developed incrementally, with numerical correctness and verification prioritized before full hardware integration.

Implementation status, test results, design decisions, and known limitations should be tracked in the project documentation. Planned features must not be treated as completed or verified until supporting evidence is available.

## Future Improvements

Potential extensions include:

- Exploring different fixed-point formats and quantization strategies.
- Comparing serial and parallel MAC architectures.
- Optimizing latency, memory usage, and FPGA resource consumption.
- Comparing floating-point, quantized software, and FPGA predictions.
- Investigating alternative network sizes and hardware architectures.

## License

A license has not yet been specified. Add an appropriate open-source license before distributing the project for reuse.

## Numerical Format (Frozen)

All weights, biases, and activations use 8-bit signed fixed-point.

| Component | Format | Scale | Range | Notes |
|-----------|--------|-------|-------|-------|
| Input pixels | Q1.7 | 128 | 0 to 0.992 | MNIST normalised to [0,1] |
| W1 (hidden weights) | Q1.7 | 128 | -1.0 to 0.992 | 0 clipping events |
| b1 (hidden biases) | Q1.7 | 128 | -1.0 to 0.992 | 0 clipping events |
| Hidden activations | Q5.2 | 4 | -32 to 31.75 | Required (Q1.7 overflows) |
| W2 (output weights) | Q1.6 | 64 | -2.0 to 1.984 | Avoids 5 clipping events |
| b2 (output biases) | Q1.6 | 64 | -2.0 to 1.984 | 0 clipping events |
| Layer 2 accumulator | int32 | — | — | Argmax directly, no rescale |

### Deviations from Procedure Document (Revision 1.0)

The procedure assumed Q1.7 for hidden activations. Measurement showed hidden
activations reach 17.2 (float), which exceeds Q1.7 range. Corrected to Q5.2.

The procedure also specified scale 128 for W2. Testing showed 5 clipping events
at 128. Corrected to scale 64 (Q1.6) with zero clipping.

### Hardware Implications

- Inter-layer right-shift: `>> 12` (not `>> 7`)
- Layer 2 bias multiplier: `× 4` (not `× 128`)
- All scales are powers of two → bit-shifts, no multipliers

### Quantised Accuracy

- Float32 baseline: 95.84%
- Q1.7 (128) uniform: 95.60% with 5 clipping events
- **Frozen convention (128, 64): 95.90% with 0 clipping events**
