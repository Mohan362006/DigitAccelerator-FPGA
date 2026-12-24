# RTL verification

The Verilog testbenches are in [`rtl/`](rtl/). They cover the computational blocks, memories, UART modules, control FSM, display driver, and the integrated `mnist_top` design. The committed aggregate evidence is [`../results/verification/all_unit_tests_pass.log`](../results/verification/all_unit_tests_pass.log).

## Testbench inventory

- `tb_mac_unit.v`
- `tb_image_mem.v`, `tb_weight_mem.v`, `tb_bias_mem.v`, `tb_hidden_mem.v`
- `tb_relu.v`, `tb_argmax.v`
- `tb_control_fsm.v`, `tb_cycle_counter.v`
- `tb_uart_rx.v`, `tb_uart_tx.v`
- `tb_seven_seg_driver.v`
- `tb_mnist_top.v` for integration

## Running a focused test

Run simulators from the repository root. This matters because the memory modules use repository-relative `$readmemh` paths under `data/`.

```bash
iverilog -g2012 -o /tmp/tb_mac -s tb_mac_unit \
  rtl/mac_unit.v tests/rtl/tb_mac_unit.v
vvp /tmp/tb_mac
```

For the integrated testbench, compile the RTL sources together with `tests/rtl/tb_mnist_top.v` using the simulator's normal Verilog/SystemVerilog source-list mechanism. Vivado users should add all files under `rtl/` as design sources, all files under `tests/rtl/` as simulation sources, and run the simulation with the repository's `data/` directory available to the simulator working directory.

## What a passing result means

A passing unit test checks module-level functional behavior. The top-level simulation checks the integrated fixed-point datapath against the expected result for the supplied vector. Physical-board agreement is a separate validation layer and is reported under [`../results/hardware-validation/`](../results/hardware-validation/).
