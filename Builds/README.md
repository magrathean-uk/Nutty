# Build the prototype locally

Open [Nutty.xcodeproj](../Game/Nutty.xcodeproj) in Xcode. Choose `NuttyMac` on an Apple silicon Mac, `Nutty` for iPhone or `NuttyTV` for Apple TV. Select a signing team for a physical iPhone or Apple TV. The [17 current resources](../Captures/Measurements/Wind/resources.sha256) are included. No external scan archives or texture packs are required.

[How to play](../Game/Gameplay.md) · [Watch the current climb](../Captures/Previews/README.md) · [Recorded checks](../Game/CHECKPOINT.md)

## Local build evidence for the earlier wind build

The archived app predates the Swift 6 language migration and the Metal 4 comparison. Build from source for the current two-library bundle check.

The [ZIP checksum](checksums.sha256) identifies a local Apple silicon development build in the [working archive](../Materials/Inventory/README.md). No app binary is distributed here. For that local copy, run `shasum -a 256 -c checksums.sha256` in this folder with the ZIP alongside the checksum.

The local ZIP omits debug paths and Finder metadata. Its freshly extracted bundle passed the strict code signature check. All 33 non-debug Mach-O sections and every resource matched the original prototype byte for byte. This test build has an ad hoc signature and no Developer ID notarisation.
