#include "time.h"
#include "board.h"

#define SYST_CSR   (*(volatile uint32_t *)0xE000E010u)
#define SYST_RVR   (*(volatile uint32_t *)0xE000E014u)
#define SYST_CVR   (*(volatile uint32_t *)0xE000E018u)

#define SYST_CSR_ENABLE    (1u << 0)
#define SYST_CSR_CLKSOURCE (1u << 2)
#define SYST_CSR_COUNTFLAG (1u << 16)

static volatile uint32_t g_ms;

void time_init(void)
{
    g_ms = 0u;
    SYST_CSR = 0u;
    SYST_RVR = (SYS_CLK_HZ / 1000u) - 1u;
    SYST_CVR = 0u;
    SYST_CSR = SYST_CSR_CLKSOURCE | SYST_CSR_ENABLE;
}

void time_poll(void)
{
    if ((SYST_CSR & SYST_CSR_COUNTFLAG) != 0u) {
        ++g_ms;
    }
}

uint32_t time_ms(void)
{
    time_poll();
    return g_ms;
}
