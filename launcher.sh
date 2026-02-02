#!/data/data/com.termux/files/usr/bin/bash

clear
echo "===================================="
echo "      ABTIN CDN IP SCANNER"
echo "===================================="
echo
echo "1) Full / Smart Scan"
echo "2) Ultra-Light Mobile"
echo "3) Exit"
read -p "Select option: " C

case "$C" in
  1) bash "$(dirname "$0")/abtin_full.sh" ;;
  2) bash "$(dirname "$0")/abtin_ultralight.sh" ;;
  3) exit 0 ;;
  *) echo "Invalid choice" ;;
esac
