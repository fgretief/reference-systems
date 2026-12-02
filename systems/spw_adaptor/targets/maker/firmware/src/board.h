#ifndef SPW_ADAPTOR_BOARD_H
#define SPW_ADAPTOR_BOARD_H

#include <stdint.h>

#define SYS_CLK_HZ          50000000u
#define APB_CLK_HZ          50000000u

#define MMUART0_BASE        0x40000000u
#define MAC_BASE            0x40041000u
#define COMBLK_BASE         0x40016000u
#define SYSREG_BASE         0x40038000u
#define WDOG_REFRESH        (*(volatile uint32_t *)0x4000500Cu)
#define WDOG_REFRESH_KEY    0xAC15DE42u
#define SPW_BASE            0x30000000u

#define SYSREG_SOFT_RST_CR  (*(volatile uint32_t *)(SYSREG_BASE + 0x48u))
#define SYSREG_MAC_CR       (*(volatile uint32_t *)(SYSREG_BASE + 0x8Cu))
#define SYSREG_MAC_RESET    (1u << 4)
#define SYSREG_COMBLK_RESET (1u << 15)
#define SYSREG_FPGA_RESET   (1u << 16)
/* MAC_CR interface field, bits 4:2. 0x3 selects MII. */
#define SYSREG_MAC_CR_MII   (0x3u << 2)

#define SPW_REG_STATUS      (*(volatile uint32_t *)(SPW_BASE + 0x000u))
#define SPW_REG_TX          (*(volatile uint32_t *)(SPW_BASE + 0x004u))
#define SPW_REG_RX          (*(volatile uint32_t *)(SPW_BASE + 0x008u))
#define SPW_REG_CTRL        (*(volatile uint32_t *)(SPW_BASE + 0x00Cu))
#define SPW_REG_LED         (*(volatile uint32_t *)(SPW_BASE + 0x010u))
#define SPW_REG_BTN         (*(volatile uint32_t *)(SPW_BASE + 0x014u))
#define BTN_PB1             (1u << 0)
#define BTN_PB2             (1u << 1)

#define SPW_STATUS_TX_READY (1u << 0)
#define SPW_STATUS_RX_VALID (1u << 1)
#define SPW_STATUS_RX_LAST  (1u << 2)
#define SPW_STATUS_RX_EEP   (1u << 3)
#define SPW_STATUS_TX_DROP  (1u << 4)

#define SPW_TX_LAST         (1u << 8)
#define SPW_TX_EEP          (1u << 9)
#define SPW_RX_VALID_BIT    (1u << 31)

#define SPW_PKT_MAX         1400u

#define UDP_DISC_PORT       1000u
#define UDP_SPW_PORT        1001u
#define UDP_CMD_PORT        1002u

#define ETH_MTU             1514u

#endif
