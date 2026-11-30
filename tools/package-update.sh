#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

account=io.github.loujessler.airoha-mac
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
repo=https://github.com/loujessler/airoha-mac
dist="build/release/$version"
mkdir -p "$stage/archives" "$dist"
bash tools/fetch-sparkle.sh "$stage/sparkle"
tools="$stage/sparkle/bin"
if [ "$("$tools/generate_keys" --account "$account" -p)" != "$(plutil -extract SUPublicEDKey raw Info.plist)" ]; then
    echo "The signing key does not match SUPublicEDKey." >&2
    exit 1
fi

./build.sh "$stage/Airoha Mac.app"
ditto -c -k --keepParent --norsrc --noextattr --noqtn "$stage/Airoha Mac.app" "$stage/archives/Airoha-Mac.zip"
"$tools/generate_appcast" --account "$account" --maximum-deltas 0 \
    --download-url-prefix "$repo/releases/download/v$version/" \
    --full-release-notes-url "$repo/releases/tag/v$version" "$stage/archives"
feed="$stage/archives/appcast.xml"
"$tools/sign_update" --account "$account" --verify "$feed"
signature=$(xmllint --xpath 'string(/rss/channel/item/enclosure/@*[local-name()="edSignature"])' "$feed")
test -n "$signature"
"$tools/sign_update" --account "$account" --verify "$stage/archives/Airoha-Mac.zip" "$signature"
cp "$stage/archives/Airoha-Mac.zip" "$feed" "$dist/"
shasum -a 256 "$dist/Airoha-Mac.zip"
