#!/bin/zsh
# Compila o guardião e o app e monta build/Tranca.app. Sem SwiftPM nem Xcode: só swiftc.
# Uso: ./scripts/build.sh [debug]
set -euo pipefail
cd "${0:A:h}/.."
MODE=${1:-release}
OPT=(-O)
[[ $MODE == debug ]] && OPT=(-Onone -g)
TARGET=arm64-apple-macosx14.0
mkdir -p build

echo "› guardião"
swiftc $OPT -target $TARGET -module-name trancad Sources/TrancaCore/*.swift Sources/trancad/*.swift -o build/trancad

echo "› app"
swiftc $OPT -target $TARGET -module-name Tranca -parse-as-library \
  Sources/TrancaCore/*.swift Sources/Tranca/*.swift Sources/Tranca/Views/*.swift Sources/Tranca/L10n/*.swift -o build/Tranca

echo "› pacote"
APP=build/Tranca.app
rm -rf $APP
mkdir -p $APP/Contents/MacOS $APP/Contents/Resources
cp build/Tranca $APP/Contents/MacOS/Tranca
cp build/trancad Support/install.sh $APP/Contents/Resources/
cp Support/Info.plist $APP/Contents/Info.plist
[[ -f build/AppIcon.icns ]] && cp build/AppIcon.icns $APP/Contents/Resources/

# Assinatura local (ad-hoc) por padrão. Pra usar um certificado seu: SIGN_IDENTITY="Nome do certificado" ./scripts/build.sh
SIGN=${SIGN_IDENTITY:--}
codesign --force --options runtime --sign "$SIGN" $APP/Contents/Resources/trancad
codesign --force --options runtime --entitlements Support/Tranca.entitlements --sign "$SIGN" $APP
echo "✓ $APP (assinado com: $SIGN)"
