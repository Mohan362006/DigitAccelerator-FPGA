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
