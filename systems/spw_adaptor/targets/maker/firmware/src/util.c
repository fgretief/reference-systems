#include "util.h"

static int hex_digit(char c)
{
    if (c >= '0' && c <= '9') {
        return c - '0';
    }
    if (c >= 'a' && c <= 'f') {
        return c - 'a' + 10;
    }
    if (c >= 'A' && c <= 'F') {
        return c - 'A' + 10;
    }
    return -1;
}

uint32_t parse_hex(const char *s, const char **end)
{
    uint32_t v = 0u;
    int d;

    if (s[0] == '0' && (s[1] == 'x' || s[1] == 'X')) {
        s += 2;
    }
    while ((d = hex_digit(*s)) >= 0) {
        v = (v << 4) | (uint32_t)d;
        ++s;
    }
    if (end != 0) {
        *end = s;
    }
    return v;
}

int parse_ipv4(const char *s, uint8_t out[4])
{
    int i;
    for (i = 0; i < 4; ++i) {
        unsigned v = 0u;
        if (*s < '0' || *s > '9') {
            return -1;
        }
        while (*s >= '0' && *s <= '9') {
            v = v * 10u + (unsigned)(*s - '0');
            if (v > 255u) {
                return -1;
            }
            ++s;
        }
        out[i] = (uint8_t)v;
        if (i < 3) {
            if (*s != '.') {
                return -1;
            }
            ++s;
        }
    }
    return (*s == '\0' || *s == ' ' || *s == '\r' || *s == '\n') ? 0 : -1;
}

void format_hex8(uint32_t v, char out[9])
{
    static const char *digits = "0123456789ABCDEF";
    int i;
    for (i = 7; i >= 0; --i) {
        out[i] = digits[v & 0xFu];
        v >>= 4;
    }
    out[8] = '\0';
}

void format_hex2(uint8_t v, char out[3])
{
    static const char *digits = "0123456789ABCDEF";
    out[0] = digits[(v >> 4) & 0xFu];
    out[1] = digits[v & 0xFu];
    out[2] = '\0';
}
