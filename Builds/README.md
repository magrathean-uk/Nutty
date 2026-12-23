# Mac development build

[Download Nutty for Apple silicon](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/Nutty-Mac.zip) · [SHA-256](checksums.sha256) · [Controls](../Game/Gameplay.md)

Check `shasum -a 256 -c checksums.sha256` with the ZIP alongside this file, then extract the archive. The bundle has an ad hoc signature. It has no Developer ID notarisation. If macOS prevents launch, open [the Xcode project](../Game/Nutty.xcodeproj), choose the `NuttyMac` scheme and build locally.

The published ZIP omits local debug paths and Finder metadata. Its freshly extracted bundle passed the strict code signature check. All 33 non-debug Mach-O sections and every resource compared byte for byte with the local prototype. The existing app, its game logic and the installed phone build are unchanged.

For a physical iPhone or Apple TV, select your own signing team in Xcode. The repository contains the 17 current resources. No external scan archive or texture download is required for ordinary play.
