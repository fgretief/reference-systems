# Maker board firmware

Bare-metal Cortex-M3 software for `spw_adapter_top`.

## Networking

- Persistent MAC derived from the SmartFusion2 device serial number (locally administered).
- DHCP client for automatic IPv4 (hostname `spw-<mac3bytes>`).
- Serial remains for debug; configuration is also available over UDP.

| UDP port | Role |
| --- | --- |
| 1000 | Discovery |
| 1001 | SpaceWire payload |
| 1002 | Command / status |

### Discovery

Broadcast a 4-byte query to `255.255.255.255:1000`:

```text
SPWQ
```

Board replies to the sender:

| Offset | Size | Field |
| --- | --- | --- |
| 0 | 4 | `SPWA` |
| 4 | 6 | MAC |
| 10 | 4 | IPv4 (0.0.0.0 until DHCP binds) |
| 14 | 2 | discovery port (BE) |
| 16 | 2 | SpaceWire port (BE) |
| 18 | 2 | command port (BE) |
| 20 | 1 | flags: bit0=DHCP bound, bit1=link up |
| 21 | 1 | reserved |

Host helper: `../firmware/host/discover.py`.

### UDP commands (port 1002)

ASCII request, ASCII response ending in `\n`:

| Command | Action |
| --- | --- |
| `status` | MAC, IP, peer, DHCP, link, LEDs |
| `mac` | Print MAC |
| `peer a.b.c.d` | Set SpaceWire UDP peer |
| `led <hex>` | Set LED mask |
| `ip a.b.c.d` | Force static IP (stops DHCP) |
| `dhcp` | Restart DHCP |

Host helper: `../firmware/host/udp_cmd.py`.

### SpaceWire over UDP (port 1001)

Payload layout:

- bytes 0..2: `S` `P` `W`
- byte 3: `0` = EOP, `1` = EEP
- remaining bytes: packet data, at most 1400

## Serial console

MMUART_0 at 115200 8N1 on the FT4232 USB UART. The console echoes typed
characters and prints a `>` prompt. Boot prints the MAC, `[COM1]`,
`type help`, and later `IP a.b.c.d (DHCP)` once DHCP binds. `help` or `?`
lists the commands.

| Command | Action |
| --- | --- |
| `help`, `?` | List commands |
| `r <hex>` | Read a 32-bit word |
| `w <hex> <hex>` | Write a 32-bit word |
| `led <hex>` | Set LED mask (bit 0 = LED0, 1 = on) |
| `recv` | Hex-dump one SpaceWire packet |
| `send <text>` | Send a short SpaceWire packet |
| `ip [a.b.c.d]` | Show or set IPv4 (set forces static) |
| `peer [a.b.c.d]` | Show or set UDP peer |
| `mac` | Print MAC |
| `status` | Print MAC / IP / peer / DHCP |
| `dhcp` | Restart DHCP |

### SpaceWire registers

The CPU window is `0x30000000`. There is no separate loopback command.
`r` and `w` talk to the OpenWire management block, which starts at
`0x30000100`. `w` replaces the whole register.

| Console address | Register | Contents |
| --- | --- | --- |
| `30000000` | Fabric status | Bit 0 transmit ready, bit 1 receive valid, bit 2 end of packet, bit 3 error end of packet, bit 4 transmit dropped |
| `30000010` | LEDs | Bits 7:0, 1 means on. Bit 0 is the 1 Hz heartbeat |
| `30000100` | ID | `4F575201` when the management block is answering |
| `30000110` | Port control | Bit 6 loopback. Bits 5:2 are receiver, driver, auto start, link start |
| `30000118` | Port status | Bits 2:0 link state. Bits 10:8 cause of the last recovery |
| `30000120` | FIFO levels | Bits 15:0 transmit fill, bits 31:16 receive fill |
| `30000124` | Error flags | Bit 0 disconnect, bit 1 parity, bit 2 escape, bit 3 credit. Write 1 to clear a bit |
| `30000128` | Error counts | One byte each, from bits 7:0: disconnect, parity, escape, credit. A read clears the counter |
| `3000012C` | Link counts | Bits 15:0 entries into Run, bits 31:16 recoveries. A read clears the counter |
| `30000130` | Events | Bit 0 link up, bit 1 link down. Write 1 to clear a bit |

Link state in `30000118` is 0 ErrorReset, 1 ErrorWait, 2 Ready, 3 Started,
4 Connecting, 5 Run. A value whose low digit is 5, such as `00000015`, means
Run. The last-recovery cause in bits 10:8 is 0 none, 1 link disabled,
2 disconnect, 3 parity, 4 escape, 5 credit.

Port control comes out of reset as `3C`: link start, auto start, driver, and
receiver enabled, loopback off. Turn loopback on with bit 6 set, and off by
writing `3C` again. Do not write `0`; that disables the link.

```text
r 30000110
w 30000110 7C
w 30000110 3C
```

`r 30000110` should echo the value just written. Bit 6 is 1 while loopback is on.

## Build

Needs `arm-none-eabi-gcc` and `make`. From `../firmware`:

```text
make
```

The MSS eNVM client `SwProgram` loads the generated `.hex` at `0x00000000`
(see `../tcl/components/ENVM.cfg` and `PROGRAMMING.md`).

## Loopback test

With fabric and firmware programmed, follow `VERIFY.md`.

Clocks assume the MSS runs at 50 MHz (`MCCC_CLK_BASE`).
