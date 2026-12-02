#ifndef SPW_ADAPTOR_TIME_H
#define SPW_ADAPTOR_TIME_H

#include <stdint.h>

void     time_init(void);
void     time_poll(void);
uint32_t time_ms(void);

#endif
