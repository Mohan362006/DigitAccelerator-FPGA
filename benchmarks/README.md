# Benchmarks: 20-image validation and Edge AI comparison

This directory contains only the benchmark analysis requested for the completed project:

1. the selected **20-image hardware validation result**, and
2. the tangible difference between this FPGA-based **Edge AI** design and a conventional **Cloud AI** inference deployment.

The broader software, synthesis, timing, power, resource, and verification evidence is kept in [`../results/`](../results/).

## 1. Twenty-image hardware validation

The 20 images are deterministic exported MNIST vectors stored in [`../data/input-vectors/`](../data/input-vectors/). The physical-board evidence is [`../results/hardware-validation/hardware_test_log.csv`](../results/hardware-validation/hardware_test_log.csv).

### Aggregate result

| Measure | Result | Meaning |
|---|---:|---|
| Images tested on the FPGA | 20 | A selected validation sample, not the complete MNIST test set |
| Hardware/reference agreement | **20/20 = 100%** | Every board prediction matched the integer software reference |
| Hardware classification correctness | **19/20 = 95%** | 19 board predictions matched the ground-truth labels |
| Reference disagreement with label | 1 image | The one mismatch is shared with the reference path rather than being a hardware arithmetic disagreement |
| Compute latency | **25,492 cycles** | Stable accelerator computation count for the tested design |
| Compute time | **509.84 µs** | 25,492 cycles at the internal 50 MHz compute clock |
| Host UART round trip | **75.44 ms** | Includes serial transfer, FPGA computation, and host-side overhead |

### What the 20 images demonstrate

| Observation | Tangible evidence | Engineering interpretation |
|---|---|---|
| The RTL arithmetic is consistent with the intended reference | 20/20 hardware/reference agreement | The quantized weights, fixed-point shifts, accumulators, and argmax behavior are aligned for this validation set |
| The board executes the complete inference path | All 20 images produced a hardware response and cycle measurement | The UART input path, control FSM, datapath, output path, and completion signaling operate together |
| The single classification error is not a hardware/reference divergence | Hardware label accuracy is 19/20, while hardware/reference agreement is 20/20 | The reference prediction and hardware prediction agree even for the image whose prediction differs from its label |
| The accelerator has deterministic compute behavior | 25,492-cycle compute result at 50 MHz | Internal inference latency is predictable and separate from communication latency |
| Communication dominates end-to-end time | 509.84 µs compute versus 75.44 ms round trip | UART transfer, not the neural-network datapath, is the main source of interactive delay in this setup |

### Scope limitation

This is a 20-image physical validation benchmark. It supports claims about implementation agreement and successful board operation, but it must not be presented as a full-dataset MNIST accuracy result. The complete software baseline and fixed-point accuracy, together with synthesis and implementation measurements, are recorded under [`../results/`](../results/).

## 2. Edge AI versus Cloud AI for this project

The project is an Edge AI implementation because the trained model is executed locally on the FPGA instead of sending each image to a remote inference service. The comparison below uses tangible observations from this project; it does not claim that a separate cloud deployment was measured.

| Dimension | This FPGA Edge AI implementation | Typical Cloud AI implementation | Tangible project observation |
|---|---|---|---|
| Inference location | Basys 3 / Artix-7 FPGA beside the data source | Remote data-center GPU, CPU, or accelerator | The committed bitstream performs the 784→32→10 inference locally |
| Input data movement | 784 image bytes travel from the host to the board over UART | Image data travels through a network connection to a remote service | The project measures a 75.44 ms host round trip; no internet request is required for inference |
| Compute latency | Deterministic 25,492 cycles, or 509.84 µs at 50 MHz | Depends on network, queueing, service load, and remote execution | The FPGA compute portion is directly observable and repeatable in the hardware log |
| End-to-end latency boundary | UART transfer plus local compute | Upload plus network round trip plus cloud compute plus response download | The 68.32 ms UART wire floor explains most of the measured 75.44 ms round trip |
| Connectivity | Can continue inferring after deployment without internet access | Normally depends on a network path and reachable service | The board validation procedure needs the board and serial link, not cloud connectivity |
| Data privacy | Images remain within the local host/board path | Images are normally transmitted to infrastructure outside the device boundary | The project does not require sending MNIST images to a third party for inference |
| Determinism | Fixed RTL datapath, fixed-point arithmetic, and fixed cycle count | Shared service load and network conditions can vary | 25,492-cycle compute behavior is a concrete local determinism result |
| Resource profile | Small fixed-function accelerator: 627 LUTs, 367 FFs, 8.5 BRAM, 1 DSP48 | Elastic remote resources hidden behind an API | The FPGA resource figures are measured in Vivado and retained in `results/` |
| Model updates | Require regenerating memory files/bitstream and redeploying hardware | Usually update the server-side model centrally | Edge deployment trades local control and privacy for less convenient updates |
| Best fit demonstrated here | Low-bandwidth, local, deterministic classification | Large-scale centralized inference and rapid model iteration | This project proves the local inference path; it does not benchmark cloud throughput or cost |

### Conclusion

For this project, Edge AI means that the model's inference decision is made close to the source on dedicated hardware. The strongest tangible evidence is the complete local path: 20/20 agreement with the integer reference, a repeatable 25,492-cycle compute latency, and no cloud dependency. Cloud AI would generally offer easier centralized model updates and scalable shared compute, but it would add network dependence and move image processing outside the local device boundary. The project demonstrates the Edge AI path; it does not claim a measured cloud-versus-FPGA speed, cost, or accuracy victory.
