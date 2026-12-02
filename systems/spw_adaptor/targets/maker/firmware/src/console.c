#include "console.h"
#include "uart.h"
#include "util.h"
#include "spw.h"
#include "net.h"
#include "mac.h"
#include "board.h"

#include <stddef.h>

#define LINE_MAX 128

static char g_line[LINE_MAX];
static unsigned g_len;
static spw_packet_t g_last_pkt;
static int g_have_pkt;

void console_note_packet(const spw_packet_t *pkt)
{
    g_last_pkt = *pkt;
    g_have_pkt = 1;
}

static void skip_ws(const char **p)
{
    while (**p == ' ' || **p == '\t') {
        ++(*p);
    }
}

static int starts_with(const char *s, const char *prefix)
{
    while (*prefix != '\0') {
        if (*s++ != *prefix++) {
            return 0;
        }
    }
    return 1;
}

static void dump_packet(const spw_packet_t *pkt)
{
    uint16_t i;
    char hex[3];

    for (i = 0u; i < pkt->len; ++i) {
        format_hex2(pkt->data[i], hex);
        uart_write(hex);
        uart_putc(' ');
    }
    uart_write(pkt->eep ? "EEP\n" : "EOP\n");
    if (pkt->overflow) {
        uart_write("OVF\n");
    }
}

static void cmd_r(const char *args)
{
    const char *end;
    uint32_t addr;
    uint32_t val;
    char hex[9];

    skip_ws(&args);
    addr = parse_hex(args, &end);
    if (end == args) {
        uart_write("ERR\n");
        return;
    }
    val = *(volatile uint32_t *)addr;
    format_hex8(val, hex);
    uart_write(hex);
    uart_write("\n");
}

static void cmd_w(const char *args)
{
    const char *end;
    uint32_t addr;
    uint32_t data;

    skip_ws(&args);
    addr = parse_hex(args, &end);
    if (end == args) {
        uart_write("ERR\n");
        return;
    }
    args = end;
    skip_ws(&args);
    data = parse_hex(args, &end);
    if (end == args) {
        uart_write("ERR\n");
        return;
    }
    *(volatile uint32_t *)addr = data;
    uart_write("OK\n");
}

static void cmd_led(const char *args)
{
    const char *end;
    uint32_t mask;

    skip_ws(&args);
    mask = parse_hex(args, &end);
    if (end == args) {
        uart_write("ERR\n");
        return;
    }
    spw_set_leds((uint8_t)mask);
    uart_write("OK\n");
}

static void cmd_recv(void)
{
    if (g_have_pkt) {
        dump_packet(&g_last_pkt);
        g_have_pkt = 0;
        return;
    }
    uart_write("NONE\n");
}

static void cmd_send(const char *args)
{
    size_t n = 0u;

    skip_ws(&args);
    while (args[n] != '\0' && args[n] != '\r' && args[n] != '\n') {
        ++n;
    }
    if (n == 0u || n > SPW_PKT_MAX) {
        uart_write("ERR\n");
        return;
    }
    spw_send_bytes((const uint8_t *)args, n, 0);
    uart_write("OK\n");
}

static void print_ipv4(const uint8_t ip[4])
{
    char tmp[4];
    unsigned i;
    for (i = 0u; i < 4u; ++i) {
        unsigned v = ip[i];
        unsigned n = 0u;
        if (v >= 100u) {
            tmp[n++] = (char)('0' + (v / 100u));
            v %= 100u;
            tmp[n++] = (char)('0' + (v / 10u));
            tmp[n++] = (char)('0' + (v % 10u));
        } else if (v >= 10u) {
            tmp[n++] = (char)('0' + (v / 10u));
            tmp[n++] = (char)('0' + (v % 10u));
        } else {
            tmp[n++] = (char)('0' + v);
        }
        uart_write_n(tmp, n);
        if (i < 3u) {
            uart_putc('.');
        }
    }
}

static void cmd_ip(const char *args)
{
    uint8_t ip[4];

    skip_ws(&args);
    if (*args == '\0') {
        net_get_ip(ip);
        print_ipv4(ip);
        uart_write("\n");
        return;
    }
    if (parse_ipv4(args, ip) != 0) {
        uart_write("ERR\n");
        return;
    }
    net_set_ip(ip);
    uart_write("OK\n");
}

static void cmd_peer(const char *args)
{
    uint8_t ip[4];

    skip_ws(&args);
    if (*args == '\0') {
        if (!net_peer_set()) {
            uart_write("-\n");
            return;
        }
        net_get_peer(ip);
        print_ipv4(ip);
        uart_write("\n");
        return;
    }
    if (parse_ipv4(args, ip) != 0) {
        uart_write("ERR\n");
        return;
    }
    net_set_peer(ip);
    uart_write("OK\n");
}

static void cmd_mac(void)
{
    uint8_t mac[6];
    char hex[3];
    int i;

    net_get_mac(mac);
    for (i = 0; i < 6; ++i) {
        format_hex2(mac[i], hex);
        uart_write(hex);
        if (i < 5) {
            uart_putc(':');
        }
    }
    uart_write("\n");
}

static void cmd_status(void)
{
    uint8_t ip[4];

    uart_write("MAC ");
    cmd_mac();
    uart_write("IP ");
    net_get_ip(ip);
    print_ipv4(ip);
    uart_write(net_dhcp_ok() ? " DHCP=bound" : " DHCP=busy");
    uart_write(mac_link_up() ? " link=up" : " link=down");
    uart_write("\npeer ");
    if (net_peer_set()) {
        net_get_peer(ip);
        print_ipv4(ip);
    } else {
        uart_write("-");
    }
    uart_write("\n");
}

static void cmd_help(void)
{
    uart_write(
        "help              this list\n"
        "status            MAC, IP, peer, DHCP, link\n"
        "mac               print the MAC address\n"
        "ip [a.b.c.d]      show IP, or set a static address\n"
        "dhcp              restart DHCP\n"
        "peer [a.b.c.d]    show or set the UDP peer\n"
        "send <text>       send a SpaceWire packet\n"
        "recv              show one received packet\n"
        "led <hex>         LED mask, bit 0 is LED0\n"
        "r <hex>           read a 32-bit word\n"
        "w <hex> <hex>     write a 32-bit word\n");
}

static void handle_line(char *line)
{
    if ((line[0] == 'h' && line[1] == 'e' && line[2] == 'l' && line[3] == 'p' &&
         line[4] == '\0') ||
        (line[0] == '?' && line[1] == '\0')) {
        cmd_help();
    } else if (starts_with(line, "r ")) {
        cmd_r(line + 2);
    } else if (starts_with(line, "w ")) {
        cmd_w(line + 2);
    } else if (starts_with(line, "led ")) {
        cmd_led(line + 4);
    } else if (starts_with(line, "recv") && (line[4] == '\0' || line[4] == ' ')) {
        cmd_recv();
    } else if (starts_with(line, "send ")) {
        cmd_send(line + 5);
    } else if (starts_with(line, "ip") && (line[2] == '\0' || line[2] == ' ')) {
        cmd_ip(line + 2);
    } else if (starts_with(line, "peer") && (line[4] == '\0' || line[4] == ' ')) {
        cmd_peer(line + 4);
    } else if (starts_with(line, "mac") && line[3] == '\0') {
        cmd_mac();
    } else if (starts_with(line, "status") && line[6] == '\0') {
        cmd_status();
    } else if (starts_with(line, "dhcp") && line[4] == '\0') {
        net_dhcp_renew();
        uart_write("OK\n");
    } else if (line[0] == '\0') {
    } else {
        uart_write("ERR (type help)\n");
    }
}

void console_init(void)
{
    g_len = 0u;
    g_have_pkt = 0;
    uart_write("[COM1]\n");
    uart_write("type help\n");
    uart_write("> ");
}

void console_poll(void)
{
    static int skip_lf;
    int c = uart_getc_nb();

    if (c < 0) {
        return;
    }
    /* A CR LF pair is one keypress. Swallow the LF that follows CR. */
    if (c == '\n' && skip_lf) {
        skip_lf = 0;
        return;
    }
    skip_lf = 0;
    if (c == '\r' || c == '\n') {
        uart_putc('\n');
        if (c == '\r') {
            skip_lf = 1;
        }
        g_line[g_len] = '\0';
        handle_line(g_line);
        g_len = 0u;
        uart_write("> ");
        return;
    }
    if (c == 0x08 || c == 0x7F) {
        if (g_len > 0u) {
            --g_len;
            uart_write("\b \b");
        }
        return;
    }
    if (c < 0x20 || c > 0x7E) {
        return;
    }
    if (g_len + 1u < LINE_MAX) {
        g_line[g_len++] = (char)c;
        uart_putc((char)c);
    }
}
