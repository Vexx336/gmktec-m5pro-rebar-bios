# GMK M5 Pro (ACB19D) — Resizable BAR (ReBAR) BIOS

Verified enablement of **Resizable BAR (ReBAR)** on the **GMK M5 Pro** mini PC.

| | |
|---|---|
| **Board** | GMK M5 Pro (ACB19D) |
| **BIOS** | 1.03 (2024-07-29) · AMI Aptio 5 · AMD AGESA (Ryzen 7 5700U / Phoenix) |
| **Why** | Unlock the full VRAM BAR for dGPUs/eGPUs (e.g. Intel Arc A770 → 16 GB BAR instead of 256 MB). Fixes Vulkan/SYCL "Resizable BAR not detected" and small-BAR errors. |

> ⚠️ **READ THIS FIRST**
> - Flashing a modified BIOS carries **risk of bricking** the board. If the board
>   fails to POST you will need a **CH341A SPI programmer** (or the stock image +
>   AMI AFU) to restore it.
> - **Always back up your current BIOS before flashing** (AFU: `AFUWINx64.exe backup.bin /O`).
> - This is provided for **personal use on your own hardware** at your own risk.
>   See [LICENSE](#license-and-disclaimer).

---

## What's in this repo

| Path | Description |
|---|---|
| `bios/ACB19D103-rebar-nvram.bin` | **The mod.** Stock BIOS 1.03 with the hidden ReBAR settings' **defaults** changed to Enabled/Auto (exactly **2 bytes** differ from stock). Flash this with AMI AFU. |
| `bios/ACB19D103-stock.bin` | **Stock BIOS 1.03** — rollback / reference / re-patch. |
| `scripts/verify_rebar.sh` | Linux script to confirm ReBAR is active after flashing. |
| `scripts/make_rebar_usb.sh` | Build a FAT32 USB stick with the UEFI shell + setup_var tool (Route B). |
| `setup_var/setup-commands.nsh` | Ready-to-run UEFI shell script for the no-flash route (Route B). |

All images are 16,777,216 bytes (16 MB SPI flash). See [checksums](#checksums).

---

## Background: ReBAR is already in the BIOS — just hidden

BIOS 1.03 contains both settings in the Setup variable (GUID
`EC87D643-EBA4-4BB5-A1E5-3F3E36B20DA9`). They are **hidden from the Setup menu**
and default to **Disabled**:

| Setting | Setup var offset | Stock default | Modified default |
|---|---|---|---|
| **Above 4G Decoding** | `0xEF` | `0x00` (Disabled) | **`0x01` (Enabled)** |
| **Re-Size BAR Support** | `0xF0` | `0x00` (Disabled) | **`0x01` (Auto)** |

IFR evidence (from the Setup module, file GUID `899407D7-99FE-43D8-9A21-79EC328CAC21`,
dumped with UEFITool + IFR Extractor):

```
One Of: Above 4G Decoding, VarStoreInfo (VarOffset/VarName): 0xEF, VarStore: 0x1, QuestionId: 0x65, Size: 1
  One Of Option: Disabled, Value (8 bit): 0x0
  One Of Option: Enabled,  Value (8 bit): 0x1
  Default: DefaultId: 0x0, Value (8 bit): 0x0

One Of: Re-Size BAR Support, VarStoreInfo (VarOffset/VarName): 0xF0, VarStore: 0x1, QuestionId: 0x66, Size: 1
  One Of Option: Disabled, Value (8 bit): 0x0
  One Of Option: Auto,     Value (8 bit): 0x1
  Default: DefaultId: 0x0, Value (8 bit): 0x0
```

Because the support is already present, **no DXE driver injection is required** on
this board — but the driver-injection route is documented below for completeness.

---

## Route A — Flash the modified BIOS (recommended)

Enables ReBAR by changing the **boot-time defaults** stored in the image, so it
survives reboots and CMOS clears (until you flash stock again).

### What was changed (exact bytes)

Only **2 bytes** differ from stock (verified with `cmp`):

```
Offset       Stock    Modified
0x0211A7     0x00  ->  0x01   (Above 4G Decoding = Enabled)
0x0211A8     0x00  ->  0x01   (Re-Size BAR Support = Auto)
```

These are bytes `0xEF` and `0xF0` of the Setup NVAR entry body (NVAR entry at raw
offset `0x210A7`, body starts at `0x210B8`). Nothing else in the image changes.

### Steps

1. **Back up your current BIOS** (Windows, as Administrator, in the AFU folder):
   ```
   AFUWINx64.exe backup.bin /O
   ```
2. Copy `bios/ACB19D103-rebar-nvram.bin` + the AMI AFU flasher to Windows.
3. Run **AFUWINGUIx64.EXE** as Administrator → **Browse** → select the modified
   image → **Flash**. Do **not** power off mid-flash.
   - Alternative: the vendor's self-extracting `ACB19D103.exe` (WinFlash).
4. Reboot when prompted. On first boot the BIOS initializes the hidden settings
   to Enabled/Auto.

### Caveats

- This changes **defaults** only. If the board already has user-saved NVRAM
  settings (e.g. from a previous `setup_var` session), those take precedence —
  load optimized defaults or clear CMOS to apply the new values.
- **F9 ("Restore Factory Defaults")** uses a separate compressed external-defaults
  copy that this mod deliberately does **not** touch (modifying it requires a
  lossy volume rebuild that can brick the board). If you press F9, the old
  disabled values may return — re-apply via Route B, or re-flash.

---

## Route B — No-flash: change the settings live with setup_var

Change the two bytes in the **runtime NVRAM** — fully reversible, no flashing.

1. Download `setup_var.efi` v0.3.1 from
   [datasone/setup_var.efi](https://github.com/datasone/setup_var.efi)
   (SHA-256 `cbe5777b61276d3f3506a28b34845326e92f6c171bff59177e3912fe20f49840`)
   and a UEFI shell binary (e.g. from the
   [TianoCore EDK2 shell releases](https://github.com/tianocore/edk2/releases)).
2. Build the USB stick (download the two tools first, then):
   ```bash
   sudo ./scripts/make_rebar_usb.sh /dev/sdX \
       --shell /path/to/Shell.efi --setup-var /path/to/setup_var.efi
   ```
   ⚠️ **wipes /dev/sdX!** The script refuses non-disk devices and anything
   mounted; see `./scripts/make_rebar_usb.sh --help` for details.
   (Or copy `Shell.efi` → `\EFI\BOOT\BOOTX64.EFI`, `setup_var.efi` → root, and
   `setup-commands.nsh` → root on a FAT32 stick manually.)
3. Boot the M5 Pro into the UEFI shell (F11 boot menu / "Launch EFI Shell from
   filesystem device"), then:
   ```
   fs0:
   setup_var.efi Setup:0xEF
   setup_var.efi Setup:0xF0
   setup_var.efi Setup:0xEF=0x01
   setup_var.efi Setup:0xF0=0x01
   reset
   ```
   Or run `setup-commands.nsh` from the shell.
4. **Troubleshooting:** if you see *"Function not performed due to security
   violation"*, disable **Secure Boot** first (BIOS → Security → Secure Boot →
   Disable). Some Aptio 5 builds reject Setup-variable writes while Secure Boot
   is on.

Revert: `setup_var.efi Setup:0xEF=0x00` / `Setup:0xF0=0x00`, or clear CMOS.

---

## Route C — ReBarDxe DXE driver injection (for reference)

Not needed on this board, but included for completeness / other boards.

1. Grab **ReBarDxe.ffs** from [xCuri0/ReBarUEFI](https://github.com/xCuri0/ReBarUEFI/releases).
2. Insert it after the **PciBus** module in the main DXE volume with
   [UEFITool 0.28.0](https://github.com/LongSoft/UEFITool/releases/tag/0.28.0):
   - File → Open image file → `bios/ACB19D103-stock.bin`
   - Ctrl+F → Header only + GUID → search `3C1DE39F-D207-408A-AACC-731CFB7F1DD7` (PciBus)
   - Right-click PciBus → **Insert after…** → `ReBarDxe.ffs`
   - File → Save image file
3. Flash with AFU as in Route A.
4. Optionally apply the Intel 64-bit BAR patches (`patches.txt` from ReBarUEFI)
   — **not needed for AMD Phoenix** (expect "No patches can be applied").

> ⚠️ A python/`uefi_firmware` rebuild of this image was attempted during
> development and **produced a corrupt image** (lossy volume rebuild). Use the
> UEFITool GUI route above, never a scripted FV rebuild, for driver injection.

---

## Verify ReBAR is active

**Linux:**
```bash
sudo ./scripts/verify_rebar.sh [pci-address]   # default 07:00.0
```
Or manually:
```bash
sudo lspci -vv -s 07:00.0 | grep -i resizable    # expect "16GB" not "256MB"
cat /sys/bus/pci/devices/0000:07:00.0/resource   # resource2 size = full VRAM
```

**Windows:** GPU-Z → Resizable BAR = **Enabled**, BAR size = full VRAM (e.g. 16 GB
on an Arc A770).

**Note on eGPU docks:** if the GPU sits behind an external PCIe switch/dock, the
BAR size fix removes small-BAR errors but does **not** change the physical lane
width of the dock adapter.

---

## Rollback

- Flash `bios/ACB19D103-stock.bin` (or your `backup.bin`) with AFU the same way.
- Or clear CMOS (jumper/battery) — resets runtime NVRAM to the image defaults
  (which, after this mod, are Enabled/Auto; after flashing stock, Disabled).
- If the board won't POST: **CH341A SPI programmer** — desolder-free clip onto
  the SOIC-8 flash chip, dump, rewrite stock.

---

## Checksums

```
SHA-256
77e035f54fa7d435808391556ba5a087a087bca0f95da7dce15bf50aa2749ca4  bios/ACB19D103-stock.bin
6311782a4c91d91cdb976d3bd7f0f83518a8efc3eba7c700998d9f0f07d5a9c4  bios/ACB19D103-rebar-nvram.bin

MD5
b0f277480b1a587000313dc63a0aad5b  bios/ACB19D103-stock.bin
66f825da3d6c8a300afec01cdd4a858a  bios/ACB19D103-rebar-nvram.bin
```

Verify: `sha256sum -c checksums.sha256` (or `md5sum`).

---

## Credits

- **GMKtec** — stock BIOS 1.03 package (this repo includes a copy for
  convenience/reference; get the latest from GMKtec support).
- **xCuri0/ReBarUEFI** — ReBarDxe driver (Route C).
- **LongSoft/UEFITool + UEFIPatch** — firmware analysis and GUI injection.
- **datasone/setup_var.efi** — UEFI shell variable editor (Route B).
- **AMI** — AFU / Aptio flashing tools (not bundled; use the ones from GMKtec's
  BIOS package or AMI).

Third-party tools are **not bundled** — download from their official sources.

---

## License and disclaimer

- The scripts in `scripts/` are MIT-licensed (see `LICENSE`).
- The firmware images are **modified/stock copies of GMKtec's official BIOS**,
  redistributed for **personal use, repair, and research on your own hardware**.
  GMKtec retains all rights to the original firmware. Use at your own risk;
  flashing can void your warranty or damage your board. The authors are not
  responsible for any damage, data loss, or voided warranties.
