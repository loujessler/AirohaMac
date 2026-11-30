<p align="center">
  <img src="docs/airoha-mark.png" width="100" height="100" alt="">
</p>
<h1 align="center">Airoha Mac</h1>
<p align="center"><a href="README.md" lang="ru">Русский</a> · <strong>English</strong></p>
<p align="center"><strong>Use your Mac’s volume keys with Bluetooth earbuds.</strong></p>
<p align="center">Some earbuds play at full volume at every setting above mute. Airoha Mac adjusts the audio signal before it reaches your earbuds, so each step on the volume slider makes a difference.</p>
<p align="center">
  <a href="https://github.com/loujessler/airoha-mac/releases/latest/download/Airoha-Mac.zip"><img src="docs/download-en.svg" alt="Download Airoha Mac for macOS"></a>
</p>
<p align="center">macOS 14.2+ · Apple Silicon and Intel</p>
<p align="center">
  <a href="#homebrew">Homebrew</a> ·
  <a href="#first-launch">First launch</a> ·
  <a href="#switching-earbuds">Switching earbuds</a> ·
  <a href="https://github.com/loujessler/airoha-mac/releases">Release notes</a>
</p>

![The earbuds icon and volume panel in dark and light mode. The left panel shows 25% volume. The right panel is waiting for the selected earbuds to connect.](docs/menu-preview.png)

<p align="center"><sub>Volume and connection status in the Russian interface</sub></p>

## Features

- **Start at low volume.** When your selected earbuds connect, Airoha Mac makes them the audio output and sets the volume to 12.5%.
- **Use the standard controls.** Adjust the level with your keyboard, Control Center or **System Settings → Sound**. If macOS shows a separate AirPods settings page, its volume slider works too.
- **Hide the menu bar icon.** Choose **More (…) → Hide Icon**. Volume control and connection handling continue in the background. Open Airoha Mac again from Finder or Spotlight to bring the icon back.
- **Get updates automatically.** Sparkle checks for new versions and downloads signed updates in the background by default. Choose **More (…) → Automatic Updates** to change automatic checks and installation, or **More (…) → Check for Updates…** to check now.

## Installation

### Homebrew

Add the tap, trust the Airoha Mac cask and install the app.

```sh
brew tap loujessler/airoha-mac https://github.com/loujessler/airoha-mac
brew trust --cask loujessler/airoha-mac/airoha-mac
brew install --cask loujessler/airoha-mac/airoha-mac
```

On Homebrew versions without the `trust` command, run the first and last lines. To update through Homebrew, run `brew upgrade --cask --greedy airoha-mac`.

### ZIP download

Download and extract the ZIP, then drag **Airoha Mac** into **Applications**. [Download the latest version](https://github.com/loujessler/airoha-mac/releases/latest/download/Airoha-Mac.zip)

If you use version 1.1.1 or earlier, install the current release once through Homebrew or the ZIP. Versions 1.2 and later can update themselves.

## First launch

1. Open **Airoha Mac** and connect your earbuds over Bluetooth.
2. Click the earbuds icon in the menu bar and choose **More (…) → Select Earbuds**. Choose your pair by name and Bluetooth address.
3. Allow system audio recording when macOS asks. Once the panel shows **Volume control is on**, leave the earbuds on the table, play a familiar track and try a few volume steps.

To start the app at login, add it under **System Settings → General → Login Items**.

**App language.** Airoha Mac supports English and Russian and follows your macOS language preferences. To choose a language just for this app, open **System Settings → General → Language & Region → Applications**, add **Airoha Mac**, choose a language and relaunch the app.

<details>
<summary>If macOS blocks the first launch or your earbuds are silent</summary>

Public builds use ad-hoc signing and are not notarized by Apple. If macOS blocks the first launch, try opening the app once, then select **System Settings → Privacy &amp; Security → Open Anyway**.

If the earbuds are silent, check Airoha Mac’s system audio recording permission in **Privacy &amp; Security**. macOS may ask for permission again after an update. If the panel shows **Retry**, click it.

</details>

## Switching earbuds

Open **More (…) → Select Earbuds** and select another connected pair. A check mark identifies the current pair. Airoha Mac remembers its Bluetooth address, so you can rename it.

To choose a pair in macOS, open **More (…) → Select Earbuds → Choose in Sound Settings…**. Within two minutes, switch the system **output** to the earbuds you want. If they’re already the output, select them directly in the app’s menu.

**Clear Selection** mutes the previous pair, stops audio processing and clears the saved selection.

## Compatibility

| Earbuds | Support |
| --- | --- |
| **Urinice MT ProX** | Volume adjustments with the Mac’s keyboard were verified on a physical pair. |
| **Other Bluetooth earbuds** | The device must expose a separate mono or stereo output with a Bluetooth address in its Core Audio identifier. Compatibility depends on the audio profile. |

If your earbuds don’t appear in the selection menu, check whether macOS lists them under **Sound → Output**. When reporting a problem, include the earbud model and the versions of macOS and Airoha Mac. [Report an issue](https://github.com/loujessler/airoha-mac/issues/new)

<details>
<summary>How audio processing works</summary>

Airoha Mac uses a Core Audio Process Tap to attenuate the signal before playback. Audio is processed in memory on your Mac. The selected pair’s address is stored in local app preferences. No additional audio driver or earbud firmware update is required.

</details>

<details>
<summary>Build from source</summary>

Install Xcode Command Line Tools with the macOS 14.2 SDK or later. To build the app, install it in `~/Applications` and start it at login, run these commands.

```sh
git clone https://github.com/loujessler/airoha-mac.git
cd airoha-mac
./install.sh
```

To build without installing, run `./build.sh`. The app is written to `build/Airoha Mac.app`.

To publish a release, increment both version numbers in `Info.plist` and run `./tools/package-update.sh`. The script uses the Ed25519 key in Keychain under `io.github.loujessler.airoha-mac`, verifies the signatures and writes the ZIP and signed `appcast.xml` to `build/release/<version>/`. Update the version and SHA-256 in the Homebrew cask. Publish both files in the same stable GitHub release, tag it `v<version>` and mark it as Latest.

</details>

<details>
<summary>Uninstall</summary>

Choose **More (…) → Quit**. If you added Airoha Mac to Login Items, remove it from that list.

- **Homebrew.** Run `brew uninstall --cask airoha-mac`.
- **ZIP.** Move Airoha Mac from **Applications** to the Trash.
- **Installed with install.sh.** Unload the agent with `launchctl bootout "gui/$(id -u)/io.github.loujessler.airoha-mac"`, then remove `~/Library/LaunchAgents/io.github.loujessler.airoha-mac.plist` and `~/Applications/Airoha Mac.app`.

</details>
