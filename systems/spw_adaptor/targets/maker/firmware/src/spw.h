#ifndef SPW_ADAPTOR_SPW_H
#define SPW_ADAPTOR_SPW_H

#include <stddef.h>
#include <stdint.h>
#include "board.h"

typedef struct {
    uint8_t  data[SPW_PKT_MAX];
    uint16_t len;
    uint8_t  eep;
    uint8_t  overflow;
} spw_packet_t;

void     spw_init(void);
void     spw_set_leds(uint8_t mask);
uint8_t  spw_get_leds(void);
int      spw_send_bytes(const uint8_t *data, size_t len, int eep);
int      spw_recv_poll(spw_packet_t *pkt);

#endif
