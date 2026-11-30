#!/bin/sh
set -eu
cd "$(dirname "$0")"
app="$HOME/Applications/Airoha Mac.app"
agent="$HOME/Library/LaunchAgents/io.github.loujessler.airoha-mac.plist"
domain="gui/$(id -u)"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
./build.sh "$stage/Airoha Mac.app"
/usr/bin/plutil -create xml1 "$stage/agent.plist"
/usr/bin/plutil -insert Label -string io.github.loujessler.airoha-mac "$stage/agent.plist"
/usr/bin/plutil -insert ProgramArguments -json '[]' "$stage/agent.plist"
/usr/bin/plutil -insert ProgramArguments.0 -string "$app/Contents/MacOS/AirohaMac" "$stage/agent.plist"
/usr/bin/plutil -insert RunAtLoad -bool true "$stage/agent.plist"
/usr/bin/plutil -insert KeepAlive -json '{"Crashed":true}' "$stage/agent.plist"
/usr/bin/plutil -insert LimitLoadToSessionType -string Aqua "$stage/agent.plist"
/usr/bin/plutil -lint "$stage/agent.plist"
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
if /bin/launchctl print "$domain/io.github.loujessler.airoha-mac" >/dev/null 2>&1; then
    /bin/launchctl bootout "$domain/io.github.loujessler.airoha-mac"
fi
if /usr/bin/pgrep -x AirohaMac >/dev/null; then
    /usr/bin/pkill -TERM -x AirohaMac || [ "$?" -eq 1 ]
    for retry in 1 2 3 4 5 6 7 8 9 10; do
        if ! /usr/bin/pgrep -x AirohaMac >/dev/null; then break; fi
        sleep 0.2
    done
    if /usr/bin/pgrep -x AirohaMac >/dev/null; then
        echo 'The running app has not exited.' >&2
        exit 1
    fi
fi
/usr/bin/ditto "$stage/Airoha Mac.app" "$app"
touch "$app"
/usr/bin/codesign --verify --strict "$app"
/usr/bin/install -m 644 "$stage/agent.plist" "$agent"
/bin/launchctl bootstrap "$domain" "$agent"
