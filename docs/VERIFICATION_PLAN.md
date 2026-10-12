# VERIFICATION_PLAN

## Verification matrix

| Area | Planned check | Current status |
|---|---|---|
| Python float model | Full MNIST test-set evaluation | NOT STARTED |
| Quantized model | Full MNIST test-set evaluation + clipping report | NOT STARTED |
| Integer reference model | Bit-accurate eval over 10,000 test images | NOT STARTED |
| Export correctness | Reload/check exported memory data against source arrays | NOT STARTED |
| RTL unit tests | Directed tests per module including boundaries/signed cases | NOT STARTED |
| RTL integration | Compare top-level predictions vs integer oracle vectors | NOT STARTED |
| Synthesis | Vivado synth warnings/utilization review | NOT STARTED |
| Timing closure | STA review @ target clock | NOT STARTED |
| Hardware validation | Board bring-up + known-image verification | BLOCKED |

## Immediate verification actions for current session

1. Confirm repository state and CI status queries execute successfully.
2. Ensure required documentation files exist and are tracked.
3. Keep unverified phases explicitly marked as untested/unstarted.

## Test failure policy

For any failure:
1. Record failing command and exact error text.
2. Isolate root cause (environment, assumption, logic, integration).
3. Reproduce with minimal case.
4. Fix root cause.
5. Add regression check where infrastructure exists.
6. Rerun targeted and broader relevant checks.
7. Update `docs/PROJECT_STATUS.md` with evidence.
