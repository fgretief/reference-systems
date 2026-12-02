# Programming the Maker board

## Automated build (firmware + fabric + eNVM bitstream)

From the repo root (close any open Libero GUI on this project first):

```text
powershell -File systems/spw_adaptor/targets/maker/build.ps1
```

That rebuilds the Cortex-M3 hex, recreates `libero_out/spw_adaptor` (`build.tcl`
already calls `set_root`), then runs synth / P&R / timing and exports a
**FABRIC + ENVM** bitstream under:

```text
libero_out/spw_adaptor/export/
```

FlashPro file (fabric + eNVM):

```text
libero_out/spw_adaptor/export/spw_adapter_top.stp
```

Also exports `.dat` / `.ppd`. The MSS eNVM client `SwProgram` embeds
`targets/maker/firmware/build/spw_adaptor.hex` at `0x00000000`.

Useful switches: `-FirmwareOnly`, `-ParOnly`, `-SkipProject`, `-LiberoPath`,
`-LicenseFile`.

## Flash the board

1. Open FlashPro / FlashPro Express with FlashPro5 (**COM16** on this PC).
2. Load `libero_out/spw_adaptor/export/spw_adapter_top.stp` (or the `.ppd`).
3. Program fabric + eNVM, then power-cycle / reset.

After a firmware-only rebuild (`build.ps1 -FirmwareOnly`), run a full
`build.ps1` (or at least `-SkipFirmware` recreate / P&R) so the eNVM client
picks up the new hex before reprogramming.

## Serial console

On this PC the Maker board serial console is **COM16** (MMUART_0, 115200 8N1).
Close any terminal that has COM16 open before probing. The FT4232 also
enumerates other USB serial ports. `discover_console.py` skips a port whose
description says FlashPro, so pass `--port COM16`.

After programming, run the checks in `VERIFY.md`.
