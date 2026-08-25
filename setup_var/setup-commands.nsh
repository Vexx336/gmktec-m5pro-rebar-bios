# GMK M5 Pro ReBAR enable — UEFI shell script
# Run from the directory containing setup_var.efi
# First READ current values (sanity check), then write.

echo "=== Current values (should be 0x00) ==="
setup_var.efi Setup:0xEF
setup_var.efi Setup:0xF0

echo ""
echo "=== Writing ReBAR-enabling values ==="
setup_var.efi Setup:0xEF=0x01
setup_var.efi Setup:0xF0=0x01

echo ""
echo "=== Verify new values (should be 0x01) ==="
setup_var.efi Setup:0xEF
setup_var.efi Setup:0xF0

echo ""
echo "=== Done. Reboot with: reset ==="
