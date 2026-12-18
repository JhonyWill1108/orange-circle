#!/bin/zsh
# Compila "build/Orange Circle.app" só com as Ferramentas de Linha de Comando da Apple (sem Xcode).
# Uso: scripts/build.sh [número do build]
set -e
cd "$(dirname "$0")/.."
BUILD=${1:-1}
APP="build/Orange Circle.app"
ICONS=Orange/Resources/Assets.xcassets/AppIcon.appiconset
WORK=$(mktemp -d)
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WORK/AppIcon.iconset"

SOURCES=(Orange/**/*.swift)
PIDS=()
for ARCH in arm64 x86_64; do
  swiftc -O -swift-version 5 -suppress-warnings -target $ARCH-apple-macosx14.0 -module-name OrangeCircle $SOURCES -o "$WORK/OrangeCircle-$ARCH" &
  PIDS+=($!)
done
for PID in $PIDS; do wait $PID; done # com set -e, um erro em qualquer um para aqui
lipo -create "$WORK/OrangeCircle-arm64" "$WORK/OrangeCircle-x86_64" -output "$WORK/OrangeCircle"
# mv troca o arquivo de uma vez; sobrescrever um executável em uso invalida a assinatura.
mv -f "$WORK/OrangeCircle" "$APP/Contents/MacOS/OrangeCircle"

for S in 16 32 128 256 512; do
  cp "$ICONS/icon_$S.png" "$WORK/AppIcon.iconset/icon_${S}x$S.png"
  cp "$ICONS/icon_$((S * 2)).png" "$WORK/AppIcon.iconset/icon_${S}x$S@2x.png"
done
iconutil -c icns "$WORK/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

PLIST="$APP/Contents/Info.plist"
sed 's/\$(EXECUTABLE_NAME)/OrangeCircle/' Orange/Resources/Info.plist > "$PLIST"
# Sem Xcode não há catálogo de assets: o ícone vem do .icns e as cores, do código.
plutil -remove CFBundleIconName "$PLIST"
plutil -remove NSAccentColorName "$PLIST"
plutil -insert CFBundleIconFile -string AppIcon "$PLIST"
plutil -replace CFBundleVersion -string "$BUILD" "$PLIST"
cp LICENSE "$APP/Contents/Resources/"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
echo "Pronto: $APP"
