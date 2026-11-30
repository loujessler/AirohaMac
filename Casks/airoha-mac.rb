cask "airoha-mac" do
  version "1.2.0"
  sha256 "fece492ddc45242b189d0a4cc0baa27351eac3fd98596a80a2e5aedcd8e222d0"

  url "https://github.com/loujessler/airoha-mac/releases/download/v#{version}/Airoha-Mac.zip"
  name "Airoha Mac"
  desc "Menu bar volume control for Bluetooth headphones"
  homepage "https://github.com/loujessler/airoha-mac"

  auto_updates true
  depends_on macos: :sonoma

  app "Airoha Mac.app"
end
