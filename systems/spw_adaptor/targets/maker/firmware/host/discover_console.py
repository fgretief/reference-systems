#!/usr/bin/env python3
"""Probe FTDI COM ports and print which one speaks the SpW adapter console."""

from __future__ import annotations

import argparse
import sys

from board_console import candidate_ports, open_console
from serial.tools import list_ports


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", help="only try this port")
    args = parser.parse_args()

    print("Visible ports:")
    for info in list_ports.comports():
        print(f"  {info.device:8} {info.description}  [{info.hwid}]")

    print("\nProbe candidates:", ", ".join(candidate_ports()) or "(none)")
    try:
        cons = open_console(port=args.port)
    except Exception as exc:  # noqa: BLE001
        print(f"\nNo console found: {exc}")
        return 1

    print(f"\nConsole is on {cons.ser.port}")
    print(cons.send_line("status", wait_s=0.5).rstrip())
    cons.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
