#ifndef SPW_ADAPTOR_DHCP_H
#define SPW_ADAPTOR_DHCP_H

#include <stdint.h>
#include <stddef.h>

void dhcp_init(const uint8_t mac[6]);
void dhcp_start(void);
void dhcp_stop_static(const uint8_t ip[4]);
void dhcp_poll(void);
int  dhcp_handle_udp(const uint8_t *udp, uint16_t udp_len,
                     const uint8_t src_ip[4]);
int  dhcp_bound(void);
void dhcp_get_ip(uint8_t ip[4]);
void dhcp_get_server(uint8_t ip[4]);

/* Provided by net.c */
int  net_udp_send(const uint8_t dst_mac[6],
                  const uint8_t src_ip[4],
                  const uint8_t dst_ip[4],
                  uint16_t src_port,
                  uint16_t dst_port,
                  const uint8_t *payload,
                  uint16_t len);
void net_set_ip_internal(const uint8_t ip[4]);

#endif
