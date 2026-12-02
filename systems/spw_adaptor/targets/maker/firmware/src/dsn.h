#ifndef SPW_ADAPTOR_DSN_H
#define SPW_ADAPTOR_DSN_H

#include <stdint.h>

/* Read the 128-bit device serial number. Returns 0 on success. */
int dsn_read(uint8_t out[16]);

/* Build a locally-administered unicast MAC from the DSN (or a fallback). */
void dsn_mac(uint8_t mac[6]);

#endif
