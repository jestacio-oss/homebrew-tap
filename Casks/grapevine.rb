# Cask template rendered by scripts/macos-release-publish.sh into
# Casks/grapevine.rb in the shared public tap jestacio-oss/homebrew-tap
# (`brew install --cask jestacio-oss/tap/grapevine`). The DMG is a release asset
# of jestacio-oss/preview-releases tagged grapevine.photos-macos-v<version>
# (FB-436.1); the publish script refuses a template whose url differs.
cask "grapevine" do
  version "2026.12.0"
  sha256 "e5ffffb5acf7c8b7839e294988cb53fdf8e38a859ddc22255ce5abc0461a63cf"

  url "https://github.com/jestacio-oss/preview-releases/releases/download/grapevine.photos-macos-v#{version}/Grapevine-#{version}.dmg"
  name "Grapevine"
  desc "Self-hosted family photo and video server"
  homepage "https://github.com/jestacio-oss/preview-releases"

  # Homebrew 7+ deprecates the string form `">= :ventura"` in favor of `:ventura`,
  # which evaluates to `MacOSRequirement(version >= "13")` (macOS 13.0+).
  depends_on arch: :arm64
  depends_on macos: :ventura

  app "Grapevine.app"

  uninstall launchctl: "photos.grapevine.app",
            quit:      "photos.grapevine.app"

  # USER DATA: These paths contain server state and logs
  # (`~/Library/Application Support/photos.grapevine.app`, including
  # `grapevined.log`), downloaded ML model weights (`Grapevine Models`), app
  # diagnostic logs, caches, and preferences. Homebrew removes them ONLY when
  # `--zap` is explicitly passed (`brew uninstall --cask --zap grapevine`),
  # never during `brew upgrade` or normal `brew uninstall`.
  #
  # NEVER list the user's photo/video library (`~/GrapevineMedia` or external
  # volumes) in `zap`, `uninstall`, or any `preflight`/`postflight` block.
  zap trash: [
    "~/Library/Application Support/Grapevine Models",
    "~/Library/Application Support/photos.grapevine.app",
    "~/Library/Caches/photos.grapevine.app",
    "~/Library/Logs/photos.grapevine.app",
    "~/Library/Preferences/photos.grapevine.app.plist",
  ]
end
