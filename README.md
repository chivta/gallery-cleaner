# GalleryCleaner

Personal iPhone app for cleaning the photo library, Tinder-style: swipe right to keep, swipe left to queue for deletion. Not intended for App Store publication.

## Features

- Home screen ranks months by photo count — the most cluttered periods first.
- Photos grouped month → day → *moment* (consecutive shots taken less than 3 minutes apart).
- Moment groups render as one scrollable card: scroll through the near-duplicates, tap the best ones to keep, delete the rest in one action.
- Progress bar at the bottom of the swipe session.
- Deletions are queued and executed as a single batch (`PHAssetChangeRequest.deleteAssets`) after review — one iOS confirmation dialog per session. Deleted photos go to the system "Recently Deleted" album (30-day safety net).
- UI in English and Ukrainian; every string lives in the single translation map `App/Localization/L10n.swift`.

## Structure

| Path | Layer |
|---|---|
| `GalleryCore/` | Pure-domain SPM package: models + `GroupingEngine`. No UIKit/PhotoKit. Unit-testable with `swift test` (no Xcode required). |
| `App/Support/Contracts.swift` | Consumer-owned protocols (`PhotoSourcing`, `ReviewStoring`) and typed errors. Frozen API between layers. |
| `App/Services/` | PhotoKit adapter and JSON-backed review store satisfying the contracts. |
| `App/ViewModels/`, `App/Views/` | SwiftUI delivery layer. Explicit wiring in `AppContainer` — no DI framework. |
| `project.yml` | XcodeGen spec. The `.xcodeproj` is generated, not committed. |

## Build

```sh
# Domain tests (no Xcode needed):
cd GalleryCore && swift test

# Generate the Xcode project:
brew install xcodegen   # once
xcodegen generate
open GalleryCleaner.xcodeproj
```

Requires Xcode 15+ for building the app itself. Signing: automatic, free personal team — open the project, select your team once (or set `DEVELOPMENT_TEAM` in `project.yml`). On a free account the app re-provisions every 7 days.

## Simulator testing

Seed the simulator library with burst-like photos to exercise moment grouping:

```sh
xcrun simctl addmedia booted path/to/photos/*.jpg
```
