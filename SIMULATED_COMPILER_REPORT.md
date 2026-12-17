# FrameAI Simulated Swift Compiler and Xcode Project Audit

Repository: `Rexo74/FrameAI`  
Audit branch: `ci/full-audit-repair`  
Scope: all tracked files in the branch as inspected on 2026-12-18.

## Execution boundary

This is a repository inspection and simulated compiler pass. The environment has no macOS host, Xcode, `xcodebuild`, `swiftc`, iOS SDK, AVFoundation runtime, or physical iPhone connection.

No Swift compilation, Xcode project parsing by Apple's parser, linking, archive, IPA export, signing, installation, or runtime test has been performed here. The Codemagic result for the current PR head remains unknown until a workflow runs.

Static checks can catch source structure, path, duplicate-entry, and configuration mistakes. They cannot prove Swift type-checking, Apple SDK API availability, linker behavior, signing, or camera hardware behavior.

## 1. Prior build failure diagnosis

There were two distinct failures in the project's history.

### Original `xcodebuild -list` property-list failure

The original `NSCocoaErrorDomain Code=3840` / exit 74 message indicates Xcode could not parse `FrameAI.xcodeproj/project.pbxproj` as an OpenStep property list. It is not a JSON project file. The earlier damaged revision contained malformed project-file structure, so Xcode failed before it could enumerate targets and schemes.

The repair branch now has the OpenStep UTF-8 header, balanced project structure, 39 commented PBX object definitions with unique 24-character hexadecimal IDs, a root `Info.plist` reference, and a shared `FrameAI` scheme. The authoritative parser check is still `xcodebuild -list` on macOS. Codemagic runs this before the build.

### Later duplicate `.app` output

A later build reached compilation and failed with `Multiple commands produce .../.app`. The target had an empty `PRODUCT_NAME`. The project now sets `PRODUCT_NAME = "$(TARGET_NAME)"`, so the expected product name is `FrameAI.app`.

Do not treat these as the same failure.

## 2. Simulated compiler pass

### Lexing and source structure

All 12 tracked Swift files were fetched and inspected. A delimiter scan found no unmatched braces, parentheses, or brackets. No UTF-8 BOM, escaped-quote residue, TODO/FIXME marker, `try!`, `as!`, or `fatalError` pattern was found in the source scan.

The source files are:

| File | Lines | Main declarations |
|---|---:|---|
| `CameraManager.swift` | 525 | CameraManager, FrameAnalysisGate, LatestPixelBufferStore, PixelBufferTransfer, CameraFrameDelegate |
| `CameraPreviewView.swift` | 81 | CameraPreviewView, PreviewView |
| `CameraView.swift` | 410 | CameraView and camera HUD/control views |
| `CompositionFeedback.swift` | 18 | CompositionFeedback |
| `CompositionGrid.swift` | 487 | Grid modes, grid overlays, PermissionView |
| `ContentView.swift` | 76 | ContentView |
| `FrameAIApp.swift` | 11 | FrameAIApp |
| `FramingHUDView.swift` | 413 | Framing HUD and overlay components |
| `NormalizedRect.swift` | 11 | NormalizedRect |
| `SettingsView.swift` | 351 | SettingsView, ToggleRow, AspectRatio, APIKeyStore |
| `VisionAnalysisResult.swift` | 20 | VisionAnalysisResult |
| `VisionAnalyzer.swift` | 349 | VisionAnalyzer, Gemini request/response models, errors |

There is one `@main` app entry point: `FrameAIApp`. Repeated names such as `CodingKeys`, `Content`, and `Part` are nested types inside separate parent types, not duplicate top-level declarations.

Explicit UIKit imports were added to `ContentView.swift` and `CameraPreviewView.swift`. `VisionAnalysisResult.swift` now imports Foundation directly for Codable model declarations.

### Cross-file type and protocol tracing

- `ContentView` owns `CameraManager` and `VisionAnalyzer` as observable state objects.
- `CameraView` consumes those observable objects and passes `VisionAnalysisResult` into `FramingHUDView`.
- `VisionAnalysisResult` and `NormalizedRect` both conform to Codable, Sendable, and Equatable. This supports the current model use and SwiftUI change observation.
- `AspectRatio` is declared once in `SettingsView.swift` and is shared by camera and settings views.
- `CompositionGridMode` is declared once in `CompositionGrid.swift`.
- `APIKeyStore` is declared in `SettingsView.swift` and used by `VisionAnalyzer.swift`. Both files are included in the target.
- `CameraManager` conforms to `AVCapturePhotoCaptureDelegate`. Its photo callback is marked `nonisolated` and hops to MainActor before updating published UI state.
- The video sample-buffer delegate is a separate `CameraFrameDelegate`, not the MainActor camera manager.
- The Gemini request and response Codable models are private nested declarations in `VisionAnalyzer.swift`.

These are source-level traces, not the Swift compiler's type checker. Generic overload selection, SDK protocol annotations, and inferred actor isolation remain unconfirmed until Xcode compiles the target.

### Apple SDK API checks requiring real compilation

The following API surfaces need confirmation against the exact Xcode SDK selected by Codemagic:

1. Foundation Models: `SystemLanguageModel.default.isAvailable`, `Attachment(cgImage, orientation:)`, `LanguageModelSession`, and the `respond(generating:)` prompt-builder closure. These APIs are conditionally compiled and availability guarded, but their exact initializer and overload signatures must be validated by the selected SDK.
2. AVFoundation delegate isolation: confirm the SDK's `AVCapturePhotoCaptureDelegate` callback annotations match the explicit `nonisolated` witness.
3. AVFoundation capture settings: high-resolution capture and quality-prioritization properties may emit deprecation diagnostics depending on SDK version.
4. CoreMotion callback isolation and the `CMMotionManager` lifecycle need runtime testing.
5. SwiftUI result-builder type checking across the larger camera and HUD view bodies needs a real compile. Delimiter balance does not prove result-builder type inference succeeds.

The target currently uses Swift language mode `5.0`, not Swift 6 language mode. A successful Swift 5 mode build would not prove the code is clean under Swift 6 strict concurrency.

## 3. Project structure and build phases

- The project file begins with `// !$*UTF8*$!`.
- Static inspection found 39 commented PBX object definitions, all with unique 24-character hexadecimal IDs.
- The target contains 12 Swift source build entries. Every tracked Swift file appears exactly once.
- The Resources build phase is empty. There is no asset catalog or other resource directory in the repository.
- The shared scheme exists at `FrameAI.xcodeproj/xcshareddata/xcschemes/FrameAI.xcscheme`.
- The target points to root `Info.plist`, matching the repository path.
- The bundle identifier is `com.frameai.FrameAI`.
- The deployment target is iOS 17.0.
- Supported platforms are `iphoneos` and `iphonesimulator`.
- `PRODUCT_NAME` is `$(TARGET_NAME)`.
- Debug and Release use automatic signing with an empty Development Team. This permits unsigned build validation when `CODE_SIGNING_ALLOWED=NO`; it does not produce a device-installable app.

## 4. Plist, permissions, resources, and configuration

The app's plist is `Info.plist` at repository root, not `FrameAI/Info.plist`.

It contains:
- `NSCameraUsageDescription`, required for camera access.
- `NSPhotoLibraryAddUsageDescription`, appropriate for Photos add-only access.
- Portrait and landscape orientation declarations.
- A launch-screen dictionary.

The code requests Photos authorization with `.addOnly`, so a full photo-library read usage description is not required for the current behavior. CoreMotion does not require an iOS motion usage-description key.

No entitlements file or xcconfig is present. No additional entitlements are required for the currently implemented camera, add-only photo saving, and motion functions.

There is no `Assets.xcassets` or AppIcon asset. The current project avoids referencing a nonexistent asset catalog, so this is a distribution polish item rather than a known source compile blocker.

## 5. Secrets and API configuration

No literal Gemini API key or signing credential was found in the inspected tracked source. The user enters a Gemini key in Settings. `APIKeyStore` stores it in Keychain and migrates the previous UserDefaults value once. Requests send the key in the `x-goog-api-key` header rather than in the URL.

Keychain protects the locally stored key. It does not make a client-side API key a server-side secret. Do not commit real keys, certificates, private keys, provisioning profiles, or App Store Connect private keys. Do not print them in Codemagic logs. A production shared service should proxy Gemini requests through a backend.

## 6. Runtime and camera pipeline review

### Improvements present

- Session configuration and start/stop operations use a dedicated serial session queue.
- UI-published session state is updated on MainActor.
- Session setup has an in-progress guard.
- Late camera frames are discarded by AVFoundation.
- Frame analysis is gated and rate-limited.
- The sample-buffer delegate is separate from the MainActor manager.
- Latest pixel-buffer access is protected by a lock.
- Front/back wide-camera switching is implemented.
- CoreMotion updates start with the running session and stop with it.
- The root view stops capture when the app becomes inactive/background and restarts it when the app returns active.
- Photo data is extracted in the delegate before the main-actor hop.
- Image crop bounds are checked before rendering.
- Preview-layer access uses optional casting rather than a force cast.

### Remaining runtime risks

- `CameraFrameDelegate`, `PixelBufferTransfer`, and the pixel-buffer store use `@unchecked Sendable`. This is a deliberate manual concurrency assertion. Runtime stress testing is required to validate the buffer lifetime and cross-actor transfer assumptions.
- Camera teardown is tied to SwiftUI scene-phase changes. The manager no longer calls an actor-isolated method from `deinit`. Session setup can still race a rapid background transition, so test permission prompts and app backgrounding during initial camera setup.
- Camera setup failure, permission changes while the app is backgrounded, repeated start/stop, and camera switching during capture need device tests.
- The video data output connection is set to portrait. Landscape orientation needs device verification.
- Only front/back wide cameras are selected. Per-lens selection, zoom, tap-to-focus, and exposure controls are not implemented.
- The current VisionAnalyzer does not import or issue Vision framework detection requests. The product's planned Vision subject/saliency/rectangle analysis is not implemented.
- The Apple Foundation Models path currently supplies a generic central subject rectangle. It does not detect a real subject box.
- CoreMotion provides roll/level feedback, not scene geometry or composition detection.
- The app has no unit-test target.

## 7. Severity report

### Blockers addressed in the repair branch

- Earlier malformed project-file structure.
- Empty product name causing duplicate `.app` output.
- Missing Swift source target membership.
- Invalid escaped quotes in CompositionGrid.
- Missing Equatable conformance for result models.
- Camera preview force cast.
- MainActor manager removed from the sample-buffer delegate role.
- Missing explicit UIKit imports in UIKit-facing views.

### Warnings requiring a real SDK build or device test

- Foundation Models initializer and overload signatures.
- SwiftUI result-builder type inference.
- AVFoundation protocol actor annotations and deprecation diagnostics.
- Swift concurrency diagnostics around teardown and unchecked Sendable wrappers.
- Camera lifecycle and landscape behavior.
- Signed export and provisioning configuration.

### Polish and incomplete product scope

- Add AppIcon and asset catalog.
- Add Vision-based subject detection.
- Add lens selection, zoom, tap-to-focus, and exposure UI.
- Add unit tests and camera lifecycle tests.
- Consider a backend for shared Gemini credentials.

## 8. Codemagic commands and workflow

The repository's `codemagic.yaml` defines:

- `frameai-ios`: project listing, plist/scheme linting, unsigned Release build, app-bundle and bundle-ID checks, and log artifacts.
- `frameai-ios-development-ipa`: development profile application, archive/export, and IPA artifact collection.

Run the unsigned workflow first. Its essential commands are:

```sh
xcodebuild -version
xcodebuild -list -project FrameAI.xcodeproj
plutil -lint FrameAI.xcodeproj/project.pbxproj
plutil -lint Info.plist
xmllint --noout FrameAI.xcodeproj/xcshareddata/xcschemes/FrameAI.xcscheme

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

Expected unsigned product:

`build/DerivedData/Build/Products/Release-iphoneos/FrameAI.app`

For an IPA, configure a matching Apple Development certificate and development provisioning profile in Codemagic, then run `frameai-ios-development-ipa`. The profile must match `com.frameai.FrameAI` and include the test iPhone's registered device. The workflow does not create Apple signing credentials automatically.

An unsigned `.app` is not installable on a physical iPhone. A successful signed IPA export still needs installation and camera/Photos/Motion testing on the iPhone 16 Pro.

## 9. Final verification status

| Check | Status |
|---|---|
| All tracked Swift files inspected | Complete |
| Delimiter and source-text checks | Passed |
| Source target membership | 12 of 12, once each |
| PBX object IDs | 39 definitions, 39 unique |
| Shared scheme and root plist references | Present |
| Swift type checking | Not run |
| `xcodebuild -list` on macOS | Pending |
| Unsigned Release build | Pending |
| Archive and IPA export | Pending |
| Code signing and provisioning | Pending |
| iPhone 16 Pro installation | Pending |
| Runtime camera/Photos/CoreMotion tests | Pending |

The branch is structurally prepared for Codemagic validation. It is not certified buildable until the actual macOS workflow passes.
