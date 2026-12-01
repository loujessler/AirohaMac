cask "airoha-mac" do
  version "1.3.1"
  sha256 "2786218849713374747747c01d6217f1344dfd6d18f0e53d2bfa022e080e6d7b"

  url "https://github.com/loujessler/AirohaMac/releases/download/v#{version}/Airoha-Mac.zip"
  name "Airoha Mac"
  desc "Menu bar volume control for Bluetooth headphones"
  homepage "https://github.com/loujessler/AirohaMac"

  auto_updates true
  depends_on macos: :sonoma

  app "Airoha Mac.app"
end
