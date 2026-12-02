# Creating SmartDesign "spw_adapter_top"
set sd_name {spw_adapter_top}
create_smartdesign -sd_name ${sd_name}

# Disable auto promotion of pins of type 'pad'
auto_promote_pad_pins -promote_all 0

# Create top level Scalar Ports
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_COL} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_CRS} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_RX_CLK} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_RX_DV} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_RX_ER} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_TX_CLK} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {MCCC_CLK_BASE} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {MMUART_0_RXD_F2M} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {Spw_DIn} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {Spw_SIn} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {User_Pb1} -port_direction {IN}
sd_create_scalar_port -sd_name ${sd_name} -port_name {User_Pb2} -port_direction {IN}

sd_create_scalar_port -sd_name ${sd_name} -port_name {COMA_MODE} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {ETH_NRESET} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {REFCLK_SEL0} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {REFCLK_SEL1} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_GTX_CLK} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_MDC} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_TX_EN} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_TX_ER} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {MMUART_0_TXD_M2F} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {Spw_DOut} -port_direction {OUT}
sd_create_scalar_port -sd_name ${sd_name} -port_name {Spw_SOut} -port_direction {OUT}

sd_create_scalar_port -sd_name ${sd_name} -port_name {GMII_MDIO} -port_direction {INOUT}

# Create top level Bus Ports
sd_create_bus_port -sd_name ${sd_name} -port_name {GMII_RXD} -port_direction {IN} -port_range {[7:0]}
sd_create_bus_port -sd_name ${sd_name} -port_name {GMII_TXD} -port_direction {OUT} -port_range {[7:0]}
sd_create_bus_port -sd_name ${sd_name} -port_name {Led} -port_direction {OUT} -port_range {[7:0]}

# Add instances
sd_instantiate_component -sd_name ${sd_name} -component_name {spw_adapter_MSS} -instance_name {m2s_test1_MSS_0}
sd_instantiate_hdl_core -sd_name ${sd_name} -hdl_core_name {ahbl_to_axilite} -instance_name {ahbl_to_axilite_0}
sd_instantiate_hdl_core -sd_name ${sd_name} -hdl_core_name {spw_adapter_main} -instance_name {spw_adapter_main_0}
sd_instantiate_hdl_core -sd_name ${sd_name} -hdl_core_name {maker_eth_strap} -instance_name {maker_eth_strap_0}
sd_instantiate_macro -sd_name ${sd_name} -macro_name {BIBUF} -instance_name {MDIO_BIBUF}

# MSS fabric pins that are not Ethernet or the FIC. One net, joined a pair at a time.
sd_connect_pins -sd_name ${sd_name} -pin_names {"MCCC_CLK_BASE" "m2s_test1_MSS_0:MCCC_CLK_BASE"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MCCC_CLK_BASE" "spw_adapter_main_0:Clk"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MCCC_CLK_BASE" "ahbl_to_axilite_0:Clk"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MCCC_CLK_BASE" "maker_eth_strap_0:Clk"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:MSS_RESET_N_M2F" "spw_adapter_main_0:Rst_n"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:MSS_RESET_N_M2F" "ahbl_to_axilite_0:Rst_n"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:MSS_RESET_N_M2F" "maker_eth_strap_0:Rst_n"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MMUART_0_RXD_F2M" "m2s_test1_MSS_0:MMUART_0_RXD_F2M"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MMUART_0_TXD_M2F" "m2s_test1_MSS_0:MMUART_0_TXD_M2F"}

# FIC_0 AHB-Lite master into the bridge. The bridge's AXI4-Lite master is spw_adapter_main.
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HADDR" "ahbl_to_axilite_0:Haddr"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HTRANS" "ahbl_to_axilite_0:Htrans"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HWRITE" "ahbl_to_axilite_0:Hwrite"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HSIZE" "ahbl_to_axilite_0:Hsize"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HWDATA" "ahbl_to_axilite_0:Hwdata"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HREADY" "ahbl_to_axilite_0:Hready"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HRDATA" "ahbl_to_axilite_0:Hrdata"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"m2s_test1_MSS_0:FIC_0_AHB_M_HRESP" "ahbl_to_axilite_0:Hresp"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_AwAddr" "spw_adapter_main_0:S_AxiLite_AwAddr"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_AwValid" "spw_adapter_main_0:S_AxiLite_AwValid"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_AwReady" "spw_adapter_main_0:S_AxiLite_AwReady"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_WData" "spw_adapter_main_0:S_AxiLite_WData"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_WStrb" "spw_adapter_main_0:S_AxiLite_WStrb"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_WValid" "spw_adapter_main_0:S_AxiLite_WValid"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_WReady" "spw_adapter_main_0:S_AxiLite_WReady"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_BResp" "spw_adapter_main_0:S_AxiLite_BResp"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_BValid" "spw_adapter_main_0:S_AxiLite_BValid"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_BReady" "spw_adapter_main_0:S_AxiLite_BReady"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_ArAddr" "spw_adapter_main_0:S_AxiLite_ArAddr"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_ArValid" "spw_adapter_main_0:S_AxiLite_ArValid"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_ArReady" "spw_adapter_main_0:S_AxiLite_ArReady"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_RData" "spw_adapter_main_0:S_AxiLite_RData"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_RResp" "spw_adapter_main_0:S_AxiLite_RResp"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_RValid" "spw_adapter_main_0:S_AxiLite_RValid"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ahbl_to_axilite_0:M_AxiLite_RReady" "spw_adapter_main_0:S_AxiLite_RReady"}

# SpaceWire, single ended. The LVDS drivers sit off the device.
sd_connect_pins -sd_name ${sd_name} -pin_names {"Spw_DOut" "spw_adapter_main_0:Spw_DOut"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"Spw_SOut" "spw_adapter_main_0:Spw_SOut"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"Spw_DIn" "spw_adapter_main_0:Spw_DIn"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"Spw_SIn" "spw_adapter_main_0:Spw_SIn"}

# Maker Board LEDs, active low.
sd_connect_pins -sd_name ${sd_name} -pin_names {"Led" "spw_adapter_main_0:Led"}

# USER_PB1 (SW1) and USER_PB2 (SW2). High while pressed.
sd_connect_pins -sd_name ${sd_name} -pin_names {"User_Pb1" "spw_adapter_main_0:User_Pb1"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"User_Pb2" "spw_adapter_main_0:User_Pb2"}

# 100 Mb/s GMII to the VSC8541. GTX_CLK is held low by maker_eth_strap.
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_COL" "m2s_test1_MSS_0:MAC_GMII_COL"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_CRS" "m2s_test1_MSS_0:MAC_GMII_CRS"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_RX_CLK" "m2s_test1_MSS_0:MAC_GMII_RX_CLK"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_RX_DV" "m2s_test1_MSS_0:MAC_GMII_RX_DV"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_RX_ER" "m2s_test1_MSS_0:MAC_GMII_RX_ER"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_TX_CLK" "m2s_test1_MSS_0:MAC_GMII_TX_CLK"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_RXD" "m2s_test1_MSS_0:MAC_GMII_RXD"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_TXD" "m2s_test1_MSS_0:MAC_GMII_TXD"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_TX_EN" "m2s_test1_MSS_0:MAC_GMII_TX_EN"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_TX_ER" "m2s_test1_MSS_0:MAC_GMII_TX_ER"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_MDC" "m2s_test1_MSS_0:MAC_GMII_MDC"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_GTX_CLK" "maker_eth_strap_0:GtxClk"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"GMII_GTX_CLK" "m2s_test1_MSS_0:MAC_GMII_GTX_CLK"}

# MDIO is bidirectional on the PHY. The MAC presents data, an output enable, and the read data.
sd_connect_pins -sd_name ${sd_name} -pin_names {"MDIO_BIBUF:D" "m2s_test1_MSS_0:MAC_GMII_MDO"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MDIO_BIBUF:E" "m2s_test1_MSS_0:MAC_GMII_MDO_EN"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MDIO_BIBUF:Y" "m2s_test1_MSS_0:MAC_GMII_MDI"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"MDIO_BIBUF:PAD" "GMII_MDIO"}

# PHY straps. REFCLK_SEL 0,1 selects the 50 MHz reference.
sd_connect_pins -sd_name ${sd_name} -pin_names {"maker_eth_strap_0:RefClkSel0" "REFCLK_SEL0"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"maker_eth_strap_0:RefClkSel1" "REFCLK_SEL1"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"COMA_MODE" "maker_eth_strap_0:ComaMode"}
sd_connect_pins -sd_name ${sd_name} -pin_names {"ETH_NRESET" "maker_eth_strap_0:Eth_nReset"}

# Re-enable auto promotion of pins of type 'pad'
auto_promote_pad_pins -promote_all 1
# Save the SmartDesign
save_smartdesign -sd_name ${sd_name}
# Generate SmartDesign "spw_adapter_top"
generate_component -component_name ${sd_name}
