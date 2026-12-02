#!/usr/bin/env python3
"""Broadcast SpaceWire-adapter discovery and print replies."""

from __future__ import annotations

import argparse
import socket
import struct
import time

DISC_PORT = 1000


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--timeout", type=float, default=2.0)
    parser.add_argument("--repeat", type=int, default=2)
    args = parser.parse_args()

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
    sock.bind(("", 0))
    sock.settimeout(0.25)

    deadline = time.time() + args.timeout
    seen: set[bytes] = set()
    for _ in range(args.repeat):
        sock.sendto(b"SPWQ", ("255.255.255.255", DISC_PORT))

    while time.time() < deadline:
        try:
            data, addr = sock.recvfrom(256)
        except socket.timeout:
            continue
        if len(data) < 22 or data[0:4] != b"SPWA":
            continue
        if data in seen:
            continue
        seen.add(data)
        mac = data[4:10]
        ip = ".".join(str(b) for b in data[10:14])
        disc, spw, cmd = struct.unpack("!HHH", data[14:20])
        flags = data[20]
        mac_s = ":".join(f"{b:02x}" for b in mac)
        print(
            f"{addr[0]} mac={mac_s} ip={ip} "
            f"disc={disc} spw={spw} cmd={cmd} "
            f"dhcp={'yes' if flags & 1 else 'no'} "
            f"link={'up' if flags & 2 else 'down'}"
        )

    if not seen:
        print("no adapters found")


if __name__ == "__main__":
    main()
