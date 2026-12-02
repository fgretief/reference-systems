#ifndef SPW_ADAPTOR_UART_H
#define SPW_ADAPTOR_UART_H

#include <stddef.h>
#include <stdint.h>

void uart_init(uint32_t baud);
void uart_putc(char c);
void uart_write(const char *s);
void uart_write_n(const char *s, size_t n);
int  uart_getc_nb(void);

#endif
