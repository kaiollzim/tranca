#!/bin/zsh
# Desenha o ícone do app com o Tico e gera build/AppIcon.icns.
set -euo pipefail
cd "${0:A:h}/.."
mkdir -p build
swiftc -O -target arm64-apple-macosx14.0 -module-name IconGen \
  Sources/TrancaCore/Models.swift Sources/Tranca/Views/Theme.swift Sources/Tranca/Views/TicoView.swift scripts/icon/main.swift -o build/icongen
rm -rf build/AppIcon.iconset
./build/icongen build/AppIcon.iconset
iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
echo "✓ build/AppIcon.icns"
