# PDC vs Digi-Key M2S010-MKR-KIT schematic (Rev 1.0)

Source: Digikey Maker Kit schematic PDF (Avotra / Axelsys), sheets 3–7.
Device on schematic silk: **M2S010S-TQ144**. Libero project uses die **M2S010**, package **144 TQ**, range **COM**.

## Match table

| Port | PDC pin | Schematic | Bank / pad | Result |
| --- | --- | --- | --- | --- |
| MCCC_CLK_BASE | 23 | CLK_50MHZ_SF2 → MSIOD84PB6 | Bank 6, 2V5 | OK |
| MMUART_0_RXD_F2M | 1 | USB_UART_TXD (FTDI→FPGA) MSIO64NB7 | Bank 7, 3V3 | OK |
| MMUART_0_TXD_M2F | 2 | USB_UART_RXD (FPGA→FTDI) MSIO64PB7 | Bank 7, 3V3 | OK |
| Led[0..7] | 117,118,122,123,124,125,128,129 | DDRIO37/43/44/47 (QSG LED0–7) | Bank 0, 2V5 | OK vs QSG |
| REFCLK_SEL0 | 134 | DDRIO53NB0 | Bank 0, 2V5 | OK |
| REFCLK_SEL1 | 135 | DDRIO53PB0 | Bank 0, 2V5 | OK |
| COMA_MODE | 131 | DDRIO48PB0 | Bank 0, 2V5 | OK |
| ETH_NRESET | 136 | DDRIO55NB0 NRESET | Bank 0, 2V5 | OK |
| GMII_MDIO | 27 | MSIOD90NB6 | Bank 6, 2V5 | OK |
| GMII_MDC | 28 | MSIOD90PB6 | Bank 6, 2V5 | OK |
| GMII_TXD[7:0] | 29,30,32,33,36,37,38,43 | MSIOD93/96/98/99 + MSIO102 | 6 / 4, 2V5 | OK |
| GMII_GTX_CLK | 44 | MSIO102NB4 | Bank 4 | OK |
| GMII_TX_CLK | 24 | MSIOD85PB6 | Bank 6 | OK |
| GMII_TX_ER | 47 | MSIO103PB4 / PROBE_A | Bank 4 | OK (needs probes free) |
| GMII_TX_EN | 48 | MSIO104NB4 | Bank 4 | OK |
| GMII_RX_ER | 49 | MSIO104PB4 | Bank 4 | OK |
| GMII_RX_CLK | 52 | MSIO105PB4 | Bank 4 | OK |
| GMII_RX_DV | 53 | MSIO105NB4 | Bank 4 | OK |
| GMII_RXD[7:0] | 64,63,61,60,58,57,56,55 | MSIO113/109/108/106 | Bank 4 | OK |
| GMII_CRS | 66 | MSIO114PB4 | Bank 4 | OK |
| GMII_COL | 67 | MSIO114NB4 | Bank 4 | OK |

## SpaceWire on MOD1 (ESP8266 footprint)

| SpW port | MOD1 pin | ESP8266 net | FPGA pin | I/O std |
| --- | --- | --- | --- | --- |
| Spw_DIn | 2 | TXO | 83 | LVCMOS33 |
| Spw_DOut | 7 | RXI | 82 | LVCMOS33 |
| Spw_SIn | 3 | GPIO2 | 81 | LVCMOS33 |
| Spw_SOut | 5 | GPIO0 | 93 | LVCMOS33 |

Bank 2 is 3.3V. External LVDS PHY sits off-board on the MOD1 header.

## Notes

1. **I/O standards** must match bank voltage: LVCMOS25 on Banks 0/4/6, LVCMOS33 on Banks 2/7. Default LVCMOS33 on 2.5V pins caused PDC-13.
2. **Probe pin.** GMII_TX_ER uses pin 47 (`PROBE_A`). `RESTRICTPROBEPINS:0` is set in `build.tcl`.
3. **Die variant.** Schematic marks **M2S010S**; we use `M2S010` + COM (same TQ144 pinout).
