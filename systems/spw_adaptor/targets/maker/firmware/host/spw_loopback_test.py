#!/usr/bin/env python3
"""SpaceWire internal-loopback campaign over the serial console.

Prerequisites (manual via Libero / FlashPro GUI):
  1. Export and program the FPGA bitstream for spw_adapter_top.
  2. Program targets/maker/firmware/build/spw_adaptor.hex into eNVM.
  3. Leave FlashPro5 on COM16 free; this script uses the FT4232 UART.

Checks:
  (1) OpenWire reaches Run with port loopback enabled
  (2) send/recv round-trip of a short packet
  (3) MIB error counters stay clear; link is still Run after the transfer
"""

from __future__ import annotations

import argparse
import sys
import time

from board_console import (
    LINK_STATE_NAMES,
    LINK_STATE_RUN,
    MIB_ERROR_COUNTS,
    MIB_EVENTS,
    MIB_FIFO_LEVELS,
    MIB_ID,
    MIB_LINK_COUNTS,
    MIB_PORT_CTRL,
    MIB_PORT_STATUS,
    OWR_ID_EXPECT,
    PORT_CTRL_LOOPBACK,
    REG_STATUS,
    BoardConsole,
    open_console,
)


def field(value: int, shift: int, mask: int) -> int:
    return (value >> shift) & mask


def step(title: str) -> None:
    print(f"\n== {title}")


def fail(msg: str) -> None:
    raise AssertionError(msg)


def wait_run(cons: BoardConsole, timeout_s: float = 3.0) -> int:
    deadline = time.time() + timeout_s
    last = -1
    while time.time() < deadline:
        status = cons.read32(MIB_PORT_STATUS)
        last = field(status, 0, 0x7)
        name = LINK_STATE_NAMES.get(last, f"?{last}")
        print(f"  PORT_STATUS=0x{status:08x} link={name}")
        if last == LINK_STATE_RUN:
            return status
        time.sleep(0.1)
    fail(f"link did not reach Run within {timeout_s}s (last={last})")
    raise AssertionError("unreachable")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--port", help="serial port (default: auto-detect)")
    parser.add_argument("--payload", default="loopback-ping")
    parser.add_argument("--timeout", type=float, default=3.0)
    args = parser.parse_args()

    step("Open serial console")
    cons = open_console(port=args.port)
    print(f"  using {cons.ser.port}")
    print(cons.send_line("status", wait_s=0.4).rstrip() or "(no status text)")

    step("Identify OpenWire MIB")
    owr_id = cons.read32(MIB_ID)
    print(f"  OWR_ID=0x{owr_id:08x}")
    if owr_id != OWR_ID_EXPECT:
        fail(f"expected OWR_ID 0x{OWR_ID_EXPECT:08x}, got 0x{owr_id:08x}")

    step("(1) Enable port loopback and wait for Run")
    # RC counters: read once to clear, then enable loopback.
    before_link = cons.read32(MIB_LINK_COUNTS)
    before_err = cons.read32(MIB_ERROR_COUNTS)
    print(f"  cleared LINK_COUNTS was 0x{before_link:08x}")
    print(f"  cleared ERROR_COUNTS was 0x{before_err:08x}")
    cons.write32(MIB_PORT_CTRL, PORT_CTRL_LOOPBACK)
    ctrl = cons.read32(MIB_PORT_CTRL)
    print(f"  PORT_CTRL=0x{ctrl:08x} (loopback bit={field(ctrl, 6, 1)})")
    if field(ctrl, 6, 1) != 1:
        fail("LOOPBACK bit did not stick")
    status = wait_run(cons, timeout_s=args.timeout)
    run_count = cons.read32(MIB_LINK_COUNTS)
    print(f"  LINK_COUNTS after Run wait=0x{run_count:08x} "
          f"(RUN={field(run_count, 0, 0xFFFF)} RECOVERY={field(run_count, 16, 0xFFFF)})")
    if field(status, 0, 0x7) != LINK_STATE_RUN:
        fail("not in Run")
    print("  PASS: link in Run")
    # Enabling loopback drops the link once. Drop that disconnect before traffic.
    settled_err = cons.read32(MIB_ERROR_COUNTS)
    print(f"  ERROR_COUNTS settled after Run=0x{settled_err:08x}")

    step("(2) Send a packet and receive it back")
    # Drop any stale RX holding register content.
    for _ in range(8):
        st = cons.read32(REG_STATUS)
        if field(st, 1, 1) == 0:
            break
        cons.send_line("recv", wait_s=0.2)

    payload = args.payload
    resp = cons.send_line(f"send {payload}", wait_s=0.3)
    print(f"  send -> {resp!r}")
    if "OK" not in resp:
        fail("send failed")

    # Give the loopback path a moment, then poll recv.
    got = ""
    deadline = time.time() + args.timeout
    while time.time() < deadline:
        got = cons.send_line("recv", wait_s=0.25)
        if "NONE" not in got:
            break
        time.sleep(0.05)
    print(f"  recv -> {got!r}")
    # Firmware dumps hex bytes then EOP/EEP.
    hex_bytes = [b for b in got.replace("\r", " ").split() if len(b) == 2]
    try:
        raw = bytes(int(b, 16) for b in hex_bytes)
    except ValueError as exc:
        fail(f"could not parse recv hex: {exc}; body={got!r}")
    if raw != payload.encode("ascii"):
        fail(f"payload mismatch: got {raw!r}, expected {payload.encode('ascii')!r}")
    if "EOP" not in got and "EEP" not in got:
        fail("missing EOP/EEP marker")
    print("  PASS: payload matched")

    step("(3) Check status / counters after traffic")
    link = cons.read32(MIB_PORT_STATUS)
    err = cons.read32(MIB_ERROR_COUNTS)
    fifo = cons.read32(MIB_FIFO_LEVELS)
    events = cons.read32(MIB_EVENTS)
    fabric = cons.read32(REG_STATUS)
    print(f"  PORT_STATUS=0x{link:08x} "
          f"({LINK_STATE_NAMES.get(field(link, 0, 0x7), '?')})")
    print(f"  ERROR_COUNTS=0x{err:08x}")
    print(f"  FIFO_LEVELS=0x{fifo:08x} "
          f"(tx={field(fifo, 0, 0xFFFF)} rx={field(fifo, 16, 0xFFFF)})")
    print(f"  EVENTS=0x{events:08x}")
    print(f"  fabric STATUS=0x{fabric:08x}")
    if field(link, 0, 0x7) != LINK_STATE_RUN:
        fail("link left Run after transfer")
    if err != 0:
        fail(f"error counters not clear: 0x{err:08x}")
    print("  PASS: still Run, no SpW errors")

    print("\nALL CHECKS PASSED")
    cons.close()
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"\nFAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
