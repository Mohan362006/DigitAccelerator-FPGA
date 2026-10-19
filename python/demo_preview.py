"""Quick demo preview: show original vs quantised image."""

import numpy as np
import matplotlib.pyplot as plt
from pathlib import Path

REFERENCE_DIR = Path("../data/reference")
IMAGES_DIR = Path("../data/images")


def load_mem_image(path):
    with open(path, "r") as f:
        values = [int(line.strip(), 16) for line in f if line.strip()]
    arr = np.array(values, dtype=np.uint8).astype(np.int8).astype(np.float32)
    return arr / 128.0


x_test = np.load(REFERENCE_DIR / "x_test.npy")
y_test = np.load(REFERENCE_DIR / "y_test.npy")

img_q = load_mem_image(IMAGES_DIR / "image_0.mem").reshape(28, 28)

fig, axes = plt.subplots(1, 2, figsize=(8, 4))
axes[0].imshow(x_test[0], cmap="gray")
axes[0].set_title(f"Original float32 — true label {y_test[0]}")
axes[0].axis("off")

axes[1].imshow(img_q, cmap="gray")
axes[1].set_title("Quantised Q1.7 — sent over UART")
axes[1].axis("off")

plt.tight_layout()
plt.show()