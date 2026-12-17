# FrameAI Repository Audit

Audit branch: `ci/full-audit-repair`

Repository: `Rexo74/FrameAI`

## Executive status

The repair branch contains project, source, documentation, and CI changes. The source tree passes repository-level structural checks. No Apple-platform build has been run from this environment. A successful `xcodebuild`, archive, signed export, or iPhone installation is therefore not claimed.

The original `xcodebuild -list` property-list failure is an OpenStep project-file parsing failure. Xcode reads `project.pbxproj` as an OpenStep property list, not as JSON. In the earlier damaged project revision, the project structure contained malformed brace/identifier syntax. The parser rejected the project before it could enumerate schemes or targets. The current repair branch has a valid UTF-8 OpenStep header, 39 unique PBX object definitions, complete source references, and a shared scheme. Codemagic now runs `xcodebuild -list` and `plutil -lint` before compilation to verify this on macOS.

## Blockers addressed

### Project and build configuration

- Kept the actual property-list path at repository root: `Info.plist`.
- Kept `INFOPLIST_FILE = Info.plist` in the target build settings.
- Preserved `PRODUCT_BUNDLE_IDENTIFIER = com.frameai.FrameAI`.
- Preserved `PRODUCT_NAME = $(TARGET_NAME)`, avoiding the earlier empty-name output collision that produced `.app`.
- Kept iOS deployment target at 17.0 and Swift language mode at 5.0.
- Kept `iphoneos` and `iphonesimulator` in supported platforms.
- Checked all 12 Swift source names against the target's `PBXSourcesBuildPhase`. Every source appears once. No tracked Swift file is omitted.
- Checked PBX object definitions for duplicate 24-character hexadecimal IDs. No duplicate object definitions remain.
- Added a shared `FrameAI` Xcode scheme with the target's current blueprint ID.
- Removed app-icon and global-accent asset compiler settings because no asset catalog exists in the repository. This prevents references to absent asset catalog entries. The app still needs an AppIcon asset before release distribution.

### Swift source fixes

- Repaired 60 literal escaped quote sequences in `FrameAI/CompositionGrid.swift`. These were outside string literals and made the Swift source invalid.
- Added `Equatable` conformance to `VisionAnalysisResult` and `NormalizedRect`. SwiftUI observes the full optional result in `FramingHUDView` using an `onChange` overload which requires an Equatable value.
- Corrected the Foundation Models image path to create a `CGImage`, construct an image `Attachment`, and pass it through the generation prompt builder.
- Fixed image resizing. The previous renderer requested a 512-pixel output rectangle from the original unscaled image, which cropped the frame rather than scaling the full frame.
- Added explicit optional handling for the preview layer instead of a force cast.
- Updated the preview-layer call site for the optional layer property.

### Camera and runtime safety

- Moved capture-session configuration, start, stop, and camera input switching onto the dedicated session queue.
- Returned published session-state mutations to the main actor.
- Added guards against duplicate session configuration.
- Implemented front/back wide-camera switching and added a camera-switch control in the HUD.
- Added a thread-safe frame-analysis gate. The sample-buffer delegate stores the latest frame and schedules analysis only while auto-scan is enabled, with a dispatch interval cap.
- Tied CoreMotion updates to the camera-session lifecycle and camera start/stop to SwiftUI scene-phase changes.
- Removed the actor-isolated cleanup call from the camera manager deinitializer.
- Replaced the photo-crop path with a renderer crop in UIImage point coordinates, preserving UIImage scale and orientation.

### API-key handling

- Moved the active Gemini API key from `UserDefaults` into Keychain.
- Added migration from the existing `geminiAPIKey` UserDefaults value on first Keychain read.
- Removed the unused comma-separated multi-key path that read extra API keys from plaintext UserDefaults.
- Kept the API key in the `x-goog-api-key` request header, not the URL.
- Changed the key-test request to the configured Gemini 3.5 Flash-Lite model and made its status reporting distinguish success from HTTP failure.

## Warnings and remaining scope

- No `Assets.xcassets`, app icon, or accent-color asset exists. Add these before distributing the app.
- The camera currently starts with the rear wide camera and switches between front and back wide cameras. Per-lens selection, optical zoom UI, tap-to-focus, and exposure controls are not implemented.
- `VisionAnalyzer.swift` does not currently issue Vision framework detection requests. The composition overlay is SwiftUI drawing, not Vision subject detection.
- The Gemini response includes subject and target boxes from the remote model. The Foundation Models path currently supplies a generic central box, not a detected subject rectangle.
- CoreMotion supplies the level indicator. It does not infer scene geometry or composition.
- Gemini API keys are user-provided client credentials. Keychain protects local storage, but a client app is not a safe place for a shared service-wide secret. A production multi-user service should proxy requests through a controlled backend.
- The Foundation Models path requires an OS and SDK which expose Foundation Models. The app guards this path and falls back to Gemini when unavailable.
- No unit-test target is present.
- The preview output's video connection is set to portrait. Landscape capture/orientation behavior needs device testing.
- Camera-session concurrency and device behavior still need runtime validation on a physical iPhone.
- The project has no entitlements file or xcconfig. No extra entitlements are required for the currently implemented camera, photo-add, and motion features.

## Privacy descriptions

Root `Info.plist` contains `NSCameraUsageDescription` and `NSPhotoLibraryAddUsageDescription`. The app uses Photos add-only authorization. It does not request read access to the full photo library. CoreMotion does not require an iOS privacy usage-description key.

## Codemagic workflows

### `frameai-ios`

This workflow checks the Xcode version, lists the project scheme, lints the project and app property lists, lints the shared scheme XML, builds an unsigned iPhone app, verifies the app bundle and bundle identifier, and archives build logs as artifacts.

The resulting `FrameAI.app` is unsigned and is only a build-validation artifact. It is not installable on a physical iPhone.

### `frameai-ios-development-ipa`

This workflow applies a development provisioning profile and exports a signed IPA using Codemagic's `xcode-project use-profiles` and `xcode-project build-ipa` commands.

Before running it, add a matching Apple Development certificate and development provisioning profile to Codemagic Code signing identities. The profile must match `com.frameai.FrameAI` and include the iPhone's registered device. Codemagic's managed signing setup requires Apple Developer Program membership. A free Personal Team configured inside Xcode is a different signing path and is not configured by these cloud workflows.

Do not place certificates, private keys, provisioning profiles, or App Store Connect API private keys in Git.

## Verification checklist

Run the unsigned workflow first.

Expected checks:

1. `xcodebuild -list -project FrameAI.xcodeproj` lists the shared `FrameAI` scheme.
2. `plutil -lint FrameAI.xcodeproj/project.pbxproj` succeeds.
3. `plutil -lint Info.plist` succeeds.
4. `xmllint --noout FrameAI.xcodeproj/xcshareddata/xcschemes/FrameAI.xcscheme` succeeds.
5. The Release product exists at `build/DerivedData/Build/Products/Release-iphoneos/FrameAI.app`.
6. The built app plist reports `com.frameai.FrameAI`.
7. Review the full Xcode build log for Swift warnings and errors.

For a signed device build, configure the development signing identities first, then select `frameai-ios-development-ipa`. Confirm the `.ipa` artifact exists and test it on the registered iPhone.

## Local command references

Unsigned build:

```sh
xcodebuild -list -project FrameAI.xcodeproj

xcodebuild \
  -project FrameAI.xcodeproj \
  -scheme FrameAI \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Signed Codemagic export:

```sh
xcode-project use-profiles --project FrameAI.xcodeproj
xcode-project build-ipa --project FrameAI.xcodeproj --scheme FrameAI
```

## Validation limits

The structural audit checked the tracked file tree, Swift delimiter balance, escaped quotes, UTF-8 BOMs, duplicate top-level type declarations, force-cast/force-try/fatal-error patterns, duplicate PBX object definitions, target source membership, missing source membership, and the presence of asset, entitlement, and xcconfig files.

This structural pass is not a Swift compiler run. The current execution environment does not include macOS, Xcode, AVFoundation, SwiftUI, Vision, CoreMotion, or the iOS SDK. Codemagic must perform the authoritative project parse, compile, archive, and signed export.

## Simulated compiler pass

A separate line-by-line repository inspection and simulated compiler report is available in [`SIMULATED_COMPILER_REPORT.md`](SIMULATED_COMPILER_REPORT.md). It records all 12 inspected Swift files, cross-file declaration tracing, PBX/source membership checks, API/actor-isolation uncertainties, and the exact macOS/device checks still pending. This is not a real `swiftc` or `xcodebuild` result.
