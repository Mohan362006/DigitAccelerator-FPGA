############################################################
# MNIST FPGA Accelerator
# Board: Digilent Basys 3
# FPGA: Artix-7
# Top Module: mnist_top
############################################################


############################
# 1. SYSTEM CLOCK - 100 MHz
############################

set_property -dict {PACKAGE_PIN W5 IOSTANDARD LVCMOS33} \
    [get_ports {clk}]

create_clock -add -name sys_clk_pin \
    -period 20.000 -waveform {0.000 10.000} \
    [get_ports {clk}]


############################
# 2. RESET - CENTER BUTTON
############################

set_property -dict {PACKAGE_PIN U18 IOSTANDARD LVCMOS33} \
    [get_ports {rst}]


############################
# 3. UART RECEIVE
############################

set_property -dict {PACKAGE_PIN B18 IOSTANDARD LVCMOS33} \
    [get_ports {uart_rx_pin}]


############################
# 4. UART TRANSMIT
############################

set_property -dict {PACKAGE_PIN A18 IOSTANDARD LVCMOS33} \
    [get_ports {uart_tx_pin}]


############################
# 5. SEVEN-SEGMENT DISPLAY
############################

# seg[0] = A
set_property -dict {PACKAGE_PIN W7 IOSTANDARD LVCMOS33} \
    [get_ports {seg[0]}]

# seg[1] = B
set_property -dict {PACKAGE_PIN W6 IOSTANDARD LVCMOS33} \
    [get_ports {seg[1]}]

# seg[2] = C
set_property -dict {PACKAGE_PIN U8 IOSTANDARD LVCMOS33} \
    [get_ports {seg[2]}]

# seg[3] = D
set_property -dict {PACKAGE_PIN V8 IOSTANDARD LVCMOS33} \
    [get_ports {seg[3]}]

# seg[4] = E
set_property -dict {PACKAGE_PIN U5 IOSTANDARD LVCMOS33} \
    [get_ports {seg[4]}]

# seg[5] = F
set_property -dict {PACKAGE_PIN V5 IOSTANDARD LVCMOS33} \
    [get_ports {seg[5]}]

# seg[6] = G
set_property -dict {PACKAGE_PIN U7 IOSTANDARD LVCMOS33} \
    [get_ports {seg[6]}]


############################
# 6. SEVEN-SEGMENT DIGIT SELECT
############################

# an[0] = Rightmost digit
set_property -dict {PACKAGE_PIN U2 IOSTANDARD LVCMOS33} \
    [get_ports {an[0]}]

set_property -dict {PACKAGE_PIN U4 IOSTANDARD LVCMOS33} \
    [get_ports {an[1]}]

set_property -dict {PACKAGE_PIN V4 IOSTANDARD LVCMOS33} \
    [get_ports {an[2]}]

set_property -dict {PACKAGE_PIN W4 IOSTANDARD LVCMOS33} \
    [get_ports {an[3]}]


############################################################
# 7. DEBUG LEDS
############################################################

# led[0] = Predicted digit bit 0
set_property -dict {PACKAGE_PIN U16 IOSTANDARD LVCMOS33} \
    [get_ports {led[0]}]

# led[1] = Predicted digit bit 1
set_property -dict {PACKAGE_PIN E19 IOSTANDARD LVCMOS33} \
    [get_ports {led[1]}]

# led[2] = Predicted digit bit 2
set_property -dict {PACKAGE_PIN U19 IOSTANDARD LVCMOS33} \
    [get_ports {led[2]}]

# led[3] = Predicted digit bit 3
set_property -dict {PACKAGE_PIN V19 IOSTANDARD LVCMOS33} \
    [get_ports {led[3]}]

# led[4]
set_property -dict {PACKAGE_PIN W18 IOSTANDARD LVCMOS33} \
    [get_ports {led[4]}]

# led[5]
set_property -dict {PACKAGE_PIN U15 IOSTANDARD LVCMOS33} \
    [get_ports {led[5]}]

# led[6] = Done
set_property -dict {PACKAGE_PIN U14 IOSTANDARD LVCMOS33} \
    [get_ports {led[6]}]

# led[7] = FSM busy
set_property -dict {PACKAGE_PIN V14 IOSTANDARD LVCMOS33} \
    [get_ports {led[7]}]


############################################################
# END OF CONSTRAINTS
############################################################