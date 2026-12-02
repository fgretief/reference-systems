#include "net.h"
#include "mac.h"
#include "board.h"
#include "spw.h"
#include "dsn.h"
#include "dhcp.h"
#include "time.h"
#include "uart.h"
#include "util.h"

#include <stddef.h>

static uint8_t g_mac_addr[6];
static uint8_t g_ip[4];
static uint8_t g_peer_ip[4];
static uint8_t g_peer_mac[6];
static int     g_peer_valid;
static uint8_t g_last_host_ip[4];
static uint8_t g_last_host_mac[6];
static int     g_last_host_valid;
static uint16_t g_ip_id;
static int     g_dhcp_announced;

static uint8_t g_rx[ETH_MTU];
static uint8_t g_tx[ETH_MTU];

static const uint8_t g_bcast_mac[6] = {
    0xFFu, 0xFFu, 0xFFu, 0xFFu, 0xFFu, 0xFFu
};

static void copy_n(uint8_t *d, const uint8_t *s, unsigned n)
{
    unsigned i;
    for (i = 0u; i < n; ++i) {
        d[i] = s[i];
    }
}

static int ip_eq(const uint8_t a[4], const uint8_t b[4])
{
    return a[0] == b[0] && a[1] == b[1] && a[2] == b[2] && a[3] == b[3];
}

static int ip_is_bcast(const uint8_t ip[4])
{
    return ip[0] == 255u && ip[1] == 255u && ip[2] == 255u && ip[3] == 255u;
}

static int ip_is_zero(const uint8_t ip[4])
{
    return ip[0] == 0u && ip[1] == 0u && ip[2] == 0u && ip[3] == 0u;
}

static uint16_t checksum(const uint8_t *data, size_t len)
{
    uint32_t sum = 0u;
    size_t i;

    for (i = 0u; i + 1u < len; i += 2u) {
        sum += ((uint32_t)data[i] << 8) | data[i + 1u];
    }
    if (i < len) {
        sum += (uint32_t)data[i] << 8;
    }
    while (sum >> 16) {
        sum = (sum & 0xFFFFu) + (sum >> 16);
    }
    return (uint16_t)~sum;
}

static void eth_set_header(uint8_t *frame, const uint8_t dst[6], uint16_t ethertype)
{
    int i;
    for (i = 0; i < 6; ++i) {
        frame[i] = dst[i];
        frame[6 + i] = g_mac_addr[i];
    }
    frame[12] = (uint8_t)(ethertype >> 8);
    frame[13] = (uint8_t)ethertype;
}

static void ip_set_header(uint8_t *ip, const uint8_t src[4], uint8_t proto,
                          const uint8_t dst[4], uint16_t payload_len)
{
    uint16_t total = (uint16_t)(20u + payload_len);
    uint16_t csum;
    int i;

    ip[0] = 0x45u;
    ip[1] = 0u;
    ip[2] = (uint8_t)(total >> 8);
    ip[3] = (uint8_t)total;
    ip[4] = (uint8_t)(g_ip_id >> 8);
    ip[5] = (uint8_t)g_ip_id;
    ++g_ip_id;
    ip[6] = 0u;
    ip[7] = 0u;
    ip[8] = 64u;
    ip[9] = proto;
    ip[10] = 0u;
    ip[11] = 0u;
    for (i = 0; i < 4; ++i) {
        ip[12 + i] = src[i];
        ip[16 + i] = dst[i];
    }
    csum = checksum(ip, 20u);
    ip[10] = (uint8_t)(csum >> 8);
    ip[11] = (uint8_t)csum;
}

int net_udp_send(const uint8_t dst_mac[6],
                 const uint8_t src_ip[4],
                 const uint8_t dst_ip[4],
                 uint16_t src_port,
                 uint16_t dst_port,
                 const uint8_t *payload,
                 uint16_t len)
{
    uint8_t *f = g_tx;
    uint8_t *ip;
    uint8_t *udp;
    uint16_t udp_len = (uint16_t)(8u + len);
    uint16_t i;

    if (14u + 20u + udp_len > ETH_MTU) {
        return -1;
    }
    eth_set_header(f, dst_mac, 0x0800u);
    ip = f + 14;
    ip_set_header(ip, src_ip, 17u, dst_ip, udp_len);
    udp = ip + 20;
    udp[0] = (uint8_t)(src_port >> 8);
    udp[1] = (uint8_t)src_port;
    udp[2] = (uint8_t)(dst_port >> 8);
    udp[3] = (uint8_t)dst_port;
    udp[4] = (uint8_t)(udp_len >> 8);
    udp[5] = (uint8_t)udp_len;
    udp[6] = 0u;
    udp[7] = 0u;
    for (i = 0u; i < len; ++i) {
        udp[8u + i] = payload[i];
    }
    return mac_send(f, 14u + 20u + udp_len);
}

void net_set_ip_internal(const uint8_t ip[4])
{
    copy_n(g_ip, ip, 4u);
}

static void arp_reply(const uint8_t *req)
{
    uint8_t *f = g_tx;
    int i;

    if (ip_is_zero(g_ip)) {
        return;
    }
    eth_set_header(f, &req[6], 0x0806u);
    f[14] = 0x00; f[15] = 0x01;
    f[16] = 0x08; f[17] = 0x00;
    f[18] = 0x06; f[19] = 0x04;
    f[20] = 0x00; f[21] = 0x02;
    for (i = 0; i < 6; ++i) {
        f[22 + i] = g_mac_addr[i];
    }
    for (i = 0; i < 4; ++i) {
        f[28 + i] = g_ip[i];
    }
    for (i = 0; i < 6; ++i) {
        f[32 + i] = req[22 + i];
    }
    for (i = 0; i < 4; ++i) {
        f[38 + i] = req[28 + i];
    }
    mac_send(f, 42u);
}

static void arp_request(const uint8_t tip[4])
{
    uint8_t *f = g_tx;
    int i;

    eth_set_header(f, g_bcast_mac, 0x0806u);
    f[14] = 0x00; f[15] = 0x01;
    f[16] = 0x08; f[17] = 0x00;
    f[18] = 0x06; f[19] = 0x04;
    f[20] = 0x00; f[21] = 0x01;
    for (i = 0; i < 6; ++i) {
        f[22 + i] = g_mac_addr[i];
    }
    for (i = 0; i < 4; ++i) {
        f[28 + i] = g_ip[i];
    }
    for (i = 0; i < 6; ++i) {
        f[32 + i] = 0u;
    }
    for (i = 0; i < 4; ++i) {
        f[38 + i] = tip[i];
    }
    mac_send(f, 42u);
}

static void handle_arp(const uint8_t *frame, size_t len)
{
    const uint8_t *p = frame + 14;
    int i;
    uint16_t oper;

    if (len < 42u) {
        return;
    }
    if (p[0] != 0x00u || p[1] != 0x01u || p[2] != 0x08u || p[3] != 0x00u) {
        return;
    }
    oper = ((uint16_t)p[6] << 8) | p[7];

    /* Learn peer MAC from replies/requests. */
    if (g_peer_valid && ip_eq(&p[14], g_peer_ip)) {
        copy_n(g_peer_mac, &p[8], 6u);
    }
    if (g_peer_valid && oper == 2u && ip_eq(&p[14], g_peer_ip)) {
        copy_n(g_peer_mac, &p[8], 6u);
    }

    if (oper != 1u) {
        return;
    }
    if (ip_is_zero(g_ip)) {
        return;
    }
    for (i = 0; i < 4; ++i) {
        if (p[24 + i] != g_ip[i]) {
            return;
        }
    }
    arp_reply(frame);
}

static void handle_icmp(const uint8_t *frame, size_t len)
{
    const uint8_t *ip = frame + 14;
    const uint8_t *icmp;
    uint16_t ihl;
    uint16_t total;
    uint16_t icmp_len;
    uint16_t csum;
    size_t i;

    ihl = (uint16_t)((ip[0] & 0x0Fu) * 4u);
    total = ((uint16_t)ip[2] << 8) | ip[3];
    if (len < 14u + total || ihl < 20u || total < ihl + 8u) {
        return;
    }
    icmp = ip + ihl;
    if (icmp[0] != 8u) {
        return;
    }
    icmp_len = (uint16_t)(total - ihl);

    eth_set_header(g_tx, &frame[6], 0x0800u);
    for (i = 0u; i < total; ++i) {
        g_tx[14u + i] = ip[i];
    }
    for (i = 0u; i < 4u; ++i) {
        g_tx[14u + 12u + i] = g_ip[i];
        g_tx[14u + 16u + i] = ip[12u + i];
    }
    g_tx[14u + 10u] = 0u;
    g_tx[14u + 11u] = 0u;
    csum = checksum(&g_tx[14], 20u);
    g_tx[14u + 10u] = (uint8_t)(csum >> 8);
    g_tx[14u + 11u] = (uint8_t)csum;

    g_tx[14u + ihl] = 0u;
    g_tx[14u + ihl + 1u] = 0u;
    g_tx[14u + ihl + 2u] = 0u;
    g_tx[14u + ihl + 3u] = 0u;
    csum = checksum(&g_tx[14u + ihl], icmp_len);
    g_tx[14u + ihl + 2u] = (uint8_t)(csum >> 8);
    g_tx[14u + ihl + 3u] = (uint8_t)csum;

    mac_send(g_tx, 14u + total);
}

static void remember_host(const uint8_t *frame, const uint8_t *ip)
{
    copy_n(g_last_host_mac, &frame[6], 6u);
    copy_n(g_last_host_ip, &ip[12], 4u);
    g_last_host_valid = 1;
    if (g_peer_valid && ip_eq(g_peer_ip, g_last_host_ip)) {
        copy_n(g_peer_mac, g_last_host_mac, 6u);
    }
}

static void send_udp_to_host(const uint8_t *frame, const uint8_t *ip_hdr,
                             uint16_t src_port, uint16_t dst_port,
                             const uint8_t *payload, uint16_t len)
{
    net_udp_send(&frame[6], g_ip, &ip_hdr[12], src_port, dst_port, payload, len);
}

static void handle_udp_disc(const uint8_t *frame, const uint8_t *ip,
                            const uint8_t *udp, uint16_t payload_len)
{
    const uint8_t *payload = udp + 8;
    uint8_t reply[22];
    uint16_t src_port;
    int i;

    if (payload_len < 4u) {
        return;
    }
    if (payload[0] != 'S' || payload[1] != 'P' ||
        payload[2] != 'W' || payload[3] != 'Q') {
        return;
    }

    reply[0] = 'S';
    reply[1] = 'P';
    reply[2] = 'W';
    reply[3] = 'A';
    for (i = 0; i < 6; ++i) {
        reply[4 + i] = g_mac_addr[i];
    }
    for (i = 0; i < 4; ++i) {
        reply[10 + i] = g_ip[i];
    }
    reply[14] = (uint8_t)(UDP_DISC_PORT >> 8);
    reply[15] = (uint8_t)UDP_DISC_PORT;
    reply[16] = (uint8_t)(UDP_SPW_PORT >> 8);
    reply[17] = (uint8_t)UDP_SPW_PORT;
    reply[18] = (uint8_t)(UDP_CMD_PORT >> 8);
    reply[19] = (uint8_t)UDP_CMD_PORT;
    reply[20] = 0u;
    if (dhcp_bound()) {
        reply[20] |= 0x01u;
    }
    if (mac_link_up()) {
        reply[20] |= 0x02u;
    }
    reply[21] = 0u;

    src_port = ((uint16_t)udp[0] << 8) | udp[1];
    remember_host(frame, ip);
    /* Reply even with 0.0.0.0 so the host can still see the MAC. */
    send_udp_to_host(frame, ip, UDP_DISC_PORT, src_port, reply, sizeof(reply));
}

static void format_ip_dot(const uint8_t ip[4], char *out)
{
    unsigned i;
    unsigned n = 0u;
    for (i = 0u; i < 4u; ++i) {
        unsigned v = ip[i];
        char tmp[3];
        unsigned t = 0u;
        if (v >= 100u) {
            tmp[t++] = (char)('0' + (v / 100u));
            v %= 100u;
            tmp[t++] = (char)('0' + (v / 10u));
            tmp[t++] = (char)('0' + (v % 10u));
        } else if (v >= 10u) {
            tmp[t++] = (char)('0' + (v / 10u));
            tmp[t++] = (char)('0' + (v % 10u));
        } else {
            tmp[t++] = (char)('0' + v);
        }
        {
            unsigned k;
            for (k = 0u; k < t; ++k) {
                out[n++] = tmp[k];
            }
        }
        if (i < 3u) {
            out[n++] = '.';
        }
    }
    out[n] = '\0';
}

static unsigned append(char *dst, unsigned n, unsigned max, const char *s)
{
    while (*s != '\0' && n + 1u < max) {
        dst[n++] = *s++;
    }
    dst[n] = '\0';
    return n;
}

static void handle_udp_cmd(const uint8_t *frame, const uint8_t *ip,
                           const uint8_t *udp, uint16_t payload_len)
{
    char cmd[96];
    char resp[160];
    uint16_t src_port;
    unsigned n = 0u;
    unsigned i;
    const char *args;

    if (payload_len == 0u || payload_len >= sizeof(cmd)) {
        return;
    }
    for (i = 0u; i < payload_len; ++i) {
        char c = (char)udp[8u + i];
        if (c == '\r' || c == '\n' || c == '\0') {
            break;
        }
        cmd[n++] = c;
    }
    cmd[n] = '\0';

    src_port = ((uint16_t)udp[0] << 8) | udp[1];
    remember_host(frame, ip);
    resp[0] = '\0';
    n = 0u;

    if (cmd[0] == 's' && cmd[1] == 't' && cmd[2] == 'a' &&
        cmd[3] == 't' && cmd[4] == 'u' && cmd[5] == 's' && cmd[6] == '\0') {
        char ipstr[16];
        char macstr[18];
        char hex[3];
        n = append(resp, n, sizeof(resp), "OK mac=");
        for (i = 0u; i < 6u; ++i) {
            format_hex2(g_mac_addr[i], hex);
            macstr[i * 3u] = hex[0];
            macstr[i * 3u + 1u] = hex[1];
            macstr[i * 3u + 2u] = (i < 5u) ? ':' : '\0';
        }
        n = append(resp, n, sizeof(resp), macstr);
        n = append(resp, n, sizeof(resp), " ip=");
        format_ip_dot(g_ip, ipstr);
        n = append(resp, n, sizeof(resp), ipstr);
        n = append(resp, n, sizeof(resp), " peer=");
        if (g_peer_valid) {
            format_ip_dot(g_peer_ip, ipstr);
            n = append(resp, n, sizeof(resp), ipstr);
        } else {
            n = append(resp, n, sizeof(resp), "-");
        }
        n = append(resp, n, sizeof(resp), " dhcp=");
        n = append(resp, n, sizeof(resp), dhcp_bound() ? "bound" : "busy");
        n = append(resp, n, sizeof(resp), " link=");
        n = append(resp, n, sizeof(resp), mac_link_up() ? "up" : "down");
        n = append(resp, n, sizeof(resp), " leds=");
        format_hex2(spw_get_leds(), hex);
        n = append(resp, n, sizeof(resp), hex);
        n = append(resp, n, sizeof(resp), "\n");
    } else if (cmd[0] == 'p' && cmd[1] == 'e' && cmd[2] == 'e' &&
               cmd[3] == 'r' && cmd[4] == ' ') {
        uint8_t pip[4];
        args = cmd + 5;
        if (parse_ipv4(args, pip) != 0) {
            n = append(resp, n, sizeof(resp), "ERR\n");
        } else {
            net_set_peer(pip);
            n = append(resp, n, sizeof(resp), "OK\n");
        }
    } else if (cmd[0] == 'l' && cmd[1] == 'e' && cmd[2] == 'd' && cmd[3] == ' ') {
        const char *end;
        uint32_t mask = parse_hex(cmd + 4, &end);
        if (end == cmd + 4) {
            n = append(resp, n, sizeof(resp), "ERR\n");
        } else {
            spw_set_leds((uint8_t)mask);
            n = append(resp, n, sizeof(resp), "OK\n");
        }
    } else if (cmd[0] == 'i' && cmd[1] == 'p' && cmd[2] == ' ') {
        uint8_t nip[4];
        if (parse_ipv4(cmd + 3, nip) != 0) {
            n = append(resp, n, sizeof(resp), "ERR\n");
        } else {
            net_set_ip(nip);
            n = append(resp, n, sizeof(resp), "OK\n");
        }
    } else if (cmd[0] == 'd' && cmd[1] == 'h' && cmd[2] == 'c' &&
               cmd[3] == 'p' && cmd[4] == '\0') {
        net_dhcp_renew();
        n = append(resp, n, sizeof(resp), "OK\n");
    } else if (cmd[0] == 'm' && cmd[1] == 'a' && cmd[2] == 'c' && cmd[3] == '\0') {
        char hex[3];
        n = append(resp, n, sizeof(resp), "OK ");
        for (i = 0u; i < 6u; ++i) {
            format_hex2(g_mac_addr[i], hex);
            n = append(resp, n, sizeof(resp), hex);
            if (i < 5u) {
                n = append(resp, n, sizeof(resp), ":");
            }
        }
        n = append(resp, n, sizeof(resp), "\n");
    } else {
        n = append(resp, n, sizeof(resp), "ERR\n");
    }

    if (!ip_is_zero(g_ip)) {
        send_udp_to_host(frame, ip, UDP_CMD_PORT, src_port,
                         (const uint8_t *)resp, (uint16_t)n);
    }
}

static void handle_udp_spw(const uint8_t *frame, const uint8_t *ip,
                           const uint8_t *udp, uint16_t payload_len)
{
    const uint8_t *payload = udp + 8;
    int eep;

    if (payload_len < 4u) {
        return;
    }
    if (payload[0] != 'S' || payload[1] != 'P' || payload[2] != 'W') {
        return;
    }
    remember_host(frame, ip);
    eep = (payload[3] == '1') ? 1 : 0;
    if (payload_len - 4u > SPW_PKT_MAX) {
        return;
    }
    spw_send_bytes(payload + 4, (size_t)(payload_len - 4u), eep);
}

static void handle_udp(const uint8_t *frame, size_t len)
{
    const uint8_t *ip = frame + 14;
    uint16_t ihl = (uint16_t)((ip[0] & 0x0Fu) * 4u);
    const uint8_t *udp;
    uint16_t udp_len;
    uint16_t dst_port;
    uint16_t payload_len;

    if (len < 14u + ihl + 8u) {
        return;
    }
    udp = ip + ihl;
    udp_len = ((uint16_t)udp[4] << 8) | udp[5];
    if (udp_len < 8u || 14u + ihl + udp_len > len) {
        return;
    }
    dst_port = ((uint16_t)udp[2] << 8) | udp[3];
    payload_len = (uint16_t)(udp_len - 8u);

    if (dst_port == 68u) {
        dhcp_handle_udp(udp, udp_len, &ip[12]);
        return;
    }
    if (dst_port == UDP_DISC_PORT) {
        handle_udp_disc(frame, ip, udp, payload_len);
        return;
    }
    if (dst_port == UDP_CMD_PORT) {
        handle_udp_cmd(frame, ip, udp, payload_len);
        return;
    }
    if (dst_port == UDP_SPW_PORT) {
        handle_udp_spw(frame, ip, udp, payload_len);
    }
}

static void handle_ipv4(const uint8_t *frame, size_t len)
{
    const uint8_t *ip = frame + 14;
    uint16_t ihl;
    int for_us = 0;

    if (len < 34u) {
        return;
    }
    ihl = (uint16_t)((ip[0] & 0x0Fu) * 4u);
    if (ip_is_bcast(&ip[16]) || ip_is_zero(&ip[16])) {
        for_us = 1;
    } else if (!ip_is_zero(g_ip) && ip_eq(&ip[16], g_ip)) {
        for_us = 1;
    }
    /* Accept DHCP replies before we have an address. */
    if (!for_us && ip[9] == 17u) {
        const uint8_t *udp = ip + ihl;
        uint16_t dst_port;
        if (len >= 14u + ihl + 8u) {
            dst_port = ((uint16_t)udp[2] << 8) | udp[3];
            if (dst_port == 68u) {
                for_us = 1;
            }
        }
    }
    if (!for_us) {
        return;
    }
    if (ip[9] == 1u) {
        if (!ip_is_zero(g_ip)) {
            handle_icmp(frame, len);
        }
    } else if (ip[9] == 17u) {
        handle_udp(frame, len);
    }
}

static void print_boot_net(void)
{
    char hex[3];
    int i;

    uart_write("MAC ");
    for (i = 0; i < 6; ++i) {
        format_hex2(g_mac_addr[i], hex);
        uart_write(hex);
        if (i < 5) {
            uart_putc(':');
        }
    }
    uart_write("\n");
}

void net_init(void)
{
    g_peer_valid = 0;
    g_last_host_valid = 0;
    g_ip_id = 1u;
    g_dhcp_announced = 0;
    g_ip[0] = g_ip[1] = g_ip[2] = g_ip[3] = 0u;

    dsn_mac(g_mac_addr);
    print_boot_net();
    mac_init(g_mac_addr);
    dhcp_init(g_mac_addr);
    dhcp_start();
}

void net_set_ip(const uint8_t ip[4])
{
    dhcp_stop_static(ip);
    g_dhcp_announced = 0;
}

void net_get_ip(uint8_t ip[4])
{
    copy_n(ip, g_ip, 4u);
}

void net_get_mac(uint8_t mac[6])
{
    copy_n(mac, g_mac_addr, 6u);
}

void net_set_peer(const uint8_t ip[4])
{
    unsigned i;
    copy_n(g_peer_ip, ip, 4u);
    g_peer_valid = 1;
    for (i = 0u; i < 6u; ++i) {
        g_peer_mac[i] = 0u;
    }
    if (g_last_host_valid && ip_eq(g_peer_ip, g_last_host_ip)) {
        copy_n(g_peer_mac, g_last_host_mac, 6u);
    } else if (!ip_is_zero(g_ip)) {
        arp_request(g_peer_ip);
    }
}

void net_get_peer(uint8_t ip[4])
{
    if (g_peer_valid) {
        copy_n(ip, g_peer_ip, 4u);
    } else {
        ip[0] = ip[1] = ip[2] = ip[3] = 0u;
    }
}

int net_peer_set(void)
{
    return g_peer_valid;
}

int net_dhcp_ok(void)
{
    return dhcp_bound();
}

void net_dhcp_renew(void)
{
    g_dhcp_announced = 0;
    dhcp_start();
}

void net_forward_spw(const spw_packet_t *pkt)
{
    uint16_t payload_len;
    uint8_t pl[4u + SPW_PKT_MAX];
    const uint8_t *dst_mac;
    const uint8_t *dst_ip;
    size_t i;

    if (pkt->overflow || pkt->len > SPW_PKT_MAX || ip_is_zero(g_ip)) {
        return;
    }
    if (g_peer_valid) {
        dst_ip = g_peer_ip;
        dst_mac = g_peer_mac;
        /* If peer MAC unknown, fall back to last host once. */
        if (g_peer_mac[0] == 0u && g_peer_mac[1] == 0u &&
            g_peer_mac[2] == 0u && g_peer_mac[3] == 0u &&
            g_peer_mac[4] == 0u && g_peer_mac[5] == 0u) {
            if (!g_last_host_valid) {
                arp_request(g_peer_ip);
                return;
            }
            dst_mac = g_last_host_mac;
        }
    } else if (g_last_host_valid) {
        dst_ip = g_last_host_ip;
        dst_mac = g_last_host_mac;
    } else {
        return;
    }

    pl[0] = 'S';
    pl[1] = 'P';
    pl[2] = 'W';
    pl[3] = pkt->eep ? '1' : '0';
    for (i = 0u; i < pkt->len; ++i) {
        pl[4u + i] = pkt->data[i];
    }
    payload_len = (uint16_t)(4u + pkt->len);
    net_udp_send(dst_mac, g_ip, dst_ip, UDP_SPW_PORT, UDP_SPW_PORT, pl, payload_len);
}

void net_poll(void)
{
    size_t len = 0u;
    uint16_t ethertype;
    char ipstr[16];

    time_poll();
    dhcp_poll();

    if (dhcp_bound() && !g_dhcp_announced && !ip_is_zero(g_ip)) {
        format_ip_dot(g_ip, ipstr);
        uart_write("IP ");
        uart_write(ipstr);
        uart_write(" (DHCP)\n");
        g_dhcp_announced = 1;
    }

    if (!mac_recv(g_rx, sizeof(g_rx), &len)) {
        return;
    }
    if (len < 14u) {
        return;
    }
    ethertype = ((uint16_t)g_rx[12] << 8) | g_rx[13];
    if (ethertype == 0x0806u) {
        handle_arp(g_rx, len);
    } else if (ethertype == 0x0800u) {
        handle_ipv4(g_rx, len);
    }
}
