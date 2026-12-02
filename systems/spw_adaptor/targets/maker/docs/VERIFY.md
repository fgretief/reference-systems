# Maker board check after a VHDL change

Run this after every change to the Maker fabric (`spw_adapter_main`, `ahbl_to_axilite`, or the SmartDesign). The serial console on this PC is **COM16**, 115200 8N1. Close any terminal that has COM16 open first. `discover_console.py` skips that port because Windows labels it FlashPro, so pass `--port COM16`.

From `systems/spw_adaptor/targets/maker/firmware/host`.

## 1. Program the new image

From the repo root, with Libero closed:

```text
powershell -File systems/spw_adaptor/targets/maker/build.ps1
```

Program fabric and eNVM with FlashPro, using `libero_out/spw_adaptor/export/spw_adapter_top.stp`.
The batch script that does this on this PC is `libero_out/fp_program/program_libero.tcl`.

## 2. Serial loopback

```text
python spw_loopback_test.py --port COM16
```

Pass when the script prints `ALL CHECKS PASSED`. That covers:

| Check | Expected |
| --- | --- |
| Console `status` | MAC, an IPv4 address, `DHCP=bound`, `link=up` |
| OpenWire ID `r 30000100` | `4F575201` |
| Port control `r 30000110` | `0000007C` after loopback is enabled (bit 6 set) |
| Port status `r 30000118` | low bits `5` (Run), for example `00000015` |
| `send loopback-ping` / `recv` | the same bytes and `EOP` |
| Error counts `r 30000128` | `00000000`, link still Run |

The test leaves port loopback on. Turn it off before the next step:

```text
python -c "from board_console import open_console; c=open_console(port='COM16'); c.write32(0x30000110, 0x3C); print('port control restored'); c.close()"
```

`r 30000110` should then read `0000003C`.

## 3. Ethernet

`discover.py` with no bind misses the board. Send discovery from the PC address on the same subnet as the IP printed in step 2 (the Ethernet adapter, not Wi-Fi):

```text
python verify_eth.py
```

Pass when it prints a `SPWA` from the board and a UDP `status` on port 1002. The status line should repeat the same MAC and IP, with `dhcp=bound` and `link=up`. The board does not answer ping.

## Fail

Stop if COM16 stays silent, the OpenWire ID is not `4F575201`, the link does not reach Run, the payload differs, the error count is not zero, or `verify_eth.py` gets no reply. Do not treat a quiet console on COM9–COM12 as a failure; the console is COM16.
