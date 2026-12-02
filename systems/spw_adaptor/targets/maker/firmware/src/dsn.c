#include "dsn.h"
#include "board.h"

/*
 * Polled Serial Number system service via COMM_BLK.
 * Request: CMD=0x01 + little-endian pointer to a 16-byte eSRAM buffer.
 * Response: CMD, STATUS, pointer echo (6 bytes).
 */

#define COMBLK_CONTROL      (*(volatile uint32_t *)(COMBLK_BASE + 0x00u))
#define COMBLK_STATUS       (*(volatile uint32_t *)(COMBLK_BASE + 0x04u))
#define COMBLK_INT_ENABLE   (*(volatile uint32_t *)(COMBLK_BASE + 0x08u))
#define COMBLK_DATA8        (*(volatile uint32_t *)(COMBLK_BASE + 0x10u))
#define COMBLK_DATA32       (*(volatile uint32_t *)(COMBLK_BASE + 0x14u))
#define COMBLK_FRAME_START8 (*(volatile uint32_t *)(COMBLK_BASE + 0x18u))

#define CR_FLUSHOUT         (1u << 0)
#define CR_SIZETX           (1u << 2)
#define CR_ENABLE           (1u << 4)
#define CR_LOOPBACK         (1u << 5)

#define ST_TXTOKAY          (1u << 0)
#define ST_RCVOKAY          (1u << 1)

#define DATA8_COMMAND       0x8000u
#define SERIAL_NUMBER_CMD   0x01u

#define DSN_TIMEOUT_ITERS   2000000u

static void comblk_wait_tx(void)
{
    while ((COMBLK_STATUS & ST_TXTOKAY) == 0u) {
    }
}

static void comblk_flush_out(void)
{
    COMBLK_CONTROL |= CR_FLUSHOUT;
    while ((COMBLK_CONTROL & CR_FLUSHOUT) != 0u) {
    }
}

static int comblk_read_byte(uint16_t *out, uint32_t *timeout)
{
    while ((COMBLK_STATUS & ST_RCVOKAY) == 0u) {
        if (*timeout == 0u) {
            return -1;
        }
        --(*timeout);
    }
    *out = (uint16_t)COMBLK_DATA8;
    return 0;
}

int dsn_read(uint8_t out[16])
{
    uint8_t response[6];
    uint32_t timeout = DSN_TIMEOUT_ITERS;
    uint16_t word;
    uint32_t i;
    int idx = 0;

    for (i = 0u; i < 16u; ++i) {
        out[i] = 0u;
    }

    /* Take COMBLK out of soft reset and enable it. */
    SYSREG_SOFT_RST_CR &= ~SYSREG_COMBLK_RESET;
    COMBLK_INT_ENABLE = 0u;
    COMBLK_CONTROL &= ~CR_LOOPBACK;
    COMBLK_CONTROL |= CR_ENABLE;
    comblk_flush_out();

    /* CMD opcode framed as a command byte. */
    COMBLK_CONTROL &= ~CR_SIZETX;
    comblk_wait_tx();
    COMBLK_FRAME_START8 = SERIAL_NUMBER_CMD;

    /* Pointer to destination buffer (must be in eSRAM). */
    COMBLK_CONTROL |= CR_SIZETX;
    comblk_wait_tx();
    COMBLK_DATA32 = (uint32_t)out;
    COMBLK_CONTROL &= ~CR_SIZETX;

    /* Drain the 6-byte response: CMD, STATUS, DSNPTR[4]. */
    while (idx < 6) {
        if (comblk_read_byte(&word, &timeout) != 0) {
            return -1;
        }
        if ((word & DATA8_COMMAND) != 0u && idx == 0) {
            response[idx++] = (uint8_t)word;
            continue;
        }
        if (idx == 0) {
            /* Discard async opcodes we did not request. */
            continue;
        }
        response[idx++] = (uint8_t)word;
    }

    if (response[0] != SERIAL_NUMBER_CMD || response[1] != 0u) {
        return -1;
    }
    return 0;
}

void dsn_mac(uint8_t mac[6])
{
    uint8_t dsn[16];
    int ok = dsn_read(dsn);

    if (ok == 0) {
        /* Locally administered, unicast. Fold DSN into 46 bits. */
        mac[0] = 0x02u;
        mac[1] = (uint8_t)(dsn[0] ^ dsn[8]);
        mac[2] = (uint8_t)(dsn[1] ^ dsn[9]);
        mac[3] = (uint8_t)(dsn[2] ^ dsn[10]);
        mac[4] = (uint8_t)(dsn[3] ^ dsn[11]);
        mac[5] = (uint8_t)(dsn[4] ^ dsn[12] ^ dsn[5] ^ dsn[13]);
        if (mac[1] == 0u && mac[2] == 0u && mac[3] == 0u &&
            mac[4] == 0u && mac[5] == 0u) {
            mac[5] = 0x01u;
        }
    } else {
        /* Fallback if the system service is unavailable. */
        mac[0] = 0x02u;
        mac[1] = 0x53u;
        mac[2] = 0x50u;
        mac[3] = 0x57u;
        mac[4] = 0x00u;
        mac[5] = 0x01u;
    }
}
