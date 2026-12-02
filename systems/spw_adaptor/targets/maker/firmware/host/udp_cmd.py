#!/usr/bin/env python3
"""Send a UDP configuration command to a SpaceWire adapter."""

from __future__ import annotations

import argparse
import socket
import struct
import time

DISC_PORT = 1000
CMD_PORT = 1002


def discover(timeout: float = 2.0) -> list[tuple[str, int]]:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
    sock.bind(("", 0))
    sock.settimeout(0.25)
    sock.sendto(b"SPWQ", ("255.255.255.255", DISC_PORT))
    sock.sendto(b"SPWQ", ("255.255.255.255", DISC_PORT))
    found: list[tuple[str, int]] = []
    deadline = time.time() + timeout
    while time.time() < deadline:
        try:
            data, addr = sock.recvfrom(256)
        except socket.timeout:
            continue
        if len(data) < 22 or data[0:4] != b"SPWA":
            continue
        cmd = struct.unpack("!H", data[18:20])[0]
        entry = (addr[0], cmd)
        if entry not in found:
            found.append(entry)
    return found


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("command", nargs="+", help="e.g. status / peer 192.168.0.10")
    parser.add_argument("--host", help="board IP (otherwise discover)")
    parser.add_argument("--port", type=int, default=CMD_PORT)
    parser.add_argument("--timeout", type=float, default=2.0)
    args = parser.parse_args()

    host = args.host
    port = args.port
    if host is None:
        boards = discover(args.timeout)
        if not boards:
            raise SystemExit("no adapters found; pass --host")
        if len(boards) > 1:
            for ip, p in boards:
                print(f"candidate {ip}:{p}")
            raise SystemExit("multiple adapters; pass --host")
        host, port = boards[0]

    msg = " ".join(args.command).encode("ascii")
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.settimeout(args.timeout)
    sock.sendto(msg, (host, port))
    try:
        data, addr = sock.recvfrom(512)
        print(f"{addr[0]}: {data.decode('ascii', errors='replace').rstrip()}")
    except socket.timeout:
        raise SystemExit("no reply")


if __name__ == "__main__":
    main()
