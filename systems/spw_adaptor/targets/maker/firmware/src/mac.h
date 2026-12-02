#ifndef SPW_ADAPTOR_MAC_H
#define SPW_ADAPTOR_MAC_H

#include <stddef.h>
#include <stdint.h>

void mac_init(const uint8_t mac_addr[6]);
int  mac_link_up(void);
int  mac_recv(uint8_t *frame, size_t max_len, size_t *out_len);
int  mac_send(const uint8_t *frame, size_t len);

uint16_t mac_mdio_read(uint8_t phy, uint8_t reg);
void     mac_mdio_write(uint8_t phy, uint8_t reg, uint16_t value);

#endif
