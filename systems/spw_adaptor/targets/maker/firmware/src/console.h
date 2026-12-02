#ifndef SPW_ADAPTOR_CONSOLE_H
#define SPW_ADAPTOR_CONSOLE_H

#include "spw.h"

void console_init(void);
void console_poll(void);
void console_note_packet(const spw_packet_t *pkt);

#endif
