cask "airoha-mac" do
  version "1.3.0"
  sha256 "df0280e1c80dd3a56247e8351c1f146e06369b46c72c2c38ccb2dd8d88479d7e"

  url "https://github.com/loujessler/airoha-mac/releases/download/v#{version}/Airoha-Mac.zip"
  name "Airoha Mac"
  desc "Menu bar volume control for Bluetooth headphones"
  homepage "https://github.com/loujessler/airoha-mac"

  auto_updates true
  depends_on macos: :sonoma

  app "Airoha Mac.app"
end
