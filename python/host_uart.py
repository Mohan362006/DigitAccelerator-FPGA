#!/usr/bin/env python3
"""
host_uart.py - Host-side driver for the FPGA MNIST accelerator (784-32-10 MLP).

Existing FPGA protocol (unchanged: no header, no checksum, no framing):
  Host -> FPGA : exactly 784 bytes, one unsigned quantized pixel per byte,
                 in the order stored in the .mem file
  FPGA -> Host : exactly 3 bytes  [digit (0-9), cycles_high, cycles_low]
                 cycles = (cycles_high << 8) | cycles_low
  UART         : 115200 baud, 8 data bits, no parity, 1 stop bit (8N1)
  FPGA clock   : 50 MHz  ->  execution_time_s = cycles / 50_000_000

Installation (Windows / Linux / macOS):
    pip install pyserial numpy matplotlib
  (matplotlib is only needed for --demo; the script still runs without it.)

Usage (run from the project root):
    python host_uart.py --port COM3              # test every image in the manifest
    python host_uart.py --port COM3 --demo       # first image only, with plot
    python host_uart.py --port COM3 --recover    # try to resync after a UART failure
  Linux/macOS: use e.g. --port /dev/ttyUSB0.

Exit codes: 0 = every image succeeded
            1 = some images failed or were skipped
            2 = no image could be tested (setup or communication error)

----------------------------------------------------------------------------
PROTOCOL LIMITATION AND RECOVERY STRATEGY
----------------------------------------------------------------------------
The FPGA response has no header and the 784-byte input has no start marker.
The RTL simply counts received bytes. The host therefore CANNOT detect that
the FPGA's byte counter is out of step. If one pixel byte is lost (UART
overrun, glitch), the FPGA waits for one more byte: the host sees a timeout,
and every later image would be shifted and would give plausible but wrong
results.

Policy of this script:
  * After ANY communication failure it stops (nothing is silently continued).
    Unprocessed images are logged as SKIPPED_AFTER_COMM_FAILURE.
  * With --recover it tries the only resync that needs no RTL change: it sends
    sacrificial 0x00 bytes ONE AT A TIME and waits briefly after each. When the
    FPGA answers, it has just completed a frame, so the next byte starts a new
    one. That answer is discarded and never used for statistics. It takes up to
    784 bytes (about 25 s worst case) and ASSUMES the FPGA returns to its idle
    state after every response. If the FPGA never answers, reset the board.
  * The failed image is never retried automatically and never counted.
"""

import argparse
import csv
import os
import re
import sys
import time

import numpy as np
import serial  # pyserial

# ------------------------------ Configuration ------------------------------
BAUD_RATE = 115200
FPGA_CLOCK_HZ = 50_000_000
IMAGE_SIDE = 28
NUM_PIXELS = IMAGE_SIDE * IMAGE_SIDE   # 784
NUM_CLASSES = 10
RESPONSE_LEN = 3                       # digit, cycles_high, cycles_low
MAX_CYCLE_COUNT = 0xFFFF               # 16-bit counter limit

SERIAL_TIMEOUT_S = 5.0     # response timeout (generous; the UART transfer itself is ~68 ms)
WRITE_TIMEOUT_S = 5.0
SETTLE_TIME_S = 2.0        # pause after opening the port (some adapters reset the board)
TRAILING_CHECK_S = 0.02    # wait this long to detect unexpected extra response bytes
DRAIN_QUIET_S = 0.2        # line must be silent this long to count as drained
DRAIN_MAX_S = 5.0          # give up on a line that never goes quiet
PROBE_TIMEOUT_S = 0.03     # per-byte wait during resync (USB-UART latency)

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
MANIFEST_PATH = os.path.join(REPO_ROOT, "data", "input-vectors", "debug_images.csv")
X_TEST_PATH = os.path.join(REPO_ROOT, "data", "model", "x_test.npy")
LOG_PATH = os.path.join(REPO_ROOT, "results", "hardware-validation", "hardware_test_log.csv")

MANIFEST_COLUMNS = ("image_index", "true_label", "reference_prediction", "mem_file")
LOG_COLUMNS = (
    "image_index", "true_label", "reference_prediction", "hw_prediction",
    "cycles", "execution_time_us", "reference_match", "classification_correct",
    "status",
)

STATUS_OK = "OK"
STATUS_SKIPPED_COMM = "SKIPPED_AFTER_COMM_FAILURE"
STATUS_SKIPPED_INTERRUPT = "SKIPPED_USER_INTERRUPT"

EXIT_OK, EXIT_SOME_FAILED, EXIT_NOTHING_TESTED = 0, 1, 2

_HEX_TOKEN = re.compile(r"[0-9A-Fa-f]+")


# -------------------------------- Exceptions --------------------------------
class ManifestError(Exception):
    """The manifest is missing, malformed or empty."""


class ReferenceDataError(Exception):
    """x_test.npy is missing or has an unusable shape/type."""


class ImageDataError(Exception):
    """One image's .mem data is unusable. `status` is written to the CSV log."""

    def __init__(self, status, message):
        super().__init__(message)
        self.status = status


class CommError(Exception):
    """
    A UART failure. `status` is written to the CSV log. `recoverable` is True
    when the serial link itself is still alive, so a resync attempt makes sense.
    """

    def __init__(self, status, message, recoverable=False):
        super().__init__(message)
        self.status = status
        self.recoverable = recoverable


# ------------------------------ Manifest / data ------------------------------
def _parse_int_field(raw_row, name, line_no, low, high=None):
    """Parse one integer manifest field and enforce its range."""
    text = raw_row.get(name)
    try:
        value = int(str(text).strip())
    except (TypeError, ValueError):
        raise ManifestError(
            f"{MANIFEST_PATH} line {line_no}: '{name}' is not an integer ({text!r})"
        ) from None
    if value < low or (high is not None and value > high):
        bound = f">= {low}" if high is None else f"in {low}..{high}"
        raise ManifestError(
            f"{MANIFEST_PATH} line {line_no}: '{name}' must be {bound}, got {value}")
    return value


def load_manifest(path=MANIFEST_PATH):
    """
    Read the manifest CSV into a list of dicts with validated fields:
    image_index, true_label, reference_prediction, mem_file.
    Raises ManifestError for a missing file, wrong columns, bad rows or no rows.
    """
    rows = []
    try:
        with open(path, newline="", encoding="utf-8-sig") as handle:
            reader = csv.DictReader(handle)
            if reader.fieldnames is None:
                raise ManifestError(f"Manifest {path} is empty")
            reader.fieldnames = [name.strip() for name in reader.fieldnames]
            missing = [c for c in MANIFEST_COLUMNS if c not in reader.fieldnames]
            if missing:
                raise ManifestError(
                    f"Manifest {path} is missing column(s): {', '.join(missing)} "
                    f"(found: {', '.join(reader.fieldnames)})")
            for line_no, raw in enumerate(reader, start=2):
                if not any((v or "").strip() for v in raw.values() if isinstance(v, str)):
                    continue  # ignore completely blank lines
                mem_file = (raw.get("mem_file") or "").strip()
                if not mem_file:
                    raise ManifestError(f"{path} line {line_no}: 'mem_file' is empty")
                rows.append({
                    "image_index": _parse_int_field(raw, "image_index", line_no, 0),
                    "true_label": _parse_int_field(raw, "true_label", line_no, 0, NUM_CLASSES - 1),
                    "reference_prediction": _parse_int_field(
                        raw, "reference_prediction", line_no, 0, NUM_CLASSES - 1),
                    "mem_file": mem_file,
                })
    except FileNotFoundError:
        raise ManifestError(f"Manifest not found: {path}") from None
    except (OSError, UnicodeDecodeError, csv.Error) as err:
        raise ManifestError(f"Cannot read manifest {path}: {err}") from err
    if not rows:
        raise ManifestError(f"Manifest {path} contains no images")

    # Duplicate indices can make demo/reference-image lookup ambiguous.
    seen_indices = set()
    duplicates = []
    for row in rows:
        index = row["image_index"]
        if index in seen_indices and index not in duplicates:
            duplicates.append(index)
        seen_indices.add(index)
    if duplicates:
        duplicate_text = ", ".join(str(index) for index in duplicates)
        raise ManifestError(
            f"Manifest {path} contains duplicate image_index value(s): {duplicate_text}"
        )

    return rows


def resolve_mem_path(mem_file, manifest_dir):
    """Locate a .mem file: relative to the manifest folder, as given, or by basename."""
    candidates = [
        os.path.join(manifest_dir, mem_file),
        mem_file,
        os.path.join(manifest_dir, os.path.basename(mem_file)),
    ]
    for candidate in candidates:
        if os.path.isfile(candidate):
            return candidate
    raise ImageDataError(
        "MEM_FILE_MISSING", f"'{mem_file}' not found (tried: {', '.join(candidates)})")


def read_mem_file(path):
    """
    Parse a .mem file (hex bytes, whitespace separated, normally one per line)
    into a 784-element uint8 array.

    The values are used exactly as stored: no normalization, no scaling, no
    reordering. Each value is range-checked as a Python int BEFORE conversion
    to uint8, so nothing can wrap or truncate silently. `//` comments are
    ignored; `@address` directives are rejected because they could reorder data.
    """
    try:
        with open(path, encoding="utf-8-sig") as handle:
            lines = handle.read().splitlines()
    except FileNotFoundError:
        raise ImageDataError("MEM_FILE_MISSING", f"{path} not found") from None
    except (OSError, UnicodeDecodeError) as err:
        raise ImageDataError("MEM_FILE_UNREADABLE", f"{path}: {err}") from err

    values = []
    for line_no, line in enumerate(lines, start=1):
        for token in line.split("//", 1)[0].split():
            if token.startswith("-"):
                raise ImageDataError(
                    "INVALID_PIXEL_VALUE", f"{path} line {line_no}: negative value '{token}'")
            if token.startswith("@"):
                raise ImageDataError(
                    "INVALID_PIXEL_VALUE",
                    f"{path} line {line_no}: address directive '{token}' is not supported")
            if not _HEX_TOKEN.fullmatch(token):
                raise ImageDataError(
                    "INVALID_PIXEL_VALUE", f"{path} line {line_no}: not a hex byte '{token}'")
            value = int(token, 16)
            if value > 255:
                raise ImageDataError(
                    "INVALID_PIXEL_VALUE",
                    f"{path} line {line_no}: value {value} (0x{token}) exceeds 255")
            values.append(value)

    if len(values) != NUM_PIXELS:
        raise ImageDataError(
            "INVALID_PIXEL_COUNT", f"{path}: expected {NUM_PIXELS} pixels, found {len(values)}")
    return np.array(values, dtype=np.uint8)


def prepare_image(row, manifest_dir):
    """Load one image's pixels. Returns (row, pixels, None) or (row, None, error)."""
    try:
        return row, read_mem_file(resolve_mem_path(row["mem_file"], manifest_dir)), None
    except ImageDataError as err:
        return row, None, err


def load_reference_images(path=X_TEST_PATH):
    """
    Load x_test.npy (display only, never sent over UART) as an (N, 28, 28) array.
    Accepts (N, 784), (N, 28, 28) or (N, 28, 28, 1).
    """
    try:
        data = np.load(path, allow_pickle=False)
    except FileNotFoundError:
        raise ReferenceDataError(f"Reference dataset not found: {path}") from None
    except (OSError, ValueError) as err:
        raise ReferenceDataError(f"Cannot read {path}: {err}") from err

    if not isinstance(data, np.ndarray):
        raise ReferenceDataError(f"{path} is not a plain .npy array")
    if not np.issubdtype(data.dtype, np.number):
        raise ReferenceDataError(f"{path} has non-numeric dtype {data.dtype}")
    valid_shape = (
        (data.ndim == 2 and data.shape[1] == NUM_PIXELS)
        or (data.ndim == 3 and data.shape[1:] == (IMAGE_SIDE, IMAGE_SIDE))
        or (data.ndim == 4 and data.shape[1:] == (IMAGE_SIDE, IMAGE_SIDE, 1))
    )
    if not valid_shape:
        raise ReferenceDataError(
            f"{path} has shape {data.shape}; expected (N,784), (N,28,28) or (N,28,28,1)")
    return data.reshape(len(data), IMAGE_SIDE, IMAGE_SIDE)


# ------------------------------ UART primitives ------------------------------
def open_serial(port):
    """Open the port as 115200 8N1 with no flow control."""
    try:
        return serial.Serial(
            port=port,
            baudrate=BAUD_RATE,
            bytesize=serial.EIGHTBITS,
            parity=serial.PARITY_NONE,
            stopbits=serial.STOPBITS_ONE,
            timeout=SERIAL_TIMEOUT_S,
            write_timeout=WRITE_TIMEOUT_S,
            xonxoff=False,
            rtscts=False,
            dsrdtr=False,
        )
    except (serial.SerialException, OSError, ValueError) as err:
        raise CommError(
            "SERIAL_UNAVAILABLE",
            f"Cannot open {port}: {err}. Check the port name (Device Manager on Windows), "
            f"that the board is connected, and that no other program is using the port.",
        ) from err


def drain_input(ser, quiet_s=DRAIN_QUIET_S, max_s=DRAIN_MAX_S):
    """Discard bytes until the line has been silent for `quiet_s`. Returns bytes dropped."""
    discarded = 0
    deadline = time.monotonic() + max_s
    try:
        while True:
            waiting = ser.in_waiting
            if waiting == 0:
                time.sleep(quiet_s)
                waiting = ser.in_waiting
                if waiting == 0:
                    return discarded
            discarded += len(ser.read(waiting))
            if time.monotonic() > deadline:
                raise CommError(
                    "INPUT_NOT_QUIET",
                    f"Serial line never went quiet ({discarded} bytes received while draining)")
    except (serial.SerialException, OSError) as err:
        raise CommError("SERIAL_DISCONNECTED", f"Serial link lost: {err}") from err


def decode_response(response):
    """Validate a 3-byte FPGA response and return (digit, cycles)."""
    if len(response) != RESPONSE_LEN:
        raise CommError(
            "RESPONSE_PARTIAL", f"Expected {RESPONSE_LEN} bytes, got {len(response)}", True)
    digit = response[0]
    cycles = (response[1] << 8) | response[2]
    if digit >= NUM_CLASSES:
        raise CommError(
            "INVALID_PREDICTION",
            f"FPGA returned digit {digit} (raw bytes {response.hex(' ')}); expected 0-9", True)
    return digit, cycles


def run_inference(ser, pixels):
    """
    One complete transaction: send 784 bytes, read exactly 3.
    Returns (digit, cycles, roundtrip_seconds) or raises CommError.
    """
    if pixels.dtype != np.uint8 or pixels.shape != (NUM_PIXELS,):
        raise ValueError("pixels must be a uint8 array of shape (784,)")
    payload = pixels.tobytes()  # raw bytes in original order, no conversion

    extra = 0
    try:
        # Nothing has been requested yet, so anything waiting is stale. Discard it
        # so it can never be read as this image's answer.
        stale = ser.in_waiting
        if stale:
            ser.reset_input_buffer()
            print(f"  WARNING: discarded {stale} unexpected byte(s) before sending")

        start = time.perf_counter()
        written = ser.write(payload)
        ser.flush()  # block until the OS has handed every byte to the UART
        if written != NUM_PIXELS:
            raise CommError(
                "WRITE_INCOMPLETE", f"Only {written}/{NUM_PIXELS} bytes were written")

        response = ser.read(RESPONSE_LEN)  # returns early only once 3 bytes are in
        roundtrip_s = time.perf_counter() - start

        # The FPGA sends exactly 3 bytes; anything more means the stream is not
        # what we think it is.
        if len(response) == RESPONSE_LEN:
            time.sleep(TRAILING_CHECK_S)
            extra = ser.in_waiting
            if extra:
                ser.reset_input_buffer()
    except serial.SerialTimeoutException as err:
        raise CommError("WRITE_TIMEOUT", f"Timed out while writing pixels: {err}") from err
    except (serial.SerialException, OSError) as err:
        raise CommError("SERIAL_DISCONNECTED", f"Serial link lost: {err}") from err

    if len(response) == 0:
        raise CommError(
            "RESPONSE_TIMEOUT",
            f"No response within {SERIAL_TIMEOUT_S:.1f}s (FPGA may have missed a pixel byte)",
            True)
    if len(response) < RESPONSE_LEN:
        raise CommError(
            "RESPONSE_PARTIAL",
            f"Only {len(response)}/{RESPONSE_LEN} response byte(s) received", True)
    if extra:
        raise CommError(
            "EXTRA_RESPONSE_BYTES",
            f"{extra} unexpected byte(s) followed the 3-byte response; result rejected", True)

    digit, cycles = decode_response(response)
    return digit, cycles, roundtrip_s


def resynchronize(ser):
    """
    Re-establish a frame boundary with the unmodified RTL (see module docstring).
    Sends sacrificial 0x00 bytes one at a time until the FPGA answers.
    Returns True on success; the sacrificial answer is discarded.
    """
    print("  Resynchronizing: sending sacrificial 0x00 bytes one at a time (up to ~25 s)...")
    original_timeout = ser.timeout
    try:
        drain_input(ser)
        ser.timeout = PROBE_TIMEOUT_S
        for _ in range(NUM_PIXELS):
            ser.write(b"\x00")
            ser.flush()

            # A serial read may return fewer than 3 bytes before its timeout.
            # Accumulate the complete response instead of treating any byte as success.
            response = bytearray()
            while len(response) < RESPONSE_LEN:
                chunk = ser.read(RESPONSE_LEN - len(response))
                if not chunk:
                    break
                response.extend(chunk)

            if len(response) == RESPONSE_LEN:
                try:
                    decode_response(bytes(response))
                except CommError:
                    # Do not claim synchronization from an invalid prediction byte.
                    continue

                # A complete, structurally valid reply marks the end of a frame.
                ser.timeout = original_timeout
                drain_input(ser)
                print("  Resynchronized (sacrificial result discarded).")
                return True
        print("  Resync failed: the FPGA never answered.")
        return False
    except (CommError, serial.SerialException, OSError) as err:
        print(f"  Resync failed: {err}")
        return False
    finally:
        try:
            ser.timeout = original_timeout
        except (serial.SerialException, OSError):
            pass


# ---------------------------- Results / reporting ----------------------------
def cycles_to_us(cycles):
    """execution_time_seconds = cycles / 50_000_000, returned in microseconds."""
    return cycles / FPGA_CLOCK_HZ * 1e6


def make_result(row, status, hw_prediction=None, cycles=None):
    """Build one log record. Failed images carry no prediction and no metrics."""
    result = {
        "image_index": row["image_index"],
        "true_label": row["true_label"],
        "reference_prediction": row["reference_prediction"],
        "hw_prediction": None,
        "cycles": None,
        "execution_time_us": None,
        "reference_match": None,
        "classification_correct": None,
        "status": status,
    }
    if status == STATUS_OK:
        result["hw_prediction"] = hw_prediction
        result["cycles"] = cycles
        result["execution_time_us"] = round(cycles_to_us(cycles), 3)
        result["reference_match"] = hw_prediction == row["reference_prediction"]
        result["classification_correct"] = hw_prediction == row["true_label"]
    return result


def _cell(value, width, fmt="{}"):
    if value is None:
        return f"{'-':>{width}}"
    if isinstance(value, bool):
        value = "YES" if value else "NO"
    return f"{fmt.format(value):>{width}}"


def table_header():
    header = (f"{'Idx':>5} | {'True':>4} | {'Ref':>3} | {'HW':>3} | {'Cycles':>6} | "
              f"{'FPGA time (us)':>14} | {'Ref match':>9} | {'Correct':>7} | Status")
    return header + "\n" + "-" * len(header)


def format_result_row(r):
    return (f"{_cell(r['image_index'], 5)} | {_cell(r['true_label'], 4)} | "
            f"{_cell(r['reference_prediction'], 3)} | {_cell(r['hw_prediction'], 3)} | "
            f"{_cell(r['cycles'], 6)} | {_cell(r['execution_time_us'], 14, '{:.2f}')} | "
            f"{_cell(r['reference_match'], 9)} | {_cell(r['classification_correct'], 7)} | "
            f"{r['status']}")


def save_log(results, path=LOG_PATH):
    """Write all results (including failures) to CSV. Returns True on success."""
    try:
        folder = os.path.dirname(path)
        if folder:
            os.makedirs(folder, exist_ok=True)
        with open(path, "w", newline="", encoding="utf-8") as handle:
            writer = csv.DictWriter(handle, fieldnames=LOG_COLUMNS)
            writer.writeheader()
            writer.writerows(results)
    except OSError as err:  # e.g. file open in Excel, read-only folder
        print(f"ERROR: could not write {path}: {err}", file=sys.stderr)
        return False
    print(f"Saved results to {path}")
    return True


def print_summary(results, roundtrips_s):
    """Print both accuracy metrics and the timing breakdown (valid results only)."""
    ok = [r for r in results if r["status"] == STATUS_OK]
    print("\n" + "=" * 64)
    print(f"Images in run        : {len(results)}")
    print(f"Successful inferences: {len(ok)}")
    print(f"Failed / skipped     : {len(results) - len(ok)}")
    if not ok:
        print("No valid FPGA results; metrics unavailable.")
        return

    n = len(ok)
    agree = sum(r["reference_match"] for r in ok)
    correct = sum(r["classification_correct"] for r in ok)
    print("\nAccuracy (successful inferences only)")
    print(f"  Hardware vs Reference agreement          : {agree}/{n} = {100 * agree / n:.2f}%")
    print(f"  Hardware classification accuracy (label) : {correct}/{n} = {100 * correct / n:.2f}%")

    cycles = [r["cycles"] for r in ok]
    avg_cycles = sum(cycles) / n
    avg_fpga_us = cycles_to_us(avg_cycles)
    print("\nFPGA computation time (from the cycle counter, 50 MHz clock)")
    print(f"  Average cycles : {avg_cycles:.1f}  (min {min(cycles)}, max {max(cycles)})")
    print(f"  Average time   : {avg_fpga_us:.2f} us")

    if roundtrips_s:
        avg_rt_s = sum(roundtrips_s) / len(roundtrips_s)
        wire_floor_s = (NUM_PIXELS + RESPONSE_LEN) * 10 / BAUD_RATE  # 10 bits per 8N1 byte
        print("\nTotal UART communication time (host-measured: send + FPGA compute + receive)")
        print(f"  Average round trip     : {avg_rt_s * 1e3:.2f} ms")
        print(f"  Theoretical wire floor : {wire_floor_s * 1e3:.2f} ms "
              f"({NUM_PIXELS + RESPONSE_LEN} bytes x 10 bits @ {BAUD_RATE} baud)")
        print(f"  FPGA compute share     : {100 * (avg_fpga_us / 1e6) / avg_rt_s:.3f}% "
              f"of the round trip")


def print_demo_details(result):
    """Plain-text demo report (works even without matplotlib or a display)."""
    print("\nDemo result (first image)")
    print(f"  Image index          : {result['image_index']}")
    print(f"  FPGA prediction      : {result['hw_prediction']}")
    print(f"  True label           : {result['true_label']}")
    print(f"  Reference prediction : {result['reference_prediction']}")
    print(f"  FPGA cycles          : {result['cycles']}")
    print(f"  FPGA execution time  : {result['execution_time_us']:.2f} us")


def show_demo_plot(original, quantized, result):
    """
    Original vs quantized image with the FPGA result in the title.
    `original` may be None if the reference dataset is unavailable.
    Blocks until the window is closed.
    """
    try:
        import matplotlib.pyplot as plt
    except ImportError:
        print("matplotlib is not installed (pip install matplotlib); skipping plot.")
        return

    summary = (f"FPGA prediction: {result['hw_prediction']} | "
               f"True label: {result['true_label']} | "
               f"Reference prediction: {result['reference_prediction']}\n"
               f"FPGA cycles: {result['cycles']} | "
               f"FPGA execution time: {result['execution_time_us']:.2f} us")
    try:  # display-only: a GUI problem must not look like a hardware failure
        fig, (ax_orig, ax_quant) = plt.subplots(1, 2, figsize=(9, 5))
        if original is not None:
            ax_orig.imshow(original, cmap="gray")
        else:
            ax_orig.text(0.5, 0.5, "Original image\nunavailable", ha="center",
                         va="center", transform=ax_orig.transAxes)
        ax_orig.set_title("Original MNIST (x_test.npy)")
        ax_quant.imshow(quantized.reshape(IMAGE_SIDE, IMAGE_SIDE), cmap="gray", vmin=0, vmax=255)
        ax_quant.set_title("Quantized (sent to FPGA)")
        for axis in (ax_orig, ax_quant):
            axis.axis("off")
        fig.suptitle(summary, fontsize=10)
        fig.tight_layout()
        try:
            fig.canvas.manager.set_window_title(f"FPGA prediction: {result['hw_prediction']}")
        except AttributeError:
            pass  # some backends have no window title
        plt.show()
    except Exception as err:  # noqa: BLE001 - deliberate: plotting must never crash the run
        print(f"Could not display plot: {err}")


# ------------------------------- Orchestration -------------------------------
def run_batch(ser, prepared, recover, results, roundtrips_s):
    """
    Process every prepared image in order. `results` and `roundtrips_s` are
    appended in place so partial progress survives Ctrl+C.
    `ser` may be None only when no image has valid pixel data.
    """
    aborted = False
    for row, pixels, data_error in prepared:
        if data_error is not None:
            print(f"  Image {row['image_index']}: {data_error}")
            result = make_result(row, data_error.status)
        elif aborted:
            result = make_result(row, STATUS_SKIPPED_COMM)
        else:
            try:
                digit, cycles, roundtrip_s = run_inference(ser, pixels)
                result = make_result(row, STATUS_OK, digit, cycles)
                roundtrips_s.append(roundtrip_s)
                if cycles in (0, MAX_CYCLE_COUNT):
                    print(f"  WARNING: image {row['image_index']}: cycle count {cycles} is "
                          f"suspicious (counter stuck or saturated?)")
            except CommError as err:
                print(f"  Image {row['image_index']}: COMM ERROR [{err.status}] {err}")
                result = make_result(row, err.status)
                if recover and err.recoverable:
                    aborted = not resynchronize(ser)
                    if not aborted:
                        print("  Continuing; the failed image is NOT retried.")
                else:
                    aborted = True
                if aborted:
                    print("  Stopping: FPGA frame alignment is unknown, so further results "
                          "could be wrong. Reset the FPGA board before the next run"
                          + ("" if recover else " (or use --recover)") + ".")
        results.append(result)
        print(format_result_row(result))


def fill_unprocessed(prepared, results, fallback_status):
    """Log rows that were never processed (open failure, Ctrl+C, ...)."""
    for row, _pixels, data_error in prepared[len(results):]:
        status = data_error.status if data_error is not None else fallback_status
        result = make_result(row, status)
        results.append(result)
        print(format_result_row(result))


def parse_args(argv=None):
    parser = argparse.ArgumentParser(
        description="Test the FPGA MNIST accelerator over UART (115200 8N1).")
    parser.add_argument("--port", required=True,
                        help="serial port, e.g. COM3 (Windows) or /dev/ttyUSB0")
    parser.add_argument("--demo", action="store_true",
                        help="run only the first image and display it")
    parser.add_argument("--recover", action="store_true",
                        help="after a recoverable UART failure, try to resynchronize and "
                             "continue instead of stopping")
    return parser.parse_args(argv)


def main(argv=None):
    args = parse_args(argv)

    # --- Manifest -----------------------------------------------------------
    try:
        manifest = load_manifest(MANIFEST_PATH)
    except ManifestError as err:
        print(f"ERROR: {err}", file=sys.stderr)
        return EXIT_NOTHING_TESTED
    if args.demo:
        manifest = manifest[:1]
    manifest_dir = os.path.dirname(MANIFEST_PATH)

    # --- Reference images (demo display only) ---------------------------------
    reference = None
    if args.demo:
        try:
            reference = load_reference_images(X_TEST_PATH)
        except ReferenceDataError as err:
            print(f"WARNING: {err}\n         Demo will show the quantized image only.")

    # --- Validate every image BEFORE touching the hardware -----------------------
    prepared = [prepare_image(row, manifest_dir) for row in manifest]
    has_valid_image = any(pixels is not None for _row, pixels, _err in prepared)

    results, roundtrips_s = [], []
    header_printed = False
    fallback_status = STATUS_SKIPPED_COMM
    try:
        if has_valid_image:
            print(f"Opening {args.port} at {BAUD_RATE} 8N1...")
            with open_serial(args.port) as ser:
                print(f"Waiting {SETTLE_TIME_S:.0f}s for the board to settle...")
                time.sleep(SETTLE_TIME_S)
                dropped = drain_input(ser)
                if dropped:
                    print(f"WARNING: discarded {dropped} stale byte(s) from the port. If the "
                          f"FPGA was mid-frame, reset it (or use --recover).")
                print(table_header())
                header_printed = True
                run_batch(ser, prepared, args.recover, results, roundtrips_s)
        else:
            print(table_header())
            header_printed = True
            run_batch(None, prepared, args.recover, results, roundtrips_s)
    except CommError as err:
        print(f"ERROR [{err.status}]: {err}", file=sys.stderr)
        fallback_status = err.status
    except KeyboardInterrupt:
        print("\nInterrupted by user. FPGA frame alignment is now unknown; reset the board.")
        fallback_status = STATUS_SKIPPED_INTERRUPT

    if len(results) < len(prepared):
        if not header_printed:
            print(table_header())
        fill_unprocessed(prepared, results, fallback_status)

    # --- Report, log, plot -------------------------------------------------------
    print_summary(results, roundtrips_s)
    log_saved = save_log(results, LOG_PATH)

    first = results[0]
    if args.demo:
        if first["status"] == STATUS_OK:
            print_demo_details(first)
            index = first["image_index"]
            original = None
            if reference is not None:
                if index < len(reference):
                    original = reference[index]
                else:
                    print(f"WARNING: image_index {index} is outside x_test.npy "
                          f"(0..{len(reference) - 1}); original image unavailable.")
            show_demo_plot(original, prepared[0][1], first)
        else:
            print(f"\nDemo image failed ({first['status']}); nothing to display.")

    all_ok = all(r["status"] == STATUS_OK for r in results)
    any_ok = any(r["status"] == STATUS_OK for r in results)
    if all_ok:
        return EXIT_OK if log_saved else EXIT_SOME_FAILED
    return EXIT_SOME_FAILED if any_ok else EXIT_NOTHING_TESTED


if __name__ == "__main__":
    sys.exit(main())
