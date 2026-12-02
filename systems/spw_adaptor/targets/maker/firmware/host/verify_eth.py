#!/usr/bin/env python3
"""Discovery and UDP status, sent from the NIC on the board's subnet.

Unbound broadcasts leave this PC on the wrong adapter. This script binds each
non-link-local IPv4 address, broadcasts SPWQ, then asks the board that answers
for status on UDP port 1002.
"""

from __future__ import annotations

import socket
import subprocess
import sys
import time

DISC_PORT = 1000
CMD_PORT = 1002


def local_ipv4() -> list[str]:
    out = subprocess.check_output(
        [
            "powershell",
            "-NoProfile",
            "-Command",
            "Get-NetIPAddress -AddressFamily IPv4 | ForEach-Object { $_.IPAddress }",
        ],
        text=True,
    )
    addrs: list[str] = []
    for line in out.splitlines():
        ip = line.strip()
        if not ip or ip.startswith("127.") or ip.startswith("169.254."):
            continue
        if ip not in addrs:
            addrs.append(ip)
    return addrs


def discover_from(local_ip: str, timeout: float) -> tuple[str, bytes] | None:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
        sock.bind((local_ip, 0))
        sock.settimeout(0.4)
        sock.sendto(b"SPWQ", ("255.255.255.255", DISC_PORT))
        sock.sendto(b"SPWQ", ("255.255.255.255", DISC_PORT))
        deadline = time.time() + timeout
        while time.time() < deadline:
            try:
                data, addr = sock.recvfrom(256)
            except socket.timeout:
                continue
            if len(data) >= 22 and data[0:4] == b"SPWA":
                return addr[0], data
    except OSError as exc:
        print(f"{local_ip}: {exc}")
    finally:
        sock.close()
    return None


def status_from(local_ip: str, board_ip: str, timeout: float) -> str | None:
    # The first datagram can go out before ARP finishes. Send it again.
    for attempt in (1, 2):
        sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        try:
            sock.bind((local_ip, 0))
            sock.settimeout(timeout)
            sock.sendto(b"status", (board_ip, CMD_PORT))
            data, addr = sock.recvfrom(512)
            text = data.decode("ascii", errors="replace")
            print(f"status {addr[0]}: {text.rstrip()}")
            return text
        except (OSError, socket.timeout) as exc:
            print(f"status via {local_ip} attempt {attempt}: {exc}")
        finally:
            sock.close()
    return None


def main() -> int:
    found = None
    via = None
    for ip in local_ipv4():
        hit = discover_from(ip, timeout=2.5)
        if hit is None:
            print(f"{ip}: no discovery reply")
            continue
        board_ip, data = hit
        mac = ":".join(f"{b:02x}" for b in data[4:10])
        reported = ".".join(str(b) for b in data[10:14])
        flags = data[20]
        print(
            f"discovery via {ip} from {board_ip} mac={mac} ip={reported} "
            f"dhcp={'yes' if flags & 1 else 'no'} link={'up' if flags & 2 else 'down'}"
        )
        found = board_ip
        via = ip
        break

    if found is None or via is None:
        print("FAIL: no SPWA")
        return 1

    text = status_from(via, found, timeout=2.0)
    if text is None or not text.startswith("OK"):
        print("FAIL: no UDP status")
        return 1
    print("PASS: discovery and UDP status")
    return 0


if __name__ == "__main__":
    sys.exit(main())
