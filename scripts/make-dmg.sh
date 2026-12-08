#!/bin/zsh
# Cria o instalador build/Orange-Circle-<versão>.dmg (rode scripts/build.sh antes).
set -e
cd "$(dirname "$0")/.."
APP="build/Orange Circle.app"
codesign --verify --strict "$APP"
VERSION=$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")
DMG="Orange-Circle-$VERSION.dmg"
STAGE=$(mktemp -d)
ditto "$APP" "$STAGE/Orange Circle.app"
ln -s /Applications "$STAGE/Aplicativos"
hdiutil create -quiet -ov -volname "Orange Circle" -srcfolder "$STAGE" -fs HFS+ -format UDZO "build/$DMG"
cd build
shasum -a 256 "$DMG" > "$DMG.sha256"
echo "Pronto: build/$DMG"
