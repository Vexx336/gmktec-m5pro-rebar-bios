#!/usr/bin/env bash
# verify_rebar.sh — check if ReBAR is active on a GPU (Linux)
# Usage: ./verify_rebar.sh [pci-address]   (default 07:00.0; 0000:07:00.0 also accepted)
set -euo pipefail

PCI="${1:-07:00.0}"
# Accept both "07:00.0" and "0000:07:00.0"
case "$PCI" in
  0000:*) SYSFS="/sys/bus/pci/devices/${PCI}" ;;
  *)      SYSFS="/sys/bus/pci/devices/0000:${PCI}" ;;
esac

echo "=== Checking ReBAR for ${PCI} ==="
if [ ! -d "${SYSFS}" ]; then
  echo "ERROR: ${SYSFS} not found. Is the GPU present?"
  exit 1
fi

echo ""
echo "--- lspci region sizes (Region 2 should be ~16G if ReBAR active) ---"
sudo lspci -vv -s "${PCI}" 2>/dev/null | grep -E "Region [0-9]:|BAR" || true

echo ""
echo "--- /sys resource (look at resource2 size) ---"
if [ -f "${SYSFS}/resource" ]; then
  awk '{ printf "res%d: start=0x%x end=0x%x size=0x%x flags=0x%x\n", NR-1, $1, $2, ($2-$1+1), $3 }' "${SYSFS}/resource" 2>/dev/null || cat "${SYSFS}/resource"
fi

echo ""
echo "--- resource2 size (if 0x400000000 = 16GB, ReBAR works) ---"
if [ -s "${SYSFS}/resource2" ]; then
  # resource files expose start/end/flags as text
  read -r rstart rend rflags < "${SYSFS}/resource2"
  size=$(( rend - rstart + 1 ))
  echo "resource2: start=$rstart end=$rend size=$size bytes ($(( size / 1024 / 1024 / 1024 )) GiB)"
else
  echo "resource2: empty or missing (GPU may not expose a BAR via this node)"
fi

echo ""
echo "--- dmesg ReBAR / BAR hints ---"
sudo dmesg 2>/dev/null | grep -iE "resiz|rebar|BAR 2|above 4G" | tail -10 || true

echo ""
echo "DONE."
