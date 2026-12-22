cask "manc" do
  version "0.1.3"
  sha256 "fb51530f7f721fd5818a2484490ef3492811e00ed0f052e7d5919c8f6140bd71"

  # Release tag is v<version>; bump version and sha256 on every release.
  url "https://github.com/webdizz/manc/releases/download/v#{version}/manc-#{version}.pkg"
  name "manc"
  desc "macOS menu bar app"
  homepage "https://github.com/webdizz/manc"

  depends_on macos: :sonoma

  pkg "manc-#{version}.pkg"

  uninstall quit:    "com.webdizz.manc",
            pkgutil: "com.webdizz.manc"

  zap trash: [
    "~/Library/Caches/com.webdizz.manc",
    "~/Library/Preferences/com.webdizz.manc.plist",
  ]
end
