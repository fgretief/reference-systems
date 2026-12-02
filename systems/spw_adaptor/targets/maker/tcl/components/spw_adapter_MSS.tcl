# Exporting Component Description of spw_adapter_MSS to TCL
# Family: SmartFusion2
# Part Number: M2S010-TQ144 (commercial, Digi-Key M2S010-MKR-KIT)

set mss_name {spw_adapter_MSS}

# Creating the MSS component spw_adapter_MSS
create_and_configure_core -core_vlnv {Actel:SmartFusion2MSS:MSS:1.1.500} -component_name ${mss_name} -params {}

# Enabling/Disabling the instance 'CAN' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {CAN}

# Configuring the instance 'CC' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {CC} -params {\
"CACHE_ENABLED:false" \
"CC_CACHE_REGION:128MB_0001" }
mss_save_instance_config -component_name ${mss_name} -instance_name {CC}

# Configuring the instance 'CCC' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {CCC} -params {\
"FAB_PLL_LOCK_EN:false" \
"FAB_PLL_LOCK_IS_USED:false" \
"FAB_PLL_LOCK_LOST_EN:false" \
"FACC_GLMUX_SEL_IS_USED:false" \
"FCLK_FREQ:50.000" \
"FCLK_PCLK0_DIVISOR:1" \
"FCLK_PCLK1_DIVISOR:1" \
"FIC32_0_DIVISOR:1" \
"FIC32_1_DIVISOR:1" \
"MDDR_CLK_FIC64_DIVISOR:1" \
"MDDR_FCLK_MULT:1" \
"MPLL_LOCK_COUNT:32" \
"MPLL_LOCK_EN:false" \
"MPLL_LOCK_IS_USED:false" \
"MPLL_LOCK_LOST_EN:false" \
"MPLL_LOCK_WINDOW:8000" \
"MPLL_SUPPLY_VOLTAGE:3_3" \
"REFCLK_FREQ:50.000" \
"REFCLK_SRC:CLK_BASE" }
mss_save_instance_config -component_name ${mss_name} -instance_name {CCC}

# Configuring the instance 'CFGM' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {CFGM} -params {\
"CFG_FABRIC:false" \
"CFG_MDDR:0" \
"MASTER:MSS" \
"MDDR_CONFIG_LOCAL:1" \
"PER2_PADDR_MSB:15" }
mss_save_instance_config -component_name ${mss_name} -instance_name {CFGM}

# Configuring the instance 'CM3' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {CM3} -params {\
"MPU_USED:true" \
"RX_EV_USED:false" \
"SLEEPDEEP_USED:false" \
"SLEEPHOLD_USED:false" \
"SLEEPING_USED:false" \
"STCALIB:0x2000000" \
"STCLK_DIVISOR:STCLK_DIVISOR_32" \
"TRACE_USED:false" \
"TRACECLK_DIV2_SEL:false" \
"TX_EV_USED:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {CM3}

# Configuring the instance 'DDRB' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {DDRB} -params {\
"DDRB_BUF_SZ:32B" \
"DDRB_DS_REN:true" \
"DDRB_DS_WEN:true" \
"DDRB_HPD_ENABLE:false" \
"DDRB_HPD_REN:true" \
"DDRB_HPD_WEN:true" \
"DDRB_IDC_REN:true" \
"DDRB_NB_ADDR:0xA000" \
"DDRB_NB_SZ:64KB" \
"DDRB_SW_REN:true" \
"DDRB_SW_WEN:true" \
"DDRB_TIMER:0x3FF" }
mss_save_instance_config -component_name ${mss_name} -instance_name {DDRB}

# Enabling/Disabling the instance 'DMA' in the MSS component
mss_enable_instance -component_name ${mss_name} -instance_name {DMA}

# Configuring the instance 'DMA' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {DMA} -params {\
"F2_DMAREADY_USED:false" \
"F_DMAREADY_USED:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {DMA}

# Configuring the instance 'EDAC' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {EDAC} -params {\
"EDAC_ENABLE_CAN_EDAC_EN:false" \
"EDAC_ENABLE_CC_EDAC_EN:false" \
"EDAC_ENABLE_ESRAM0_EDAC_EN:false" \
"EDAC_ENABLE_ESRAM1_EDAC_EN:false" \
"EDAC_ENABLE_MAC_EDACRX_EN:false" \
"EDAC_ENABLE_MAC_EDACTX_EN:false" \
"EDAC_ENABLE_USB_EDAC_EN:false" \
"EDAC_INT_ENABLE_CAN:DISABLE_ALL" \
"EDAC_INT_ENABLE_CC:DISABLE_ALL" \
"EDAC_INT_ENABLE_ESRAM0:DISABLE_ALL" \
"EDAC_INT_ENABLE_ESRAM1:DISABLE_ALL" \
"EDAC_INT_ENABLE_MAC_EDACRX:DISABLE_ALL" \
"EDAC_INT_ENABLE_MAC_EDACTX:DISABLE_ALL" \
"EDAC_INT_ENABLE_MDDR_ECC_INT_EN:true" \
"EDAC_INT_ENABLE_USB:DISABLE_ALL" \
"EXPOSE_EDAC_ERROR:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {EDAC}

# Configuring the instance 'ENVM' in the MSS component
# Client SwProgram: Cortex-M3 boot image (spw_adaptor.hex) at 0x00000000.
# Resolve ENVM.cfg next to this script so batch builds do not depend on cwd.
set mss_dir [file dirname [file normalize [info script]]]
set hex_file [file normalize [file join $mss_dir .. .. firmware build spw_adaptor.hex]]
if {![file exists $hex_file]} {
    error "eNVM hex missing: $hex_file (build firmware first)"
}
set hex_bytes [file size [file rootname $hex_file].bin]
if {$hex_bytes < 1} {
    error "eNVM bin empty or missing alongside $hex_file"
}
set envm_cfg [file join $mss_dir ENVM.cfg]
set envm_fh [open $envm_cfg w]
puts $envm_fh "nvm_set_data_storage_client \\"
puts $envm_fh "   -client_name {SwProgram}  \\"
puts $envm_fh "   -number_of_words $hex_bytes \\"
puts $envm_fh "   -word_size 8 \\"
puts $envm_fh "   -use_for_simulation {1}  \\"
puts $envm_fh "   -content_type {MEMORY_FILE}  \\"
puts $envm_fh "   -memory_file_format {INTELHEX}  \\"
puts $envm_fh "   -memory_file {[string map {\\ /} $hex_file]}  \\"
puts $envm_fh "   -base_address 0 \\"
puts $envm_fh "   -reprogram 1 \\"
puts $envm_fh "   -use_as_rom 0 \\"
puts $envm_fh "   -lock_address 0"
close $envm_fh
mss_configure_envm -component_name ${mss_name} -cfg_file [string map {\\ /} $envm_cfg]

# Enabling/Disabling the instance 'FIC32_0' in the MSS component
mss_enable_instance -component_name ${mss_name} -instance_name {FIC32_0}

# Configuring the instance 'FIC32_0' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {FIC32_0} -params {\
"EXPOSE_MASTER_IDENTITY:false" \
"FAB_CLK_FREQUENCY:50.000" \
"INTERFACE_MASTER:true" \
"INTERFACE_SLAVE:false" \
"INTERFACE_TYPE:INTERFACE_AHB" \
"MSS_CLK_FREQUENCY:50.000" \
"USE_BYPASS_MODE:false" \
"USE_FAB_REGION_0:true" \
"USE_FAB_REGION_1:true" \
"USE_FAB_REGION_2:true" \
"USE_FAB_REGION_3:false" \
"USE_FAB_REGION_4:false" \
"USE_FAB_REGION_5:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {FIC32_0}

# LEDs are driven from spw_adapter_main (register 0x010), not MSS GPIO.
# The scripted MSS GPIO configurator does not expose per-pin FABRIC_A parameters.
mss_disable_instance -component_name ${mss_name} -instance_name {GPIO}

# Enabling/Disabling the instance 'I2C_0' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {I2C_0}

# Enabling/Disabling the instance 'I2C_1' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {I2C_1}

# Configuring the instance 'INTR' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {INTR} -params {\
"CC_INTERRUPT_EN:0x7" \
"DDRB_INTERRUPT_EN:0x3FF" \
"F2H_INTERRUPT_USED:false" \
"H2F_INTERRUPT_USED:false" \
"SW_INTERRUPT_EN:0x7F" }
mss_save_instance_config -component_name ${mss_name} -instance_name {INTR}

# Enabling/Disabling the instance 'MAC' in the MSS component
mss_enable_instance -component_name ${mss_name} -instance_name {MAC}

# Configuring the instance 'MAC' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {MAC} -params {\
"GMII_FABRIC_INTERFACE_EXPOSED:true" \
"LINE_SPEED:LINE_SPEED_100" \
"MAC_1588:false" \
"MANAGMENT:true" \
"MII_FABRIC_INTERFACE_EXPOSED:false" \
"PHY_MODE:PHY_MODE_GMII" \
"RGMII_FABRIC_INTERFACE_EXPOSED:false" \
"RGMII_INTERFACE_EXPOSED:false" \
"RMII_FABRIC_INTERFACE_EXPOSED:false" \
"RMII_INTERFACE_EXPOSED:false" \
"TBI_FABRIC_INTERFACE_EXPOSED:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {MAC}

# Enabling/Disabling the instance 'MDDR' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {MDDR}

# Enabling/Disabling the instance 'MMUART_0' in the MSS component
mss_enable_instance -component_name ${mss_name} -instance_name {MMUART_0}

# Configuring the instance 'MMUART_0' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {MMUART_0} -params {\
"ADVANCED_OPTION:false" \
"CLK_CONNECTION:CONNECTION_FABRIC" \
"CLK_FAB_CAPT:false" \
"CLK_GPIO_CAPT:false" \
"CTS_CONNECTION:CONNECTION_IO" \
"CTS_FAB_CAPT:false" \
"CTS_GPIO_CAPT:false" \
"DCD_CONNECTION:CONNECTION_IO" \
"DCD_FAB_CAPT:false" \
"DCD_GPIO_CAPT:false" \
"DSR_CONNECTION:CONNECTION_IO" \
"DSR_FAB_CAPT:false" \
"DSR_GPIO_CAPT:false" \
"DTR_CONNECTION:CONNECTION_IO" \
"DTR_FAB_CAPT:false" \
"DTR_GPIO_CAPT:false" \
"MODE:MODE_ASYNC" \
"MODE_DUPLEX:MODE_FULL" \
"RI_CONNECTION:CONNECTION_IO" \
"RI_FAB_CAPT:false" \
"RI_GPIO_CAPT:false" \
"RTS_CONNECTION:CONNECTION_IO" \
"RTS_FAB_CAPT:false" \
"RTS_GPIO_CAPT:false" \
"RXD_CONNECTION:CONNECTION_FABRIC" \
"RXD_FAB_CAPT:false" \
"RXD_GPIO_CAPT:false" \
"TXD_CONNECTION:CONNECTION_FABRIC" \
"TXD_FAB_CAPT:false" \
"TXD_GPIO_CAPT:false" \
"TXD_RXD_CONNECTION:CONNECTION_FABRIC" \
"TXD_RXD_FAB_CAPT:false" \
"TXD_RXD_GPIO_CAPT:false" \
"USE_MODEM:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {MMUART_0}

# Enabling/Disabling the instance 'MMUART_1' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {MMUART_1}

# Configuring the instance 'RESET' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {RESET} -params {\
"FAB_M3_RESET_N_USED:false" \
"FPGA_RESET_N_USED:true" \
"USER_MSS_RESET_N_USED:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {RESET}

# Enabling/Disabling the instance 'RTC' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {RTC}

# Configuring the instance 'SECURITY' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {SECURITY} -params {\
"CC_CACHEREGION_OVERRIDE:true" \
"CC_CONFIG_OVERRIDE:true" \
"CC_FLUSHINDX_OVERRIDE:true" \
"CC_LOCKBASEADDR_OVERRIDE:true" \
"DDR_CONFIG_OVERRIDE:true" \
"DDRB_BUF_TIMER_OVERRIDE:true" \
"DDRB_CONFIG_OVERRIDE:true" \
"DDRB_NB_ADR_OVERRIDE:true" \
"DDRB_NB_SIZE_OVERRIDE:true" \
"EDAC_ENABLE_OVERRIDE:true" \
"EDAC_INT_ENABLE_OVERRIDE:true" \
"ENVM_CONFIG_OVERRIDE:true" \
"ENVM_FAB_REMAP_OVERRIDE:true" \
"ENVM_REMAP_BASE_OVERRIDE:true" \
"ESRAM_CONFIG_OVERRIDE:true" \
"ESRAM_MAX_LAT_OVERRIDE:true" \
"ESRAM_PIPELINE_CONFIG_OVERRIDE:true" \
"FAB_IF_OVERRIDE:true" \
"FABRIC_MEMPROT_BASE_ADDRESS:0x00000000" \
"FABRIC_MEMPROT_IS_USED:false" \
"FABRIC_MEMPROT_REGION_SIZE:8MB" \
"GPIN_SRC_SEL_OVERRIDE:true" \
"GPIO_SYSRESET_SEL_OVERRIDE:true" \
"LOOPBACK_CTRL_OVERRIDE:true" \
"M3_CONFIG_OVERRIDE:true" \
"MAC_CONFIG_OVERRIDE:true" \
"MASTER_WEIGHT_CONFIG0_OVERRIDE:true" \
"MASTER_WEIGHT_CONFIG1_OVERRIDE:true" \
"MDDR_CONFIG_OVERRIDE:true" \
"MDDR_IO_CALIB_OVERRIDE:true" \
"MM0_1_2_MS0_ALLOWED_R:true" \
"MM0_1_2_MS0_ALLOWED_W:true" \
"MM0_1_2_MS1_ALLOWED_R:true" \
"MM0_1_2_MS1_ALLOWED_W:true" \
"MM0_1_2_MS2_ALLOWED_R:true" \
"MM0_1_2_MS2_ALLOWED_W:true" \
"MM0_1_2_MS3_ALLOWED_R:true" \
"MM0_1_2_MS3_ALLOWED_W:true" \
"MM0_1_2_MS6_ALLOWED_R:true" \
"MM0_1_2_MS6_ALLOWED_W:true" \
"MM3_6_7_8_MS0_ALLOWED_R:true" \
"MM3_6_7_8_MS0_ALLOWED_W:true" \
"MM3_6_7_8_MS1_ALLOWED_R:true" \
"MM3_6_7_8_MS1_ALLOWED_W:true" \
"MM3_6_7_8_MS2_ALLOWED_R:true" \
"MM3_6_7_8_MS2_ALLOWED_W:true" \
"MM3_6_7_8_MS3_ALLOWED_R:true" \
"MM3_6_7_8_MS3_ALLOWED_W:true" \
"MM3_6_7_8_MS6_ALLOWED_R:true" \
"MM3_6_7_8_MS6_ALLOWED_W:true" \
"MM4_5_FIC64_MS0_ALLOWED_R:true" \
"MM4_5_FIC64_MS0_ALLOWED_W:true" \
"MM4_5_FIC64_MS1_ALLOWED_R:true" \
"MM4_5_FIC64_MS1_ALLOWED_W:true" \
"MM4_5_FIC64_MS2_ALLOWED_R:true" \
"MM4_5_FIC64_MS2_ALLOWED_W:true" \
"MM4_5_FIC64_MS3_ALLOWED_R:true" \
"MM4_5_FIC64_MS3_ALLOWED_W:true" \
"MM4_5_FIC64_MS6_ALLOWED_R:true" \
"MM4_5_FIC64_MS6_ALLOWED_W:true" \
"MM9_MS0_ALLOWED_R:true" \
"MM9_MS0_ALLOWED_W:true" \
"MM9_MS1_ALLOWED_R:true" \
"MM9_MS1_ALLOWED_W:true" \
"MM9_MS2_ALLOWED_R:true" \
"MM9_MS2_ALLOWED_W:true" \
"MM9_MS3_ALLOWED_R:true" \
"MM9_MS3_ALLOWED_W:true" \
"MM9_MS6_ALLOWED_R:true" \
"MM9_MS6_ALLOWED_W:true" \
"MSS_INTERRUPT_ENABLE_OVERRIDE:true" \
"MSSDDR_CLK_CALIB_CONFIG_OVERRIDE:true" \
"MSSDDR_FACC_CONFIG_1_OVERRIDE:true" \
"MSSDDR_FACC_CONFIG_2_OVERRIDE:true" \
"MSSDDR_PLL_STATUS_HIGH_OVERRIDE:true" \
"MSSDDR_PLL_STATUS_LOW_OVERRIDE:true" \
"NVM0_LOWER_ALLOWED:true" \
"NVM0_LOWER_FABRIC_ACCESS:true" \
"NVM0_LOWER_M3ACCESS:true" \
"NVM0_LOWER_OTHERS_ACCESS:true" \
"NVM0_UPPER_ALLOWED:true" \
"NVM0_UPPER_FABRIC_ACCESS:true" \
"NVM0_UPPER_M3ACCESS:true" \
"NVM0_UPPER_OTHERS_ACCESS:true" \
"NVM1_LOWER_ALLOWED:true" \
"NVM1_LOWER_FABRIC_ACCESS:true" \
"NVM1_LOWER_M3ACCESS:true" \
"NVM1_LOWER_OTHERS_ACCESS:true" \
"NVM1_UPPER_ALLOWED:true" \
"NVM1_UPPER_FABRIC_ACCESS:true" \
"NVM1_UPPER_M3ACCESS:true" \
"NVM1_UPPER_OTHERS_ACCESS:true" \
"PERIPH_CLOCK_MUX_SEL_OVERRIDE:true" \
"PLL_LOCK_EN_OVERRIDE:true" \
"RTC_WAKEUP_CONFIG_OVERRIDE:true" \
"SOFT_INTERRUPT_OVERRIDE:true" \
"SOFTRESET_CAN_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_COMBLK_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_ENVM0_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_ENVM1_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_ESRAM0_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_ESRAM1_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_FIC32_0_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_FIC32_1_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_FPGA_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_G4SPI0_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_G4SPI1_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_HPDMA_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_I2C0_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_I2C1_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_MAC_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_MDDR_CTLR_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_MDDR_FIC64_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_MMUART0_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_MMUART1_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_MSS_GPIO_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_MSS_GPOUT_7_0_SOFT_RESET_OVERRIDE:true" \
"SOFTRESET_MSS_GPOUT_15_8_SOFT_RESET_OVERRIDE:true" \
"SOFTRESET_MSS_GPOUT_23_16_SOFT_RESET_OVERRIDE:true" \
"SOFTRESET_MSS_GPOUT_31_24_SOFT_RESET_OVERRIDE:true" \
"SOFTRESET_PDMA_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_TIMER_SOFTRESET_OVERRIDE:true" \
"SOFTRESET_USB_SOFTRESET_OVERRIDE:true" \
"SPARE_OUT_OVERRIDE:true" \
"USB_CONFIG_OVERRIDE:true" \
"USB_IO_INPUT_SEL_OVERRIDE:true" \
"WDOGCONFIG_OVERRIDE:true" }
mss_save_instance_config -component_name ${mss_name} -instance_name {SECURITY}

# Enabling/Disabling the instance 'SPI_0' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {SPI_0}

# Enabling/Disabling the instance 'SPI_1' in the MSS component
mss_disable_instance -component_name ${mss_name} -instance_name {SPI_1}

# Configuring the instance 'SWITCH' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {SWITCH} -params {\
"CORTEXM3_REMAP:ENVM" \
"ENVM_REMAP_BASE_ADDRESS:0x00000000" \
"ENVM_REMAP_FABRIC_BASE_ADDRESS:0x00000000" \
"ENVM_REMAP_FABRIC_IS_USED:false" \
"ENVM_REMAP_REGION_SIZE:256" \
"ESRAM_MAX_LAT_SW_MAX_LATENCY_ESRAM0:8" \
"ESRAM_MAX_LAT_SW_MAX_LATENCY_ESRAM1:8" \
"SW_WEIGHT_FAB_0:1" \
"SW_WEIGHT_FAB_1:1" \
"SW_WEIGHT_G:1" \
"SW_WEIGHT_GIGE:1" \
"SW_WEIGHT_HPDMA:1" \
"SW_WEIGHT_IC:1" \
"SW_WEIGHT_PDMA:1" \
"SW_WEIGHT_S:1" \
"SW_WEIGHT_USB:1" }
mss_save_instance_config -component_name ${mss_name} -instance_name {SWITCH}

# USB ULPI_B shares Bank 2 MSIO with the MOD1 (ESP8266) header. Disable USB so
# SpaceWire can use those fabric pins.
mss_disable_instance -component_name ${mss_name} -instance_name {USB}

# Enabling/Disabling the instance 'WATCHDOG' in the MSS component
mss_enable_instance -component_name ${mss_name} -instance_name {WATCHDOG}

# Configuring the instance 'WATCHDOG' in the MSS component
mss_configure_instance -component_name ${mss_name} -instance_name {WATCHDOG} -params {\
"WDOG_LOAD:0x1800000" \
"WDOG_MODE:MODE_RESET" \
"WDOG_MVRP:0xFFFFFFFF" \
"WDOGTIMEOUT_USED:false" }
mss_save_instance_config -component_name ${mss_name} -instance_name {WATCHDOG}

# Generating the MSS component
generate_component -component_name ${mss_name}

# Exporting Component Description of spw_adapter_MSS to TCL done
