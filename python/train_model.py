"""Train the floating-point MNIST model and export FPGA reference artifacts."""

import csv
from pathlib import Path

import numpy as np
import tensorflow as tf
from tensorflow import keras
from tensorflow.keras import layers


INPUT_SIZE = 784
HIDDEN_SIZE = 32
OUTPUT_SIZE = 10
EPOCHS = 10
BATCH_SIZE = 128
VALIDATION_SPLIT = 0.1
REPO_ROOT = Path(__file__).resolve().parents[1]
REFERENCE_DIR = REPO_ROOT / "data" / "model"


def main():
    REFERENCE_DIR.mkdir(parents=True, exist_ok=True)

    (x_train, y_train), (x_test, y_test) = keras.datasets.mnist.load_data()
    x_train = x_train.astype(np.float32) / 255.0
    x_test = x_test.astype(np.float32) / 255.0

    print("x_train shape:", x_train.shape)
    print("y_train shape:", y_train.shape)
    print("x_test shape:", x_test.shape)
    print("y_test shape:", y_test.shape)

    model = keras.Sequential(
        [
            keras.Input(shape=(28, 28)),
            layers.Flatten(),
            layers.Dense(HIDDEN_SIZE, activation="relu", name="hidden"),
            layers.Dense(OUTPUT_SIZE, activation=None, name="output"),
        ]
    )
    model.compile(
        optimizer="adam",
        loss=keras.losses.SparseCategoricalCrossentropy(from_logits=True),
        metrics=["accuracy"],
    )
    model.summary()

    model.fit(
        x_train,
        y_train,
        epochs=EPOCHS,
        batch_size=BATCH_SIZE,
        validation_split=VALIDATION_SPLIT,
        verbose=2,
    )

    test_loss, test_accuracy = model.evaluate(x_test, y_test, verbose=0)
    print("test loss:", test_loss)
    print("test accuracy:", test_accuracy)

    model.save(REFERENCE_DIR / "mnist_784_32_10.keras")

    W1, b1 = model.layers[1].get_weights()
    W2, b2 = model.layers[2].get_weights()
    parameters = {"W1": W1, "b1": b1, "W2": W2, "b2": b2}

    for name, values in parameters.items():
        print(
            f"{name}: shape={values.shape}, min={values.min()}, "
            f"max={values.max()}, mean={values.mean()}, std={values.std()}"
        )
        np.save(REFERENCE_DIR / f"{name}.npy", values)

    np.save(REFERENCE_DIR / "x_test.npy", x_test)
    np.save(REFERENCE_DIR / "y_test.npy", y_test)

    with (REFERENCE_DIR / "baseline_accuracy.csv").open(
        "w", newline="", encoding="utf-8"
    ) as csv_file:
        writer = csv.writer(csv_file)
        writer.writerow(["metric", "value"])
        writer.writerows(
            [
                ["tensorflow_version", tf.__version__],
                ["epochs", EPOCHS],
                ["batch_size", BATCH_SIZE],
                ["validation_split", VALIDATION_SPLIT],
                ["test_accuracy", test_accuracy],
                ["test_loss", test_loss],
            ]
        )


if __name__ == "__main__":
    main()
