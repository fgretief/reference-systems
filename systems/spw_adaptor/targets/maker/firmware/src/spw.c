#include "spw.h"

void spw_init(void)
{
    SPW_REG_CTRL = 1u;
    SPW_REG_LED  = 0u;
}

void spw_set_leds(uint8_t mask)
{
    SPW_REG_LED = mask;
}

uint8_t spw_get_leds(void)
{
    return (uint8_t)(SPW_REG_LED & 0xFFu);
}

static void wait_tx_ready(void)
{
    while ((SPW_REG_STATUS & SPW_STATUS_TX_READY) == 0u) {
    }
}

int spw_send_bytes(const uint8_t *data, size_t len, int eep)
{
    size_t i;

    for (i = 0u; i < len; ++i) {
        wait_tx_ready();
        SPW_REG_TX = data[i];
    }
    wait_tx_ready();
    SPW_REG_TX = SPW_TX_LAST | (eep ? SPW_TX_EEP : 0u);
    return 0;
}

int spw_recv_poll(spw_packet_t *pkt)
{
    pkt->len = 0u;
    pkt->eep = 0u;
    pkt->overflow = 0u;

    if ((SPW_REG_STATUS & SPW_STATUS_RX_VALID) == 0u) {
        return 0;
    }

    for (;;) {
        uint32_t w;
        uint8_t byte;
        int last;
        int eep;

        while ((SPW_REG_STATUS & SPW_STATUS_RX_VALID) == 0u) {
        }
        w = SPW_REG_RX;
        byte = (uint8_t)(w & 0xFFu);
        last = (w & (1u << 8)) ? 1 : 0;
        eep = (w & (1u << 9)) ? 1 : 0;
        if (last) {
            pkt->eep = (uint8_t)eep;
            return 1;
        }
        if (pkt->len < SPW_PKT_MAX) {
            pkt->data[pkt->len++] = byte;
        } else {
            pkt->overflow = 1u;
        }
    }
}
