#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=${1:-"$PWD/build/Airoha Mac.app"}
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
iconset="$stage/AppIcon.iconset"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$iconset"
xcrun clang -arch arm64 -arch x86_64 -O2 -Wall -Wextra -Wno-unused-parameter -Werror -fobjc-arc -mmacosx-version-min=14.2 \
    main.m AudioRoute.m Gain.c -framework AppKit -framework CoreAudio -framework AudioToolbox \
    -o "$app/Contents/MacOS/AirohaMac"
cp Info.plist "$app/Contents/Info.plist"
sips -s format png Resources/AppIcon.svg --out "$stage/master.png" >/dev/null
for size in 16 32 128 256 512; do
    retina=$((size * 2))
    sips -z "$size" "$size" "$stage/master.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    sips -z "$retina" "$retina" "$stage/master.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
