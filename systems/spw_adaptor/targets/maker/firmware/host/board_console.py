"""Serial console helpers for the Maker board SpW adapter firmware."""

from __future__ import annotations

import re
import time
from dataclasses import dataclass

import serial
from serial.tools import list_ports


BANNER = b"[COM1]"
SPW_BASE = 0x30000000
MIB_BASE = SPW_BASE + 0x100

REG_STATUS = SPW_BASE + 0x000
REG_LED = SPW_BASE + 0x010
MIB_ID = MIB_BASE + 0x00
MIB_PORT_CTRL = MIB_BASE + 0x10
MIB_PORT_STATUS = MIB_BASE + 0x18
MIB_FIFO_LEVELS = MIB_BASE + 0x20
MIB_ERROR_COUNTS = MIB_BASE + 0x28
MIB_LINK_COUNTS = MIB_BASE + 0x2C
MIB_EVENTS = MIB_BASE + 0x30

OWR_ID_EXPECT = 0x4F575201
LINK_STATE_RUN = 5

# PORT_CTRL: keep link start / auto / driver / receiver, enable loopback.
PORT_CTRL_LOOPBACK = (
    (1 << 2)  # LINK_START
    | (1 << 3)  # AUTO_START
    | (1 << 4)  # DRIVER_EN
    | (1 << 5)  # RECEIVER_EN
    | (1 << 6)  # LOOPBACK
)

LINK_STATE_NAMES = {
    0: "ErrorReset",
    1: "ErrorWait",
    2: "Ready",
    3: "Started",
    4: "Connecting",
    5: "Run",
}


@dataclass
class BoardConsole:
    ser: serial.Serial

    def close(self) -> None:
        self.ser.close()

    def drain(self, settle_s: float = 0.05) -> bytes:
        time.sleep(settle_s)
        out = b""
        while self.ser.in_waiting:
            out += self.ser.read(self.ser.in_waiting)
            time.sleep(0.01)
        return out

    def send_line(self, line: str, wait_s: float = 0.2) -> str:
        self.drain(0.02)
        self.ser.write((line + "\n").encode("ascii"))
        self.ser.flush()
        time.sleep(wait_s)
        raw = self.drain(0.05)
        return raw.decode("ascii", errors="replace")

    def expect_ok(self, line: str, wait_s: float = 0.3) -> str:
        resp = self.send_line(line, wait_s=wait_s)
        if "OK" not in resp and not re.search(r"[0-9A-Fa-f]{8}", resp):
            raise RuntimeError(f"command {line!r} failed: {resp!r}")
        return resp

    def read32(self, addr: int) -> int:
        resp = self.send_line(f"r {addr:08x}", wait_s=0.25)
        # The console echoes the command, so the address is the first hex word.
        hits = re.findall(r"\b([0-9A-Fa-f]{8})\b", resp)
        if len(hits) < 2:
            raise RuntimeError(f"bad read response for 0x{addr:08x}: {resp!r}")
        return int(hits[-1], 16)

    def write32(self, addr: int, value: int) -> None:
        resp = self.send_line(f"w {addr:08x} {value:08x}", wait_s=0.25)
        if "OK" not in resp:
            raise RuntimeError(f"write 0x{addr:08x} failed: {resp!r}")


def candidate_ports(exclude: set[str] | None = None) -> list[str]:
    exclude = exclude or set()
    ports: list[str] = []
    for info in list_ports.comports():
        if info.device in exclude:
            continue
        desc = (info.description or "") + " " + (info.hwid or "")
        # Prefer FT4232 channels; skip FlashPro5.
        if "FlashPro" in desc or "1514:2008" in desc:
            continue
        ports.append(info.device)
    # Stable order: lower COM first is fine for probing.
    def key(name: str) -> tuple[int, str]:
        m = re.search(r"(\d+)$", name)
        return (int(m.group(1)) if m else 9999, name)

    return sorted(ports, key=key)


def open_console(
    port: str | None = None,
    baud: int = 115200,
    timeout: float = 0.2,
    probe_s: float = 1.5,
) -> BoardConsole:
    ports = [port] if port else candidate_ports()
    errors: list[str] = []
    for name in ports:
        try:
            ser = serial.Serial(name, baudrate=baud, timeout=timeout)
        except serial.SerialException as exc:
            errors.append(f"{name}: {exc}")
            continue
        ser.reset_input_buffer()
        # Nudge the parser; firmware may already have printed the banner.
        ser.write(b"\n")
        ser.flush()
        deadline = time.time() + probe_s
        buf = b""
        while time.time() < deadline:
            chunk = ser.read(256)
            if chunk:
                buf += chunk
                if BANNER in buf or b"mac " in buf or b"OK" in buf or b"ERR" in buf:
                    # Confirm with a harmless command.
                    cons = BoardConsole(ser)
                    cons.drain(0.05)
                    resp = cons.send_line("status", wait_s=0.4)
                    if "mac" in resp.lower() or "OK" in resp or "ip" in resp.lower():
                        return cons
                    if BANNER in buf:
                        return cons
            else:
                time.sleep(0.05)
        # Try status even without banner (already running firmware).
        cons = BoardConsole(ser)
        try:
            resp = cons.send_line("status", wait_s=0.5)
            if "mac" in resp.lower() or "dhcp" in resp.lower():
                return cons
        except Exception as exc:  # noqa: BLE001
            errors.append(f"{name}: {exc}")
        ser.close()
        errors.append(f"{name}: no firmware banner/response")
    raise RuntimeError(
        "could not find board console on "
        + ", ".join(ports)
        + (("; " + "; ".join(errors)) if errors else "")
    )
