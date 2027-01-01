cask "attested-review" do
  version "2026.12.0"
  sha256 "eec13356edf0a0b548c1896afa9b9499a8e2dba1df7a8d505ae3182832430a24"

  url "https://github.com/jestacio-oss/preview-releases/releases/download/attested-review-cli-v#{version}/attested-review-#{version}-macos-arm64.zip"
  name "Attested Review"
  desc "Cryptographically attested AI code review CLI and offline verifier"
  homepage "https://github.com/jestacio-oss/preview-releases"

  depends_on arch: :arm64
  depends_on macos: :ventura

  binary "attested-review"
  binary "attested-review-verify"

  zap trash: "~/.config/attested-review"

  caveats <<~EOS
    First launch note:
      Standalone CLI binaries and .zip archives cannot carry a stapled notarization
      ticket, so macOS Gatekeeper checks the ticket with Apple online on the first
      run after install or upgrade.

    Keychain cleanup (not removed by `brew uninstall --zap`):
      To list or delete saved dispatcher sign-in credentials or API keys stored in
      your macOS login keychain under service "attested-review":
        /usr/bin/security dump-keychain | grep -A 4 '"svce"<blob>="attested-review"'
        /usr/bin/security delete-generic-password -s attested-review
      (Repeat `delete-generic-password -s attested-review` until no items remain.)
  EOS
end
