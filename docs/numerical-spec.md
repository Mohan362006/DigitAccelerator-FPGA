# Frozen numerical specification

The accelerator uses signed 8-bit fixed-point storage with wider integer accumulators. The conventions below are the final conventions used by the exported memory files and the hardware validation run.

| Quantity | Format | Scale | Practical range | Notes |
|---|---|---:|---:|---|
| Input pixels | Q1.7 | 128 | 0 to 0.992 | MNIST values normalized to [0, 1] |
| W1 | Q1.7 | 128 | -1.0 to 0.992 | No observed clipping in final export |
| b1 | Q1.7 | 128 | -1.0 to 0.992 | No observed clipping in final export |
| Hidden activation | Q5.2 | 4 | -32 to 31.75 | Q1.7 was too narrow |
| W2 | Q1.6 | 64 | -2.0 to 1.984 | Scale 128 caused five clipping events |
| b2 | Q1.6 | 64 | -2.0 to 1.984 | Matches the output-layer convention |
| Layer-2 accumulator | signed int32 | — | accumulator-dependent | Argmax consumes the accumulated scores |

The hidden-to-output conversion uses `>> 12`, derived from the product of hidden scale 4 and W2 scale 64. The layer-2 bias is multiplied by 4 before accumulation because b2 is stored at scale 64 while the output accumulator uses the hidden/W2 product scale. All scale factors are powers of two, so the conversion is implemented with shifts rather than general multipliers.

## Why the final convention changed

The initial procedure proposed Q1.7 for hidden activations and scale 128 for W2. Observations showed hidden activations reaching approximately 17.2 in floating point, outside the Q1.7 range. A scale experiment also recorded five W2 clipping events at scale 128. The final Q5.2 hidden format and scale-64 W2/b2 format removed those observed clipping events and produced 95.90% quantized accuracy.

The numerical evidence is in `data/observations/quantisation_report.csv`, `data/observations/scale_experiment.csv`, and `data/observations/accumulator_validation.csv`.
