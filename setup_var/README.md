# setup_var — quick ReBAR enable (no flash)

Boot to UEFI shell, then run this script (or paste the commands):

```
setup_var.efi Setup:0xEF
setup_var.efi Setup:0xF0
setup_var.efi Setup:0xEF=0x01
setup_var.efi Setup:0xF0=0x01
```

If you get "Function not performed due to security violation", disable Secure
Boot first. See the main README (Route B) for full instructions and reverting.
