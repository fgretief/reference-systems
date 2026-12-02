#include "uart.h"
#include "board.h"

/* MMUART is a 16550-compatible block. */
#define UART_RBR  (*(volatile uint32_t *)(MMUART0_BASE + 0x00u))
#define UART_THR  (*(volatile uint32_t *)(MMUART0_BASE + 0x00u))
#define UART_DLL  (*(volatile uint32_t *)(MMUART0_BASE + 0x00u))
#define UART_DLM  (*(volatile uint32_t *)(MMUART0_BASE + 0x04u))
#define UART_IER  (*(volatile uint32_t *)(MMUART0_BASE + 0x04u))
#define UART_FCR  (*(volatile uint32_t *)(MMUART0_BASE + 0x08u))
#define UART_LCR  (*(volatile uint32_t *)(MMUART0_BASE + 0x0Cu))
#define UART_LSR  (*(volatile uint32_t *)(MMUART0_BASE + 0x14u))

#define LCR_DLAB  (1u << 7)
#define LCR_8N1   0x03u
#define LSR_DR    (1u << 0)
#define LSR_THRE  (1u << 5)
#define FCR_ENABLE_FIFO 0x01u
#define FCR_CLEAR_RX    0x02u
#define FCR_CLEAR_TX    0x04u

void uart_init(uint32_t baud)
{
    uint32_t div = (APB_CLK_HZ + (baud * 8u)) / (baud * 16u);

    UART_IER = 0u;
    UART_LCR = LCR_DLAB;
    UART_DLL = div & 0xFFu;
    UART_DLM = (div >> 8) & 0xFFu;
    UART_LCR = LCR_8N1;
    UART_FCR = FCR_ENABLE_FIFO | FCR_CLEAR_RX | FCR_CLEAR_TX;
}

void uart_putc(char c)
{
    uint32_t spins = 0u;

    if (c == '\n') {
        uart_putc('\r');
    }
    while ((UART_LSR & LSR_THRE) == 0u) {
        if (++spins > 100000u) {
            return;
        }
    }
    UART_THR = (uint32_t)(uint8_t)c;
}

void uart_write(const char *s)
{
    while (*s != '\0') {
        uart_putc(*s++);
    }
}

void uart_write_n(const char *s, size_t n)
{
    size_t i;
    for (i = 0u; i < n; ++i) {
        uart_putc(s[i]);
    }
}

int uart_getc_nb(void)
{
    if ((UART_LSR & LSR_DR) == 0u) {
        return -1;
    }
    return (int)(UART_RBR & 0xFFu);
}
