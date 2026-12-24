"""Quantise trained MLP parameters and export neuron-major Verilog memories."""

import csv
from pathlib import Path

import numpy as np


REPO_ROOT = Path(__file__).resolve().parents[1]
REFERENCE_DIR = REPO_ROOT / "data" / "model"
DATA_WEIGHTS_DIR = REPO_ROOT / "data" / "weights"
Q_MIN = -128
Q_MAX = 127
W1_SCALE = 128
B1_SCALE = 128
W2_SCALE = 64
B2_SCALE = 64


def quantise(tensor, scale):
    """Scale a tensor to int8, returning the values and clipping count."""
    scaled = tensor * scale
    clip_count = int(np.count_nonzero((scaled < Q_MIN) | (scaled > Q_MAX)))
    quantised = np.clip(np.rint(scaled), Q_MIN, Q_MAX).astype(np.int8)
    return quantised, clip_count


def to_mem_file(arr, path):
    """Write flattened signed int8 values as two-digit uppercase hex."""
    with path.open("w", encoding="ascii") as mem_file:
        for value in arr.flatten():
            mem_file.write("{:02X}\n".format(np.uint8(value)))


def print_mem_sanity_check(path):
    """Print the first and last five lines of a memory initialization file."""
    lines = path.read_text(encoding="ascii").splitlines()
    print(f"{path.name} first 5: {lines[:5]}")
    print(f"{path.name} last 5: {lines[-5:]}")


def main():
    DATA_WEIGHTS_DIR.mkdir(parents=True, exist_ok=True)

    tensors = {
        name: np.load(REFERENCE_DIR / f"{name}.npy")
        for name in ("W1", "b1", "W2", "b2")
    }
    scales = {
        "W1": W1_SCALE,
        "b1": B1_SCALE,
        "W2": W2_SCALE,
        "b2": B2_SCALE,
    }

    quantised = {}
    clipping = {}
    for name, tensor in tensors.items():
        quantised[name], clipping[name] = quantise(tensor, scales[name])
        print(f"{name} clipping count: {clipping[name]}")

    print("Shapes before transpose:")
    print(f"W1: {quantised['W1'].shape}")
    print(f"W2: {quantised['W2'].shape}")

    quantised["W1"] = quantised["W1"].T
    quantised["W2"] = quantised["W2"].T

    print("Shapes after transpose:")
    print(f"W1: {quantised['W1'].shape}")
    print(f"W2: {quantised['W2'].shape}")

    for name in ("W1", "b1", "W2", "b2"):
        np.save(REFERENCE_DIR / f"{name}_q.npy", quantised[name])

    with (REFERENCE_DIR / "quantisation_report.csv").open(
        "w", newline="", encoding="utf-8"
    ) as csv_file:
        writer = csv.writer(csv_file)
        writer.writerow(
            ["tensor", "float_min", "float_max", "scale", "clip_count", "format"]
        )
        for name in ("W1", "b1", "W2", "b2"):
            writer.writerow(
                [
                    name,
                    tensors[name].min(),
                    tensors[name].max(),
                    scales[name],
                    clipping[name],
                    "Q1.7" if name in ("W1", "b1") else "Q1.6",
                ]
            )

    weights = np.concatenate(
        (quantised["W1"].flatten(), quantised["W2"].flatten())
    )
    weights_path = DATA_WEIGHTS_DIR / "weights.mem"
    to_mem_file(weights, weights_path)
    print(f"weights.mem total entries: {weights.size}")

    biases = np.concatenate((quantised["b1"], quantised["b2"]))
    biases_path = DATA_WEIGHTS_DIR / "biases.mem"
    to_mem_file(biases, biases_path)
    print(f"biases.mem total entries: {biases.size}")

    print_mem_sanity_check(weights_path)
    print_mem_sanity_check(biases_path)


if __name__ == "__main__":
    main()
