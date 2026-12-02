#include "mac.h"
#include "board.h"

/*
 * Minimal SmartFusion2 MSS Ethernet MAC driver for 100 Mb/s MII/nibble
 * (Libero MSS_MAC_PHY_INTERFACE=MII, VSC8541 at MDIO address 0).
 * Register map and DMA descriptor layout match the Firmware Catalog
 * SmartFusion2_MSS_Ethernet_MAC driver.
 */

#define MAC_CFG1            (*(volatile uint32_t *)(MAC_BASE + 0x00u))
#define MAC_CFG2            (*(volatile uint32_t *)(MAC_BASE + 0x04u))
#define MAC_IFG             (*(volatile uint32_t *)(MAC_BASE + 0x08u))
#define MAC_HALF_DUPLEX     (*(volatile uint32_t *)(MAC_BASE + 0x0Cu))
#define MAC_MAX_FRAME_LEN   (*(volatile uint32_t *)(MAC_BASE + 0x10u))
#define MAC_MII_CONFIG      (*(volatile uint32_t *)(MAC_BASE + 0x20u))
#define MAC_MII_COMMAND     (*(volatile uint32_t *)(MAC_BASE + 0x24u))
#define MAC_MII_ADDRESS     (*(volatile uint32_t *)(MAC_BASE + 0x28u))
#define MAC_MII_CTRL        (*(volatile uint32_t *)(MAC_BASE + 0x2Cu))
#define MAC_MII_STATUS      (*(volatile uint32_t *)(MAC_BASE + 0x30u))
#define MAC_MII_INDICATORS  (*(volatile uint32_t *)(MAC_BASE + 0x34u))
#define MAC_INTERFACE_CTRL  (*(volatile uint32_t *)(MAC_BASE + 0x38u))
#define MAC_STATION_ADDR1   (*(volatile uint32_t *)(MAC_BASE + 0x40u))
#define MAC_STATION_ADDR2   (*(volatile uint32_t *)(MAC_BASE + 0x44u))

#define MAC_FIFO_CFG0       (*(volatile uint32_t *)(MAC_BASE + 0x48u))
#define MAC_FIFO_CFG1       (*(volatile uint32_t *)(MAC_BASE + 0x4Cu))
#define MAC_FIFO_CFG2       (*(volatile uint32_t *)(MAC_BASE + 0x50u))
#define MAC_FIFO_CFG3       (*(volatile uint32_t *)(MAC_BASE + 0x54u))
#define MAC_FIFO_CFG4       (*(volatile uint32_t *)(MAC_BASE + 0x58u))
#define MAC_FIFO_CFG5       (*(volatile uint32_t *)(MAC_BASE + 0x5Cu))

#define MAC_DMA_TX_CTRL     (*(volatile uint32_t *)(MAC_BASE + 0x180u))
#define MAC_DMA_TX_DESC     (*(volatile uint32_t *)(MAC_BASE + 0x184u))
#define MAC_DMA_TX_STATUS   (*(volatile uint32_t *)(MAC_BASE + 0x188u))
#define MAC_DMA_RX_CTRL     (*(volatile uint32_t *)(MAC_BASE + 0x18Cu))
#define MAC_DMA_RX_DESC     (*(volatile uint32_t *)(MAC_BASE + 0x190u))
#define MAC_DMA_RX_STATUS   (*(volatile uint32_t *)(MAC_BASE + 0x194u))
#define MAC_DMA_IRQ_MASK    (*(volatile uint32_t *)(MAC_BASE + 0x198u))
#define MAC_DMA_IRQ         (*(volatile uint32_t *)(MAC_BASE + 0x19Cu))

#define CFG1_TX_EN          (1u << 0)
#define CFG1_RX_EN          (1u << 2)
#define CFG1_TX_FCTL        (1u << 4)
#define CFG1_RX_FCTL        (1u << 5)
#define CFG2_FDX            (1u << 0)
#define CFG2_CRC_EN         (1u << 1)
#define CFG2_PAD_EN         (1u << 2)
#define CFG2_LENGTH_CHECK   (1u << 4)
#define CFG2_INTERFACE_MODE_NIBBLE (1u << 8)
#define CFG2_PREAMBLE_LEN7  (7u << 12)

#define MII_COMMAND_READ    (1u << 0)
#define MII_INDICATORS_BUSY (1u << 0)
#define MII_INDICATORS_NV   (1u << 2)

#define FIFO_CFG0_ENABLE_ALL \
    ((1u << 8) | (1u << 9) | (1u << 10) | (1u << 11) | (1u << 12))
#define FIFO_CFG1_DEFVAL    0x0FFF0000u
#define FIFO_CFG2_DEFVAL    0x04000180u
#define FIFO_CFG3_DEFVAL    0x0258FFFFu
#define FIFO_CFG4_DEFVAL    0x0000FFFFu
#define FIFO_CFG5_DEFVAL    0x0007EFEFu /* MII */

#define DMA_TX_CTRL_ENABLE  (1u << 0)
#define DMA_RX_CTRL_ENABLE  (1u << 0)
#define DMA_TX_STATUS_TXPKT_SENT (1u << 0)
#define DMA_RX_STATUS_RXPKT_RCVD (1u << 0)

#define DESC_EMPTY          (1u << 31)
#define DESC_PKT_SIZE_MASK  0xFFFu

/* Hardware DMA descriptor: addr, size/flags, next (matches MSS MAC driver). */
typedef struct {
    uint32_t buf_adr;
    uint32_t pkt_size;
    uint32_t next;
    uint32_t unused;
} mac_desc_t;

/* Maker-board VSC8541 answers at address 0 (ID 0x00070771). */
#define PHY_ADDR            0u

#define RX_DESC_COUNT 4u
#define TX_DESC_COUNT 2u

static mac_desc_t g_rx_desc[RX_DESC_COUNT];
static mac_desc_t g_tx_desc[TX_DESC_COUNT];
static uint8_t    g_rx_buf[RX_DESC_COUNT][ETH_MTU];
static uint8_t    g_tx_buf[TX_DESC_COUNT][ETH_MTU];
static uint32_t   g_rx_idx;
static uint32_t   g_tx_idx;
static uint8_t    g_mac[6];

static void delay_loops(volatile uint32_t n)
{
    while (n-- > 0u) {
    }
}

/* Return 0 if the management interface stays busy. Bit 1 of MII_COMMAND is
 * SCAN, not a write, and leaves BUSY set. A write is the MII_CTRL store. */
static int mdio_idle(void)
{
    uint32_t spins = 100000u;

    while ((MAC_MII_INDICATORS & MII_INDICATORS_BUSY) != 0u) {
        if (--spins == 0u) {
            return 0;
        }
    }
    return 1;
}

uint16_t mac_mdio_read(uint8_t phy, uint8_t reg)
{
    uint32_t spins = 100000u;

    if (!mdio_idle()) {
        return 0u;
    }
    MAC_MII_ADDRESS = ((uint32_t)phy << 8) | (uint32_t)reg;
    MAC_MII_COMMAND = MII_COMMAND_READ;
    while (spins != 0u) {
        uint32_t ind = MAC_MII_INDICATORS;
        --spins;
        if ((ind & (MII_INDICATORS_BUSY | MII_INDICATORS_NV)) == 0u) {
            break;
        }
    }
    MAC_MII_COMMAND = 0u;
    if (spins == 0u) {
        return 0u;
    }
    return (uint16_t)(MAC_MII_STATUS & 0xFFFFu);
}

void mac_mdio_write(uint8_t phy, uint8_t reg, uint16_t value)
{
    if (!mdio_idle()) {
        return;
    }
    MAC_MII_ADDRESS = ((uint32_t)phy << 8) | (uint32_t)reg;
    MAC_MII_CTRL = value;
}

static void phy_init(void)
{
    uint16_t bmcr;
    uint32_t t;

    /* Soft-reset PHY (BMCR), clear power-down, advertise 100FD, restart ANEG. */
    mac_mdio_write(PHY_ADDR, 0u, 0x8000u);
    delay_loops(100000u);
    bmcr = mac_mdio_read(PHY_ADDR, 0u);
    bmcr &= (uint16_t)~0x0800u;
    mac_mdio_write(PHY_ADDR, 0u, bmcr);

    mac_mdio_write(PHY_ADDR, 4u, 0x0101u); /* 100FULL only in advertisement */
    mac_mdio_write(PHY_ADDR, 9u, 0u);      /* no 1000 advertise */
    bmcr = mac_mdio_read(PHY_ADDR, 0u);
    bmcr |= 0x1200u; /* ANEG enable + restart */
    mac_mdio_write(PHY_ADDR, 0u, bmcr);

    for (t = 0u; t < 2000000u; ++t) {
        if ((mac_mdio_read(PHY_ADDR, 1u) & 0x0020u) != 0u) {
            break;
        }
    }
}

void mac_init(const uint8_t mac_addr[6])
{
    uint32_t i;

    for (i = 0u; i < 6u; ++i) {
        g_mac[i] = mac_addr[i];
    }

    /* The MSS holds the MAC in soft reset until firmware releases it.
     * MDIO does not run, and MII_INDICATORS stays busy, until that happens.
     * MAC_CR selects the MII fabric interface. */
    SYSREG_SOFT_RST_CR |= SYSREG_MAC_RESET;
    SYSREG_SOFT_RST_CR &= ~SYSREG_MAC_RESET;
    SYSREG_MAC_CR = (SYSREG_MAC_CR & ~(7u << 2)) | SYSREG_MAC_CR_MII;

    MAC_CFG1 = 0u;
    MAC_DMA_TX_CTRL = 0u;
    MAC_DMA_RX_CTRL = 0u;

    /* MII / 100 Mb/s nibble mode (matches Libero MSS_MAC_PHY_INTERFACE=0). */
    MAC_CFG2 = CFG2_FDX | CFG2_CRC_EN | CFG2_PAD_EN | CFG2_LENGTH_CHECK |
               CFG2_INTERFACE_MODE_NIBBLE | CFG2_PREAMBLE_LEN7;
    MAC_IFG = 0x40605060u;
    MAC_HALF_DUPLEX = 0x00A1F037u;
    MAC_MAX_FRAME_LEN = ETH_MTU + 4u;
    MAC_MII_CONFIG = 0x00000007u; /* MDIO clock divider for 50 MHz PCLK */
    MAC_INTERFACE_CTRL = 0u;

    MAC_FIFO_CFG0 = FIFO_CFG0_ENABLE_ALL;
    MAC_FIFO_CFG1 = FIFO_CFG1_DEFVAL;
    MAC_FIFO_CFG2 = FIFO_CFG2_DEFVAL;
    MAC_FIFO_CFG3 = FIFO_CFG3_DEFVAL;
    MAC_FIFO_CFG4 = FIFO_CFG4_DEFVAL;
    MAC_FIFO_CFG5 = FIFO_CFG5_DEFVAL;

    MAC_STATION_ADDR1 =
        ((uint32_t)mac_addr[0] << 24) |
        ((uint32_t)mac_addr[1] << 16) |
        ((uint32_t)mac_addr[2] << 8) |
        (uint32_t)mac_addr[3];
    MAC_STATION_ADDR2 =
        ((uint32_t)mac_addr[4] << 24) |
        ((uint32_t)mac_addr[5] << 16);

    for (i = 0u; i < RX_DESC_COUNT; ++i) {
        g_rx_desc[i].buf_adr = (uint32_t)&g_rx_buf[i][0];
        g_rx_desc[i].pkt_size = DESC_EMPTY;
        g_rx_desc[i].next = (uint32_t)&g_rx_desc[(i + 1u) % RX_DESC_COUNT];
        g_rx_desc[i].unused = 0u;
    }
    for (i = 0u; i < TX_DESC_COUNT; ++i) {
        g_tx_desc[i].buf_adr = (uint32_t)&g_tx_buf[i][0];
        g_tx_desc[i].pkt_size = DESC_EMPTY;
        g_tx_desc[i].next = (uint32_t)&g_tx_desc[(i + 1u) % TX_DESC_COUNT];
        g_tx_desc[i].unused = 0u;
    }
    g_rx_idx = 0u;
    g_tx_idx = 0u;

    MAC_DMA_RX_DESC = (uint32_t)&g_rx_desc[0];
    MAC_DMA_TX_DESC = (uint32_t)&g_tx_desc[0];
    MAC_DMA_IRQ_MASK = 0u;
    MAC_DMA_IRQ = 0xFFFFFFFFu;

    phy_init();

    MAC_CFG1 = CFG1_TX_EN | CFG1_RX_EN | CFG1_TX_FCTL | CFG1_RX_FCTL;
    MAC_DMA_RX_CTRL = DMA_RX_CTRL_ENABLE;
    MAC_DMA_TX_CTRL = DMA_TX_CTRL_ENABLE;
}

int mac_link_up(void)
{
    uint16_t bmsr = mac_mdio_read(PHY_ADDR, 1u);
    return (bmsr & 0x0004u) ? 1 : 0;
}

int mac_recv(uint8_t *frame, size_t max_len, size_t *out_len)
{
    mac_desc_t *d = &g_rx_desc[g_rx_idx];
    uint32_t size;

    if ((d->pkt_size & DESC_EMPTY) != 0u) {
        return 0;
    }
    size = d->pkt_size & DESC_PKT_SIZE_MASK;
    if (size > max_len) {
        size = (uint32_t)max_len;
    }
    {
        uint32_t i;
        for (i = 0u; i < size; ++i) {
            frame[i] = g_rx_buf[g_rx_idx][i];
        }
    }
    *out_len = size;
    d->pkt_size = DESC_EMPTY;
    g_rx_idx = (g_rx_idx + 1u) % RX_DESC_COUNT;
    MAC_DMA_RX_STATUS = DMA_RX_STATUS_RXPKT_RCVD;
    MAC_DMA_RX_CTRL = DMA_RX_CTRL_ENABLE;
    return 1;
}

int mac_send(const uint8_t *frame, size_t len)
{
    mac_desc_t *d = &g_tx_desc[g_tx_idx];
    uint32_t i;
    uint32_t guard = 1000000u;

    while ((d->pkt_size & DESC_EMPTY) == 0u) {
        if (--guard == 0u) {
            return -1;
        }
    }
    if (len > ETH_MTU) {
        len = ETH_MTU;
    }
    for (i = 0u; i < len; ++i) {
        g_tx_buf[g_tx_idx][i] = frame[i];
    }
    d->buf_adr = (uint32_t)&g_tx_buf[g_tx_idx][0];
    d->pkt_size = (uint32_t)len;
    g_tx_idx = (g_tx_idx + 1u) % TX_DESC_COUNT;
    MAC_DMA_TX_STATUS = DMA_TX_STATUS_TXPKT_SENT;
    MAC_DMA_TX_CTRL = DMA_TX_CTRL_ENABLE;
    return 0;
}
