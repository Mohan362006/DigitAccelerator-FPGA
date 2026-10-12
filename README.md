# Digit-recognition-accelerator-using-FPGA

FPGA-based MNIST digit recognition accelerator targeting Artix-7 (Basys 3 class), using a 784→32→10 MLP and fixed-point RTL inference.

## Current repository status

This repository is in **Phase 1 — Repository and Environment**.

- Python training/quantization/export pipeline: **NOT STARTED**
- Integer reference model: **NOT STARTED**
- RTL modules and testbenches: **NOT STARTED**
- Synthesis/timing/hardware bring-up: **NOT STARTED**

See `/home/runner/work/Digit-recognition-accelerator-using-FPGA/Digit-recognition-accelerator-using-FPGA/docs/PROJECT_STATUS.md` for the latest verified progress.

## Target architecture

- Input: 28×28 grayscale (784 values)
- Hidden layer: 32 neurons, ReLU
- Output layer: 10 logits (digit 0–9)
- Inference decision: argmax(logits), no softmax required

## Planned repository layout

This layout will be populated incrementally as implementation proceeds:

```text
README.md
CHANGELOG.md
.gitignore
docs/
python/
rtl/
tb/
constraints/
scripts/
host/
results/
```

## Environment and tooling

### Verified in this cloud session

- Git operations (local): available
- Python/TensorFlow: **not yet verified in this session**
- RTL simulators (Icarus/Vivado): **not yet verified in this session**
- Vivado synthesis/implementation: **not available in this session unless installed externally**
- Physical FPGA access: **not available in this session**

### Reproducible setup (to be used once scripts are added)

From `/home/runner/work/Digit-recognition-accelerator-using-FPGA/Digit-recognition-accelerator-using-FPGA`:

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r python/requirements.txt
```

If Vivado is unavailable, use Python model + RTL simulation only and mark synthesis/hardware steps as **BLOCKED**.

## Documentation index

- `/home/runner/work/Digit-recognition-accelerator-using-FPGA/Digit-recognition-accelerator-using-FPGA/docs/PROJECT_STATUS.md`
- `/home/runner/work/Digit-recognition-accelerator-using-FPGA/Digit-recognition-accelerator-using-FPGA/docs/IMPLEMENTATION_PLAN.md`
- `/home/runner/work/Digit-recognition-accelerator-using-FPGA/Digit-recognition-accelerator-using-FPGA/docs/DECISIONS.md`
- `/home/runner/work/Digit-recognition-accelerator-using-FPGA/Digit-recognition-accelerator-using-FPGA/docs/VERIFICATION_PLAN.md`

## Next highest-priority task

Implement **Phase 2 baseline training pipeline** (`python/train.py` + `python/requirements.txt`) with deterministic seed logging and saved metrics, then verify by actually running training/evaluation commands and recording observed results.
