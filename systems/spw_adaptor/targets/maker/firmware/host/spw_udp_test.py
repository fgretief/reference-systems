#!/usr/bin/env python3
"""Send and receive one SpaceWire-over-UDP datagram to the Maker board."""

from __future__ import annotations

import argparse
import socket
import struct
import time

DISC_PORT = 1000
SPW_PORT = 1001


def encode(payload: bytes, eep: bool = False) -> bytes:
    return b"SPW" + (b"1" if eep else b"0") + payload


def decode(datagram: bytes) -> tuple[bytes, bool]:
    if len(datagram) < 4 or datagram[0:3] != b"SPW":
        raise ValueError("bad header")
    return datagram[4:], datagram[3:4] == b"1"


def discover(timeout: float = 2.0) -> list[tuple[str, int]]:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
    sock.bind(("", 0))
    sock.settimeout(0.25)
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
        spw = struct.unpack("!H", data[16:18])[0]
        entry = (addr[0], spw)
        if entry not in found:
            found.append(entry)
    return found


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--host", default=None)
    parser.add_argument("--payload", default="hello")
    parser.add_argument("--timeout", type=float, default=2.0)
    args = parser.parse_args()

    host = args.host
    port = SPW_PORT
    if host is None:
        boards = discover(args.timeout)
        if not boards:
            raise SystemExit("no adapters found; pass --host")
        host, port = boards[0]
        print(f"using {host}:{port}")

    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    sock.bind(("", 0))
    sock.settimeout(args.timeout)
    msg = encode(args.payload.encode("ascii"))
    sock.sendto(msg, (host, port))
    try:
        data, addr = sock.recvfrom(2048)
        body, eep = decode(data)
        print(f"from {addr}: {body!r} {'EEP' if eep else 'EOP'}")
    except socket.timeout:
        print("no reply (loopback needs a SpaceWire echo or a peer)")


if __name__ == "__main__":
    main()
