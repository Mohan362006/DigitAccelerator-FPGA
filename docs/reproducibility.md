# Reproducibility guide

Run commands from the repository root. The Python scripts resolve data paths from their own location, so they do not depend on the shell's current directory.

## 1. Software reference and export

Install the dependencies needed for the selected stage. TensorFlow/Keras is required for training; NumPy is required for the reference and export stages.

```bash
python3 python/train_model.py
python3 python/quantize_model.py
python3 python/quantize_export.py
python3 python/integer_reference.py
python3 python/export_test_vectors.py
```

The committed `data/model/`, `data/input-vectors/`, `data/weights/`, and `data/observations/` files preserve the final artifacts used for the reported run. Re-running training can produce different weights unless the same software versions and random seeds are used.

## 2. RTL verification

Use a Verilog simulator from the repository root. A focused example is:

```bash
iverilog -g2012 -o /tmp/tb_mac -s tb_mac_unit \
  rtl/mac_unit.v tests/rtl/tb_mac_unit.v
vvp /tmp/tb_mac
```

For the full suite, use the simulator project/source list appropriate to the environment, with `rtl/*.v` as design sources and `tests/rtl/*.v` as simulation sources. The memory modules expect the committed files under `data/` to be visible from the simulator working directory.

## 3. Synthesis and implementation

Open the RTL and [`constraints/basys3_mnist.xdc`](../constraints/basys3_mnist.xdc) in Vivado, target the intended Artix-7/Basys 3 device, and regenerate synthesis/implementation reports. Compare new reports with the committed files in [`../results/synthesis/`](../results/synthesis/). The committed bitstream is [`../hardware/mnist_top.bit`](../hardware/mnist_top.bit).

## 4. Physical validation

Follow [`execution-procedure.docx`](execution-procedure.docx) to program the board and run the UART host. The host script is `python/host_uart.py`; it expects a serial port and writes its CSV log to `results/hardware-validation/hardware_test_log.csv`. Do not interpret the UART round-trip time as pure neural-network compute time: the 784-byte transfer dominates it.

## Evidence boundaries

- `data/observations/` contains numerical/software investigations.
- `results/verification/` contains RTL verification evidence.
- `results/synthesis/` contains Vivado implementation reports.
- `results/hardware-validation/` contains physical-board validation evidence.
- `benchmarks/` summarizes the numbers while preserving these distinctions.
