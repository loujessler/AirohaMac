#!/bin/sh
set -eu
cd "$(dirname "$0")"
app=${1:-"$PWD/build/Airoha Mac.app"}
mkdir -p "$app/Contents/MacOS"
xcrun clang -arch arm64 -arch x86_64 -O2 -Wall -Wextra -Wno-unused-parameter -Werror -fobjc-arc -mmacosx-version-min=14.2 \
    main.m AudioRoute.m Gain.c -framework AppKit -framework CoreAudio -framework AudioToolbox \
    -o "$app/Contents/MacOS/AirohaMac"
cp Info.plist "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$app"
/usr/bin/codesign --verify --strict "$app"
