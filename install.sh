#!/data/data/com.termux/files/usr/bin/bash

set -e

echo "Installing ABTIN CDN IP SCANNER..."

pkg install -y curl awk bc

INSTALL_DIR="$PREFIX/bin/abtin"
mkdir -p "$INSTALL_DIR"

BASE_URL="https://raw.githubusercontent.com/amirakrami852/abtin-cdn-ip-scanner/main"

curl -fsSL "$BASE_URL/launcher.sh" -o "$INSTALL_DIR/launcher.sh"
curl -fsSL "$BASE_URL/abtin_full.sh" -o "$INSTALL_DIR/abtin_full.sh"
curl -fsSL "$BASE_URL/abtin_ultralight.sh" -o "$INSTALL_DIR/abtin_ultralight.sh"

chmod +x "$INSTALL_DIR"/*.sh

ln -sf "$INSTALL_DIR/launcher.sh" "$PREFIX/bin/abtin"

echo
echo "✅ Installation complete!"
echo "Run tool with: abtin"
