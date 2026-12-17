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

The standard Codemagic workflow disables code signing. Its `.app` artifact is useful for build verification, but it is not installable on a physical iPhone.

An installable development IPA requires a matching Apple development certificate, provisioning profile, bundle identifier, and registered device. The project bundle identifier is `com.frameai.FrameAI`. The team ID is intentionally unset in the repository. Do not commit certificates, private keys, provisioning profiles, or App Store Connect API private keys.

Codemagic's managed iOS signing workflow uses uploaded signing identities or Apple Developer Portal integration. Its documented automatic signing setup requires Apple Developer Program membership and signing files that match the bundle identifier. A free Personal Team created through Xcode is a different signing path and is not configured by this unsigned workflow.

## Gemini configuration

Enter your Gemini API key in the app's Settings screen. The app sends the key in the `x-goog-api-key` request header. It does not store a key in the source tree or build settings.

Current implementation stores the entered key in `UserDefaults`. This is acceptable only as a prototype convenience. Move the value to Keychain before distributing the app to other people. Never paste a real key into source files, commit history, build arguments, or CI logs.

The configured model ID is `gemini-3.5-flash-lite`. The current implementation uses the GenerateContent REST endpoint.

## Current implementation boundaries

- The project has no asset catalog or app icon yet. Add a valid AppIcon asset before distribution.
- The camera manager currently configures the rear wide camera. Front/back switching, lens selection, optical zoom, and exposure controls are not implemented.
- Composition overlays are rendered in SwiftUI. The project does not currently issue Vision framework detection requests.
- Gemini returns composition coordinates. The Foundation Models path currently returns a generic central subject region, not a detected subject bounding box.
- CoreMotion drives the level indicator. Device motion is not used to infer image composition.

These limits are documented so the UI and project description do not imply capabilities the current source does not implement.
