cask "manc" do
  version "0.1.3"
  sha256 "1e828d1e499a43c7bbb8c12d899c63f392dd5576374d135d2d60c4d2aa9536b5"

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
