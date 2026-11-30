cask "airoha-mac" do
  version "1.1.0"
  sha256 "83bad061d6e574b29850dc62ac2e29103107e921b388a9c9a501ab41ceea0760"

  url "https://github.com/loujessler/airoha-mac/releases/download/v#{version}/Airoha-Mac.zip"
  name "Airoha Mac"
  desc "Menu bar volume control for Bluetooth headphones"
  homepage "https://github.com/loujessler/airoha-mac"

  depends_on macos: :sonoma

  app "Airoha Mac.app"
end
