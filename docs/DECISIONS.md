# DECISIONS

## D-001: Treat numerical format as provisional until verified
- **Status:** ACCEPTED
- **Decision:** Keep Q1.7, signed 8-bit parameters, and 20-bit accumulator only as a starting hypothesis.
- **Reason:** These values are not yet validated against full-range activations/accumulators.
- **Consequence:** Quantization analysis and integer reference verification must be completed before freezing RTL arithmetic.

## D-002: Enforce dependency-ordered implementation
- **Status:** ACCEPTED
- **Decision:** Implement training → quantization contract → integer oracle → export → RTL in that order.
- **Reason:** Prevents ambiguous arithmetic and avoids debugging RTL without a trusted integer reference.
- **Consequence:** RTL implementation is intentionally deferred until software-side contract is verified.

## D-003: Distinguish implementation from verified completion
- **Status:** ACCEPTED
- **Decision:** Use explicit status labels (`NOT STARTED`, `IN PROGRESS`, `IMPLEMENTED — NOT TESTED`, `TESTED — PASS`, `TESTED — FAIL`, `BLOCKED`, `MEASURED ON HARDWARE`) in project tracking.
- **Reason:** Avoids claiming success without execution evidence.
- **Consequence:** Every phase requires observed test/simulation/build evidence before status promotion.
