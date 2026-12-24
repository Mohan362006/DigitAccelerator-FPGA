"""Validate the 20-bit integer forward pass used by the FPGA."""

import csv
import sys
from pathlib import Path

import numpy as np


REPO_ROOT = Path(__file__).resolve().parents[1]
REFERENCE_DIR = REPO_ROOT / "data" / "model"
ACC_BITS = 20
ACC_MAX = (1 << (ACC_BITS - 1)) - 1
ACC_MIN = -(1 << (ACC_BITS - 1))
INPUT_SCALE = 128
W1_BIAS_MUL = 128
HIDDEN_SHIFT = 12
W2_BIAS_MUL = 4

MAX_HIDDEN_ACCUMULATORS = np.zeros(32, dtype=np.int64)
MAX_OUTPUT_ACCUMULATORS = np.zeros(10, dtype=np.int64)
HIDDEN_OVERFLOW = np.zeros(32, dtype=bool)
OUTPUT_OVERFLOW = np.zeros(10, dtype=bool)


def _check_accumulator(value, layer, neuron):
    """Track an accumulator and assert that it fits the hardware width."""
    value_int = int(value)
    if layer == "hidden":
        MAX_HIDDEN_ACCUMULATORS[neuron] = max(
            MAX_HIDDEN_ACCUMULATORS[neuron], abs(value_int)
        )
        overflow = value_int < ACC_MIN or value_int > ACC_MAX
        HIDDEN_OVERFLOW[neuron] |= overflow
    else:
        MAX_OUTPUT_ACCUMULATORS[neuron] = max(
            MAX_OUTPUT_ACCUMULATORS[neuron], abs(value_int)
        )
        overflow = value_int < ACC_MIN or value_int > ACC_MAX
        OUTPUT_OVERFLOW[neuron] |= overflow

    if overflow:
        print(f"{layer} neuron {neuron} accumulator out of range: {value_int}")
        raise AssertionError(
            f"{layer} neuron {neuron} accumulator exceeds {ACC_BITS}-bit range"
        )


def reference_inference(pixels_q, W1_q, b1_q, W2_q, b2_q):
    """Run one image through the explicit integer hardware reference path."""
    hidden = np.zeros(32, dtype=np.int8)
    for neuron in range(32):
        accumulator = np.int32(0)
        for feature in range(784):
            accumulator = np.int32(
                accumulator
                + np.int32(pixels_q[feature]) * np.int32(W1_q[neuron, feature])
            )
        accumulator = np.int32(
            accumulator + np.int32(b1_q[neuron]) * np.int32(W1_BIAS_MUL)
        )
        _check_accumulator(accumulator, "hidden", neuron)
        accumulator = np.maximum(accumulator, np.int32(0))
        hidden_value = np.right_shift(accumulator, HIDDEN_SHIFT)
        hidden[neuron] = np.int8(np.clip(hidden_value, -128, 127))

    logits = np.zeros(10, dtype=np.int32)
    for neuron in range(10):
        accumulator = np.int32(0)
        for hidden_neuron in range(32):
            accumulator = np.int32(
                accumulator
                + np.int32(hidden[hidden_neuron])
                * np.int32(W2_q[neuron, hidden_neuron])
            )
        accumulator = np.int32(
            accumulator + np.int32(b2_q[neuron]) * np.int32(W2_BIAS_MUL)
        )
        _check_accumulator(accumulator, "output", neuron)
        logits[neuron] = accumulator

    return int(np.argmax(logits)), logits, hidden


def main():
    W1_q = np.load(REFERENCE_DIR / "W1_q.npy")
    b1_q = np.load(REFERENCE_DIR / "b1_q.npy")
    W2_q = np.load(REFERENCE_DIR / "W2_q.npy")
    b2_q = np.load(REFERENCE_DIR / "b2_q.npy")
    x_test = np.load(REFERENCE_DIR / "x_test.npy")
    y_test = np.load(REFERENCE_DIR / "y_test.npy")

    predictions = []
    matches = []
    overflow_events = 0

    for image_index, image in enumerate(x_test):
        pixels_q = np.rint(image.flatten() * INPUT_SCALE).astype(np.int32)
        pixels_q = np.clip(pixels_q, -128, 127).astype(np.int32)
        try:
            prediction, _, _ = reference_inference(
                pixels_q, W1_q, b1_q, W2_q, b2_q
            )
            match = prediction == int(y_test[image_index])
        except AssertionError:
            overflow_events += 1
            prediction = -1
            match = False

        predictions.append(prediction)
        matches.append(match)

    accuracy = float(np.mean(np.asarray(matches, dtype=np.float32)))
    print(f"Reference accuracy: {accuracy:.6f}")
    print(f"Total overflow events: {overflow_events}")

    with (REFERENCE_DIR / "reference_predictions.csv").open(
        "w", newline="", encoding="utf-8"
    ) as csv_file:
        writer = csv.writer(csv_file)
        writer.writerow(
            ["image_index", "true_label", "reference_prediction", "match"]
        )
        for image_index, (prediction, match) in enumerate(
            zip(predictions, matches)
        ):
            writer.writerow(
                [image_index, y_test[image_index], prediction, match]
            )

    with (REFERENCE_DIR / "accumulator_validation.csv").open(
        "w", newline="", encoding="utf-8"
    ) as csv_file:
        writer = csv.writer(csv_file)
        writer.writerow(["layer", "neuron", "max_abs_accumulator", "limit", "overflow"])
        for layer, maximums, overflows in (
            ("hidden", MAX_HIDDEN_ACCUMULATORS, HIDDEN_OVERFLOW),
            ("output", MAX_OUTPUT_ACCUMULATORS, OUTPUT_OVERFLOW),
        ):
            for neuron, maximum in enumerate(maximums):
                writer.writerow(
                    [layer, neuron, maximum, ACC_MAX, bool(overflows[neuron])]
                )

    if overflow_events:
        print("WARNING: one or more accumulators exceeded the 20-bit signed range.")
        sys.exit(1)


if __name__ == "__main__":
    main()
