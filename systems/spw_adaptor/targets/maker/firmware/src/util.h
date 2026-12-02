#ifndef SPW_ADAPTOR_UTIL_H
#define SPW_ADAPTOR_UTIL_H

#include <stdint.h>

uint32_t parse_hex(const char *s, const char **end);
int      parse_ipv4(const char *s, uint8_t out[4]);
void     format_hex8(uint32_t v, char out[9]);
void     format_hex2(uint8_t v, char out[3]);

#endif
