#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=${1:-"$PWD/build/Airoha Mac.app"}
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
iconset="$stage/AppIcon.iconset"
frameworks="$app/Contents/Frameworks"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$frameworks" "$iconset"
bash tools/fetch-sparkle.sh "$stage/sparkle"
ditto "$stage/sparkle/Sparkle.framework" "$frameworks/Sparkle.framework"
cp "$stage/sparkle/LICENSE" "$app/Contents/Resources/Sparkle-LICENSE.txt"
xcrun clang -arch arm64 -arch x86_64 -O2 -Wall -Wextra -Wno-unused-parameter -Werror -fobjc-arc -mmacosx-version-min=14.2 \
    main.m Language.m VolumePanel.m AudioRoute.m Gain.c -framework AppKit -framework CoreAudio -framework AudioToolbox \
    -F "$frameworks" -framework Sparkle -Wl,-rpath,@executable_path/../Frameworks \
    -o "$app/Contents/MacOS/AirohaMac"
cp Info.plist "$app/Contents/Info.plist"
cp -R Resources/*.lproj "$app/Contents/Resources/"
sips -s format png Resources/AppIcon.svg --out "$stage/master.png" >/dev/null
for size in 16 32 128 256 512; do
    retina=$((size * 2))
    sips -z "$size" "$size" "$stage/master.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    sips -z "$retina" "$retina" "$stage/master.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/AppIcon.icns"
sips -s format png Resources/MenuBarTemplate.svg --out "$stage/menu-bar.png" >/dev/null
sips -z 18 20 "$stage/menu-bar.png" --out "$app/Contents/Resources/MenuBarTemplate.png" >/dev/null
sips -z 36 40 "$stage/menu-bar.png" --out "$app/Contents/Resources/MenuBarTemplate@2x.png" >/dev/null
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --deep --strict --all-architectures "$app"
