#!/usr/bin/env bash
# make_rebar_usb.sh — prepare a FAT32 USB stick for the ReBAR setup_var method
#
# Usage:
#   sudo ./scripts/make_rebar_usb.sh /dev/sdX \
#       --shell /path/to/Shell.efi --setup-var /path/to/setup_var.efi
#
#   --shell     path to a UEFI shell binary (e.g. TianoCore EDK2 shell, Shell.efi)
#   --setup-var path to setup_var.efi v0.3.1 (datasone/setup_var.efi)
#   (also accepts EFI_SHELL=/path SETUP_VAR=/path environment variables)
#
# WARNING: This will WIPE the target device. Double-check the device name!
# The device must be a whole disk (not a partition) and must not be mounted.
set -euo pipefail

DEV="${1:-}"
EFI_SHELL="${EFI_SHELL:-}"
SETUP_VAR="${SETUP_VAR:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --shell) [ $# -ge 2 ] || { echo "ERROR: --shell needs a value" >&2; exit 1; }; EFI_SHELL="${2:-}"; shift 2 ;;
    --setup-var) [ $# -ge 2 ] || { echo "ERROR: --setup-var needs a value" >&2; exit 1; }; SETUP_VAR="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) shift ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SETUP_CMDS="$REPO_ROOT/setup_var/setup-commands.nsh"
REPO_README="$REPO_ROOT/README.md"
MNT=""

cleanup() {
  if [ -n "$MNT" ]; then
    sudo umount "$MNT" 2>/dev/null || true
    rmdir "$MNT" 2>/dev/null || true
  fi
}
trap cleanup EXIT

# --- Preflight: check inputs BEFORE touching anything destructive ------------
if [ -z "$DEV" ]; then
  echo "Usage: sudo $0 /dev/sdX [--shell Shell.efi] [--setup-var setup_var.efi]" >&2
  exit 1
fi
if [ ! -b "$DEV" ]; then
  echo "ERROR: $DEV is not a block device — refusing to touch it." >&2
  exit 1
fi
if [ "$(lsblk -dno TYPE "$DEV" 2>/dev/null)" != "disk" ]; then
  echo "ERROR: $DEV is not a whole disk (partitions not allowed) — refusing." >&2
  exit 1
fi
if lsblk -no MOUNTPOINTS "$DEV" 2>/dev/null | grep -q .; then
  echo "ERROR: $DEV (or one of its partitions) is mounted — unmount first, refusing." >&2
  exit 1
fi
[ -n "$EFI_SHELL" ] && [ -f "$EFI_SHELL" ] || { echo "ERROR: UEFI shell binary not found (--shell / EFI_SHELL). Download e.g. TianoCore EDK2 Shell.efi first." >&2; exit 1; }
[ -n "$SETUP_VAR" ] && [ -f "$SETUP_VAR" ] || { echo "ERROR: setup_var.efi not found (--setup-var / SETUP_VAR). Download from https://github.com/datasone/setup_var.efi" >&2; exit 1; }
[ -f "$SETUP_CMDS" ] || { echo "ERROR: $SETUP_CMDS missing (run from the repo)." >&2; exit 1; }
[ -f "$REPO_README" ] || { echo "ERROR: $REPO_README missing (run from the repo)." >&2; exit 1; }

echo "!!! This will DESTROY ALL DATA on ${DEV} !!!"
lsblk -o NAME,SIZE,MODEL "$DEV" || true
read -rp "Type YES to continue: " CONFIRM
[ "$CONFIRM" = "YES" ] || { echo "Aborted."; exit 1; }

echo "=== Wiping and partitioning ${DEV} ==="
sudo wipefs -a "$DEV"
sudo parted -s "$DEV" mklabel msdos mkpart primary fat32 1MiB 100%
sudo partprobe "$DEV"
sudo udevadm settle

# Handle partition naming (/dev/sdb1 vs /dev/sdbp1)
if [ -b "${DEV}1" ]; then PART="${DEV}1"; else PART="${DEV}p1"; fi
sudo mkfs.vfat -F32 -n REBAR "$PART"

echo "=== Copying files ==="
MNT=$(mktemp -d)
sudo mount "$PART" "$MNT"
sudo mkdir -p "$MNT/EFI/BOOT" "$MNT/EFI/SHELL"

# Shell as default boot (BOOTX64.EFI) so the BIOS can launch it directly
sudo cp "$EFI_SHELL" "$MNT/EFI/BOOT/BOOTX64.EFI"
sudo cp "$EFI_SHELL" "$MNT/EFI/SHELL/SHELLX64.EFI"

# The setup_var tool + commands
sudo cp "$SETUP_VAR" "$MNT/setup_var.efi"
sudo cp "$SETUP_CMDS" "$MNT/setup-commands.nsh"
sudo cp "$REPO_README" "$MNT/README.md"

sudo umount "$MNT"
MNT=""

echo ""
echo "=== USB ready. Insert into M5 Pro and boot from it. ==="
echo "At the UEFI shell:"
echo "  fs0:"
echo "  setup-commands.nsh"
echo "  reset"
