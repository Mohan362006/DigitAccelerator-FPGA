"""Quantise the trained MNIST model and compare fixed-point scale choices."""

import csv
from pathlib import Path

import numpy as np


REPO_ROOT = Path(__file__).resolve().parents[1]
REFERENCE_DIR = REPO_ROOT / "data" / "model"
DATA_WEIGHTS_DIR = REPO_ROOT / "data" / "weights"
Q_MIN = -128
Q_MAX = 127


def quantise(tensor, scale):
    """Scale and clip a floating-point tensor to signed int8 values."""
    scaled = tensor * scale
    clip_count = int(np.count_nonzero((scaled < Q_MIN) | (scaled > Q_MAX)))
    quantised = np.clip(np.rint(scaled), Q_MIN, Q_MAX).astype(np.int8)
    return quantised, clip_count


def integer_forward(x_test, W1_q, b1_q, W2_q, b2_q):
    x_q = np.rint(x_test[:1000].reshape(1000, -1) * 128).astype(np.int32)

    hidden_acc = x_q @ W1_q.astype(np.int32)
    hidden_acc += b1_q.astype(np.int32) * 128
    hidden_q = np.right_shift(np.maximum(hidden_acc, 0), 12)
    hidden_q = np.clip(hidden_q, -128, 127).astype(np.int8)

    output_acc = hidden_q @ W2_q.astype(np.int32)
    output_acc += b2_q.astype(np.int32) * 4
    return np.argmax(output_acc, axis=1)


def main():
    REFERENCE_DIR.mkdir(parents=True, exist_ok=True)
    DATA_WEIGHTS_DIR.mkdir(parents=True, exist_ok=True)

    tensors = {
        name: np.load(REFERENCE_DIR / f"{name}.npy")
        for name in ("W1", "b1", "W2", "b2")
    }
    x_test = np.load(REFERENCE_DIR / "x_test.npy")
    y_test = np.load(REFERENCE_DIR / "y_test.npy")[:1000]

    print("Uniform scale baseline (128):")
    for name, tensor in tensors.items():
        scaled = tensor * 128
        _, clip_count = quantise(tensor, 128)
        print(
            f"{name}: float min={tensor.min():.6f}, "
            f"float max={tensor.max():.6f}, scaled min={scaled.min():.6f}, "
            f"scaled max={scaled.max():.6f}, clipping={clip_count}"
        )

    candidates = (
        (128, 128),
        (128, 96),
        (128, 80),
        (128, 64),
        (96, 96),
        (96, 64),
        (64, 64),
    )
    results = []

    for w1_scale, w2_scale in candidates:
        W1_q, W1_clipping = quantise(tensors["W1"], w1_scale)
        b1_q, b1_clipping = quantise(tensors["b1"], w1_scale)
        W2_q, W2_clipping = quantise(tensors["W2"], w2_scale)
        b2_q, b2_clipping = quantise(tensors["b2"], w2_scale)

        predictions = integer_forward(x_test, W1_q, b1_q, W2_q, b2_q)
        accuracy = float(np.mean(predictions == y_test))
        total_clipping = W1_clipping + b1_clipping + W2_clipping + b2_clipping
        results.append(
            {
                "w1_scale": w1_scale,
                "w2_scale": w2_scale,
                "total_clipping": total_clipping,
                "accuracy": accuracy,
            }
        )

    with (REFERENCE_DIR / "scale_experiment.csv").open(
        "w", newline="", encoding="utf-8"
    ) as csv_file:
        writer = csv.DictWriter(
            csv_file,
            fieldnames=("w1_scale", "w2_scale", "total_clipping", "accuracy"),
        )
        writer.writeheader()
        writer.writerows(results)

    print("\nScale experiment results:")
    print("w1_scale  w2_scale  total_clipping  accuracy")
    for result in results:
        print(
            f"{result['w1_scale']:>8}  {result['w2_scale']:>8}  "
            f"{result['total_clipping']:>15}  {result['accuracy']:.4f}"
        )


if __name__ == "__main__":
    main()
