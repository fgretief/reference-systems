#include "uart.h"
#include "console.h"
#include "spw.h"
#include "net.h"
#include "time.h"
#include "board.h"

/* Buttons are high while pressed. One line per press, after 20 ms stable. */
static void button_edge(uint8_t raw, uint8_t *stable, uint8_t *last,
                         uint32_t *since, uint32_t now, const char *msg)
{
    if (raw != *last) {
        *last = raw;
        *since = now;
        return;
    }
    if ((uint32_t)(now - *since) < 20u || raw == *stable) {
        return;
    }
    *stable = raw;
    if (raw != 0u) {
        uart_write(msg);
    }
}

/* LED0 is the 1 Hz heartbeat. Other bits are left alone. */
static void heartbeat_poll(void)
{
    static uint32_t next;
    static uint8_t primed;
    uint32_t now = time_ms();
    uint8_t leds;

    if (primed && (int32_t)(now - next) < 0) {
        return;
    }
    primed = 1u;
    next = now + 500u;
    leds = spw_get_leds();
    leds ^= 0x01u;
    spw_set_leds(leds);
}

static void button_poll(void)
{
    static uint8_t stable1;
    static uint8_t last1;
    static uint32_t since1;
    static uint8_t stable2;
    static uint8_t last2;
    static uint32_t since2;
    uint32_t buttons = SPW_REG_BTN;
    uint32_t now = time_ms();

    button_edge((uint8_t)((buttons & BTN_PB1) != 0u), &stable1, &last1, &since1, now, "PB1\n");
    button_edge((uint8_t)((buttons & BTN_PB2) != 0u), &stable2, &last2, &since2, now, "PB2\n");
}

int main(void)
{
    spw_packet_t pkt;

    time_init();
    uart_init(115200u);
    /* FPGA soft-reset override holds the fabric in reset until this bit
     * is cleared. Until then every FIC read returns the reset value. */
    SYSREG_SOFT_RST_CR &= ~SYSREG_FPGA_RESET;
    /* The PHY reset output stays low for about 1.3 ms after the fabric
     * starts. MDIO before that is lost when the PHY comes out of reset. */
    {
        uint32_t t0 = time_ms();
        while ((uint32_t)(time_ms() - t0) < 3u) {
        }
    }
    spw_init();
    net_init();
    console_init();

    for (;;) {
        WDOG_REFRESH = WDOG_REFRESH_KEY;
        time_poll();
        heartbeat_poll();
        button_poll();
        console_poll();
        net_poll();
        if (spw_recv_poll(&pkt)) {
            console_note_packet(&pkt);
            if (!pkt.overflow) {
                net_forward_spw(&pkt);
            }
            spw_set_leds((uint8_t)(spw_get_leds() ^ 0x02u));
        }
    }
}
