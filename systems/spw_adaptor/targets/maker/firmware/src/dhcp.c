#include "dhcp.h"
#include "board.h"
#include "time.h"

#include <stddef.h>

#define DHCP_CLIENT_PORT 68u
#define DHCP_SERVER_PORT 67u

#define DHCP_OP_BOOTREQUEST 1u
#define DHCP_OP_BOOTREPLY   2u
#define DHCP_HTYPE_ETH      1u
#define DHCP_MAGIC          0x63825363u

#define DHCPDISCOVER 1u
#define DHCPOFFER    2u
#define DHCPREQUEST  3u
#define DHCPACK      5u
#define DHCPNAK      6u

#define OPT_PAD          0u
#define OPT_SUBNET       1u
#define OPT_ROUTER       3u
#define OPT_HOSTNAME     12u
#define OPT_REQ_IP       50u
#define OPT_LEASE        51u
#define OPT_MSG_TYPE     53u
#define OPT_SERVER_ID    54u
#define OPT_PARAM_REQ    55u
#define OPT_END          255u

enum {
    ST_INIT = 0,
    ST_SELECTING,
    ST_REQUESTING,
    ST_BOUND,
    ST_RENEWING,
    ST_STATIC
};

static uint8_t  g_mac[6];
static uint8_t  g_ip[4];
static uint8_t  g_server[4];
static uint8_t  g_offered[4];
static uint8_t  g_state;
static uint32_t g_xid;
static uint32_t g_lease_ms;
static uint32_t g_t1_ms;
static uint32_t g_bound_at;
static uint32_t g_next_tx;
static uint8_t  g_retries;
static uint8_t  g_msg[548];

static const uint8_t g_bcast_mac[6] = {
    0xFFu, 0xFFu, 0xFFu, 0xFFu, 0xFFu, 0xFFu
};
static const uint8_t g_zero_ip[4] = { 0u, 0u, 0u, 0u };
static const uint8_t g_bcast_ip[4] = { 255u, 255u, 255u, 255u };

static uint32_t rd32(const uint8_t *p)
{
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static void wr32(uint8_t *p, uint32_t v)
{
    p[0] = (uint8_t)(v >> 24);
    p[1] = (uint8_t)(v >> 16);
    p[2] = (uint8_t)(v >> 8);
    p[3] = (uint8_t)v;
}

static void copy4(uint8_t *d, const uint8_t *s)
{
    d[0] = s[0];
    d[1] = s[1];
    d[2] = s[2];
    d[3] = s[3];
}

static int ip_is_zero(const uint8_t ip[4])
{
    return ip[0] == 0u && ip[1] == 0u && ip[2] == 0u && ip[3] == 0u;
}

static uint16_t build_packet(uint8_t msg_type, int include_req_ip)
{
    uint8_t *o;
    uint16_t i;
    char host[12];

    for (i = 0u; i < 548u; ++i) {
        g_msg[i] = 0u;
    }

    g_msg[0] = DHCP_OP_BOOTREQUEST;
    g_msg[1] = DHCP_HTYPE_ETH;
    g_msg[2] = 6u;
    g_msg[3] = 0u;
    wr32(&g_msg[4], g_xid);
    /* ciaddr when renewing with a known address */
    if (g_state == ST_RENEWING || g_state == ST_BOUND) {
        copy4(&g_msg[12], g_ip);
    }
    for (i = 0u; i < 6u; ++i) {
        g_msg[28u + i] = g_mac[i];
    }
    wr32(&g_msg[236], DHCP_MAGIC);

    o = &g_msg[240];
    *o++ = OPT_MSG_TYPE;
    *o++ = 1u;
    *o++ = msg_type;

    if (!ip_is_zero(g_server) && msg_type == DHCPREQUEST && g_state != ST_RENEWING) {
        *o++ = OPT_SERVER_ID;
        *o++ = 4u;
        copy4(o, g_server);
        o += 4;
    }
    if (include_req_ip) {
        *o++ = OPT_REQ_IP;
        *o++ = 4u;
        copy4(o, g_offered);
        o += 4;
    }

    host[0] = 's';
    host[1] = 'p';
    host[2] = 'w';
    host[3] = '-';
    {
        static const char *hex = "0123456789abcdef";
        host[4] = hex[(g_mac[3] >> 4) & 0xFu];
        host[5] = hex[g_mac[3] & 0xFu];
        host[6] = hex[(g_mac[4] >> 4) & 0xFu];
        host[7] = hex[g_mac[4] & 0xFu];
        host[8] = hex[(g_mac[5] >> 4) & 0xFu];
        host[9] = hex[g_mac[5] & 0xFu];
        host[10] = '\0';
    }
    *o++ = OPT_HOSTNAME;
    *o++ = 10u;
    for (i = 0u; i < 10u; ++i) {
        *o++ = (uint8_t)host[i];
    }

    *o++ = OPT_PARAM_REQ;
    *o++ = 3u;
    *o++ = OPT_SUBNET;
    *o++ = OPT_ROUTER;
    *o++ = OPT_LEASE;

    *o++ = OPT_END;

    return (uint16_t)(o - g_msg);
}

static void send_discover(void)
{
    uint16_t len = build_packet(DHCPDISCOVER, 0);
    net_udp_send(g_bcast_mac, g_zero_ip, g_bcast_ip,
                 DHCP_CLIENT_PORT, DHCP_SERVER_PORT, g_msg, len);
}

static void send_request(int renew)
{
    uint16_t len = build_packet(DHCPREQUEST, renew ? 0 : 1);
    const uint8_t *dst_ip = renew ? g_server : g_bcast_ip;
    const uint8_t *src_ip = renew ? g_ip : g_zero_ip;

    /* Server MAC unknown — use Ethernet broadcast for renewals too. */
    net_udp_send(g_bcast_mac, src_ip, dst_ip,
                 DHCP_CLIENT_PORT, DHCP_SERVER_PORT, g_msg, len);
}

static const uint8_t *find_option(const uint8_t *opts, uint16_t opts_len,
                                  uint8_t code, uint8_t *out_len)
{
    uint16_t i = 0u;
    while (i < opts_len) {
        uint8_t c = opts[i++];
        if (c == OPT_END) {
            break;
        }
        if (c == OPT_PAD) {
            continue;
        }
        if (i >= opts_len) {
            break;
        }
        {
            uint8_t l = opts[i++];
            if ((uint16_t)(i + l) > opts_len) {
                break;
            }
            if (c == code) {
                *out_len = l;
                return &opts[i];
            }
            i = (uint16_t)(i + l);
        }
    }
    return 0;
}

void dhcp_init(const uint8_t mac[6])
{
    uint8_t i;
    for (i = 0u; i < 6u; ++i) {
        g_mac[i] = mac[i];
    }
    g_state = ST_INIT;
    g_xid = ((uint32_t)mac[2] << 24) | ((uint32_t)mac[3] << 16) |
            ((uint32_t)mac[4] << 8) | (uint32_t)mac[5];
    g_xid ^= 0x53505731u;
    g_lease_ms = 0u;
    g_t1_ms = 0u;
    g_retries = 0u;
}

void dhcp_start(void)
{
    g_state = ST_SELECTING;
    g_retries = 0u;
    g_next_tx = time_ms();
    copy4(g_ip, g_zero_ip);
    copy4(g_server, g_zero_ip);
    copy4(g_offered, g_zero_ip);
    net_set_ip_internal(g_zero_ip);
    send_discover();
    g_next_tx = time_ms() + 2000u;
}

void dhcp_stop_static(const uint8_t ip[4])
{
    copy4(g_ip, ip);
    g_state = ST_STATIC;
    net_set_ip_internal(g_ip);
}

void dhcp_poll(void)
{
    uint32_t now = time_ms();

    if (g_state == ST_STATIC) {
        return;
    }
    if (g_state == ST_BOUND) {
        if (g_t1_ms != 0u && (now - g_bound_at) >= g_t1_ms) {
            g_state = ST_RENEWING;
            g_retries = 0u;
            g_next_tx = now;
        }
        return;
    }
    if ((int32_t)(now - g_next_tx) < 0) {
        return;
    }

    if (g_state == ST_SELECTING) {
        send_discover();
        if (g_retries < 8u) {
            ++g_retries;
        }
        g_next_tx = now + (2000u << (g_retries > 4u ? 4u : g_retries));
    } else if (g_state == ST_REQUESTING) {
        send_request(0);
        g_next_tx = now + 2000u;
        if (++g_retries > 6u) {
            dhcp_start();
        }
    } else if (g_state == ST_RENEWING) {
        send_request(1);
        g_next_tx = now + 4000u;
        if (++g_retries > 8u) {
            dhcp_start();
        }
    }
}

int dhcp_handle_udp(const uint8_t *udp, uint16_t udp_len, const uint8_t src_ip[4])
{
    const uint8_t *boot;
    const uint8_t *opts;
    uint16_t opts_len;
    uint8_t len;
    const uint8_t *p;
    uint8_t msg_type = 0u;
    uint32_t lease_s = 86400u;
    uint8_t yiaddr[4];
    uint8_t server[4];
    uint16_t dst_port;
    int i;

    (void)src_ip;
    if (udp_len < 8u + 240u) {
        return 0;
    }
    dst_port = ((uint16_t)udp[2] << 8) | udp[3];
    if (dst_port != DHCP_CLIENT_PORT) {
        return 0;
    }
    boot = udp + 8;
    if (boot[0] != DHCP_OP_BOOTREPLY) {
        return 0;
    }
    if (rd32(&boot[4]) != g_xid) {
        return 0;
    }
    for (i = 0; i < 6; ++i) {
        if (boot[28 + i] != g_mac[i]) {
            return 0;
        }
    }
    if (rd32(&boot[236]) != DHCP_MAGIC) {
        return 0;
    }

    copy4(yiaddr, &boot[16]);
    copy4(server, g_zero_ip);
    opts = boot + 240;
    opts_len = (uint16_t)(udp_len - 8u - 240u);

    p = find_option(opts, opts_len, OPT_MSG_TYPE, &len);
    if (p && len == 1u) {
        msg_type = p[0];
    }
    p = find_option(opts, opts_len, OPT_SERVER_ID, &len);
    if (p && len == 4u) {
        copy4(server, p);
    }
    p = find_option(opts, opts_len, OPT_LEASE, &len);
    if (p && len == 4u) {
        lease_s = rd32(p);
        if (lease_s == 0u) {
            lease_s = 86400u;
        }
    }

    if (msg_type == DHCPOFFER && g_state == ST_SELECTING) {
        copy4(g_offered, yiaddr);
        copy4(g_server, server);
        g_state = ST_REQUESTING;
        g_retries = 0u;
        send_request(0);
        g_next_tx = time_ms() + 2000u;
        return 1;
    }
    if (msg_type == DHCPACK &&
        (g_state == ST_REQUESTING || g_state == ST_RENEWING || g_state == ST_SELECTING)) {
        copy4(g_ip, yiaddr);
        if (!ip_is_zero(server)) {
            copy4(g_server, server);
        }
        g_lease_ms = lease_s * 1000u;
        g_t1_ms = g_lease_ms / 2u;
        g_bound_at = time_ms();
        g_state = ST_BOUND;
        net_set_ip_internal(g_ip);
        return 1;
    }
    if (msg_type == DHCPNAK) {
        dhcp_start();
        return 1;
    }
    return 1;
}

int dhcp_bound(void)
{
    return g_state == ST_BOUND || g_state == ST_STATIC || g_state == ST_RENEWING;
}

void dhcp_get_ip(uint8_t ip[4])
{
    copy4(ip, g_ip);
}

void dhcp_get_server(uint8_t ip[4])
{
    copy4(ip, g_server);
}
