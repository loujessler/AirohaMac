cask "airoha-mac" do
  version "1.2.1"
  sha256 "143779ad4176441d18cab3e6617b0a97c895cd5dceaeb92337ee12036be18a7a"

  url "https://github.com/loujessler/airoha-mac/releases/download/v#{version}/Airoha-Mac.zip"
  name "Airoha Mac"
  desc "Menu bar volume control for Bluetooth headphones"
  homepage "https://github.com/loujessler/airoha-mac"

  auto_updates true
  depends_on macos: :sonoma

  app "Airoha Mac.app"
end
