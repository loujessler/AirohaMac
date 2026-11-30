cask "airoha-mac" do
  version "1.1.1"
  sha256 "c3085eae8414c3e176ad317567906dd5777c20090a73e49d9dce39defb450910"

  url "https://github.com/loujessler/airoha-mac/releases/download/v#{version}/Airoha-Mac.zip"
  name "Airoha Mac"
  desc "Menu bar volume control for Bluetooth headphones"
  homepage "https://github.com/loujessler/airoha-mac"

  depends_on macos: :sonoma

  app "Airoha Mac.app"
end
