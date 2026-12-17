# FrameAI

FrameAI is a native SwiftUI camera assistant for composing photographs. It provides a live AVFoundation preview, composition overlays, a device-level indicator, manual and automatic analysis modes, photo capture, and composition feedback.

## Project layout

```text
FrameAI/
├── FrameAI.xcodeproj/
│   ├── project.pbxproj
│   └── xcshareddata/xcschemes/FrameAI.xcscheme
├── FrameAI/
│   ├── FrameAIApp.swift
│   ├── ContentView.swift
│   ├── CameraView.swift
│   ├── CameraManager.swift
│   ├── CameraPreviewView.swift
│   ├── VisionAnalyzer.swift
│   ├── VisionAnalysisResult.swift
│   ├── CompositionFeedback.swift
│   ├── NormalizedRect.swift
│   ├── FramingHUDView.swift
│   ├── CompositionGrid.swift
│   └── SettingsView.swift
├── Info.plist
└── codemagic.yaml
```

The app's property list is at the repository root. The Xcode target references `Info.plist` directly. Do not create a second copy under `FrameAI/`.

## Requirements

- Xcode with an iOS SDK that supports the Swift APIs used by the project.
- iOS 17.0 or later for the base camera app.
- iOS 27.0 or later for the optional Foundation Models path. The app checks framework availability and falls back to Gemini.
- Camera permission for live preview and capture.
- Photo Library add permission to save captured images.

The project uses Swift language mode 5.0. The compiler version comes from the selected Xcode installation.

## Build locally

From the repository root:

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

The unsigned app output is:

```text
build/DerivedData/Build/Products/Release-iphoneos/FrameAI.app
```

The Codemagic workflow runs the same project listing and unsigned build checks. It saves the Xcode version, scheme listing, and build log under `build/ci-logs/`.

## Device installation and signing

The `frameai-ios` Codemagic workflow disables code signing. Its `.app` artifact is for build verification and is not installable on a physical iPhone.

The optional `frameai-ios-development-ipa` workflow archives and exports a signed development IPA. Before selecting it in Codemagic, add an Apple Development certificate and a development provisioning profile for `com.frameai.FrameAI` to the team's Code signing identities. The profile must include the iPhone's registered device identifier. The workflow runs `xcode-project use-profiles` before `xcode-project build-ipa`.

Codemagic's managed signing setup requires Apple Developer Program membership and matching signing files. A free Personal Team created through Xcode is a different signing path and is not configured by these Codemagic workflows. Personal Team signing is performed through Xcode on a Mac and is not an unsigned-cloud-build feature. The project team ID remains unset so no personal or organization team is hardcoded.

Do not commit certificates, private keys, provisioning profiles, or App Store Connect API private keys.

## Gemini configuration

Enter your Gemini API key in the app's Settings screen. The app sends the key in the `x-goog-api-key` request header. It does not store a key in the source tree or build settings.

The app stores the entered key in the iOS Keychain. Existing values from the earlier `UserDefaults` setting migrate to Keychain on first read. Never paste a real key into source files, commit history, build arguments, or CI logs.

The configured model ID is `gemini-3.5-flash-lite`. The current implementation uses the GenerateContent REST endpoint.

## Current implementation boundaries

- The project has no asset catalog or app icon yet. Add a valid AppIcon asset before distribution.
- The camera manager configures the rear wide camera by default and supports front/back switching. Lens selection, optical zoom, tap-to-focus, and exposure controls are not implemented.
- Composition overlays are rendered in SwiftUI. The project does not currently issue Vision framework detection requests.
- Gemini returns composition coordinates. The Foundation Models path currently returns a generic central subject region, not a detected subject bounding box.
- CoreMotion drives the level indicator. Device motion is not used to infer image composition.

These limits are documented so the UI and project description do not imply capabilities the current source does not implement.
