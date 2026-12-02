#ifndef SPW_ADAPTOR_NET_H
#define SPW_ADAPTOR_NET_H

#include <stdint.h>
#include "spw.h"

void net_init(void);
void net_poll(void);
void net_forward_spw(const spw_packet_t *pkt);

void net_set_ip(const uint8_t ip[4]);
void net_get_ip(uint8_t ip[4]);
void net_get_mac(uint8_t mac[6]);
void net_set_peer(const uint8_t ip[4]);
int  net_peer_set(void);
void net_get_peer(uint8_t ip[4]);
int  net_dhcp_ok(void);
void net_dhcp_renew(void);

#endif
