cask "airoha-mac" do
  version "1.0.0"
  sha256 "ca9754a0467c3d44244a783523b94e1bdd08407087ef80b24de5e955d14595d3"

  url "https://github.com/loujessler/airoha-mac/releases/download/v#{version}/Airoha-Mac.zip"
  name "Airoha Mac"
  desc "Menu bar volume control for Bluetooth headphones"
  homepage "https://github.com/loujessler/airoha-mac"

  depends_on macos: :sonoma

  app "Airoha Mac.app"
end
