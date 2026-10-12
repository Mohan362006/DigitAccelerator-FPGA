# IMPLEMENTATION_PLAN

## Dependency-ordered plan

### Phase 1 — Repository and Environment
- [x] Create core project-management docs.
- [x] Record current inventory and blockers.
- [ ] Verify available Python and RTL tools in-session.
- **Acceptance criteria:** documentation exists and reflects observed state.

### Phase 2 — Training and model artifacts
- [ ] Implement `python/train.py` for 784→32→10 model.
- [ ] Add `python/requirements.txt`.
- [ ] Run training + full test evaluation and save artifacts.
- **Depends on:** Phase 1 tooling validation.
- **Acceptance criteria:** reproducible command + stored metrics from actual run.

### Phase 3 — Quantization and numerical contract
- [ ] Implement quantization with saturation/clipping reporting.
- [ ] Decide and document fixed-point arithmetic contract.
- [ ] Validate ranges and accumulator width on full test set.
- **Depends on:** Phase 2 artifacts.

### Phase 4 — Integer reference model
- [ ] Implement integer inference model matching intended RTL arithmetic.
- [ ] Evaluate all 10,000 test images and persist results.
- **Depends on:** Phase 3 contract.

### Phase 5 — Parameter and vector export
- [ ] Export weights/bias/test vectors in RTL memory order.
- [ ] Verify reloaded exports match source arrays.
- **Depends on:** Phase 4 model.

### Phase 6 — RTL unit development
- [ ] Implement and verify unit modules (MAC, memories, ReLU, argmax, FSM pieces, UART, seven-seg).
- **Depends on:** Phase 5 data format.

### Phase 7 — Memory architecture and parallel MAC design
- [ ] Validate bandwidth/timing feasibility for 8 MAC baseline.
- [ ] Document trade-offs if scaling changes are needed.
- **Depends on:** Phase 6.

### Phase 8 — Full integration
- [ ] Integrate units into top-level accelerator and run vector regression.
- **Depends on:** Phases 6–7.

### Phase 9 — UART/UI
- [ ] Define packet format and validate UART I/O behavior.
- **Depends on:** Phase 8.

### Phase 10 — Vivado build/timing
- [ ] Add board constraints and run synth/impl/timing.
- **Depends on:** Phase 8 (+ available Vivado).

### Phase 11 — Hardware bring-up
- [ ] Program board, validate inference and UI.
- **Depends on:** Phase 10 (+ physical hardware).

### Phase 12 — Benchmarking
- [ ] Measure latency/resource usage with raw data capture.
- **Depends on:** Phases 10–11.

### Phase 13 — Final documentation and delivery
- [ ] Publish verification matrix and reproducibility instructions.
- **Depends on:** prior phases.
