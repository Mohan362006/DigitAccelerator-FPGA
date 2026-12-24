"""Export deterministic MNIST debug images for RTL and UART testing."""

import csv
from pathlib import Path

import numpy as np


REPO_ROOT = Path(__file__).resolve().parents[1]
REFERENCE_DIR = REPO_ROOT / "data" / "model"
IMAGES_DIR = REPO_ROOT / "data" / "input-vectors"
NUM_DEBUG_IMAGES = 20
INPUT_SCALE = 128


def write_mem_file(pixels_q, path):
    """Write quantized pixels as one uppercase hexadecimal value per line."""
    with path.open("w", encoding="ascii") as mem_file:
        for value in pixels_q:
            mem_file.write("{:02X}\n".format(np.uint8(value)))


def main():
    IMAGES_DIR.mkdir(parents=True, exist_ok=True)

    x_test = np.load(REFERENCE_DIR / "x_test.npy")
    y_test = np.load(REFERENCE_DIR / "y_test.npy")

    reference_predictions = {}
    with (REFERENCE_DIR / "reference_predictions.csv").open(
        newline="", encoding="utf-8"
    ) as predictions_file:
        for row in csv.DictReader(predictions_file):
            reference_predictions[int(row["image_index"])] = int(
                row["reference_prediction"]
            )

    selected_indices = []
    for label in range(10):
        first_index = int(np.flatnonzero(y_test == label)[0])
        selected_indices.append(first_index)

    for image_index in range(len(x_test)):
        if image_index not in selected_indices:
            selected_indices.append(image_index)
        if len(selected_indices) == NUM_DEBUG_IMAGES:
            break

    selected_indices = sorted(selected_indices)
    if len(selected_indices) != NUM_DEBUG_IMAGES:
        raise ValueError(
            f"Expected {NUM_DEBUG_IMAGES} unique debug images, "
            f"got {len(selected_indices)}"
        )

    manifest_rows = []
    true_labels = []
    predictions = []
    for image_index in selected_indices:
        pixels_q = np.clip(
            np.rint(x_test[image_index].flatten() * INPUT_SCALE),
            -128,
            127,
        ).astype(np.int8)
        mem_file = f"image_{image_index}.mem"
        write_mem_file(pixels_q, IMAGES_DIR / mem_file)

        true_label = int(y_test[image_index])
        reference_prediction = reference_predictions[image_index]
        manifest_rows.append(
            [image_index, true_label, reference_prediction, mem_file]
        )
        true_labels.append(true_label)
        predictions.append(reference_prediction)

    with (IMAGES_DIR / "debug_images.csv").open(
        "w", newline="", encoding="utf-8"
    ) as manifest_file:
        writer = csv.writer(manifest_file)
        writer.writerow(
            ["image_index", "true_label", "reference_prediction", "mem_file"]
        )
        writer.writerows(manifest_rows)

    print(f"Total images: {len(selected_indices)}")
    print(f"Indices: {selected_indices}")
    print(f"True labels: {true_labels}")
    print(f"Reference predictions: {predictions}")


if __name__ == "__main__":
    main()
