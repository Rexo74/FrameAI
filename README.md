Here is the complete, ready-to-paste `README.md` text with everything formatted cleanly in one block:

```markdown
# FrameAI - Composition Analysis Camera App

A SwiftUI iOS camera app that provides real-time photo composition analysis using Apple's `FoundationModels` (iOS 27+) and Google Gemini Vision API (`gemini-3.5-flash-lite`).

## Project Structure

```text
FrameAI/
├── FrameAI.xcodeproj/              # Xcode project file (do not modify)
├── FrameAI/                        # Swift source files
│   ├── FrameAIApp.swift            # App entry point
│   ├── ContentView.swift           # Main app view with camera integration
│   ├── CameraView.swift            # Camera UI and control deck
│   ├── CameraManager.swift         # AVCaptureSession & photo capture manager
│   ├── CameraPreviewView.swift     # UIViewRepresentable for AVCaptureVideoPreviewLayer
│   ├── VisionAnalyzer.swift        # AI composition analysis service
│   ├── CompositionFeedback.swift   # On-device AI model conformance
│   ├── VisionAnalysisResult.swift  # API response model
│   ├── NormalizedRect.swift        # Normalized rectangle utilities
│   ├── FramingHUDView.swift        # On-screen composition guidance
│   ├── CompositionGrid.swift       # Rule of Thirds, Golden Spiral, Center Symmetry grids
│   └── SettingsView.swift          # User settings and API configuration
├── Info.plist                      # App configuration with permissions
└── README.md                       # This file

```

## Swift Files

| File | Purpose |
| --- | --- |
| `FrameAIApp.swift` | Main app entry point |
| `ContentView.swift` | Camera view container with permission handling |
| `CameraView.swift` | Full camera UI including viewfinder glow, grids, and controls |
| `CameraManager.swift` | `AVCaptureSession` management, photo capture, `CoreMotion` level |
| `CameraPreviewView.swift` | Preview layer wrapper for SwiftUI |
| `VisionAnalyzer.swift` | AI analysis engine (Apple Intelligence + Gemini fallback) |
| `CompositionFeedback.swift` | Model for Apple `FoundationModels` `@Generable` conformance |
| `VisionAnalysisResult.swift` | Gemini API response model |
| `NormalizedRect.swift` | Normalized coordinate utilities |
| `FramingHUDView.swift` | Framing guides, toast notifications, edge glow |
| `CompositionGrid.swift` | Composition overlay grids |
| `SettingsView.swift` | API key storage, scan interval, engine toggle |

## Key Features

* **Hybrid AI Composition Engine:** Uses on-device Apple Intelligence (`FoundationModels`) on supported iOS 27+ hardware with automatic fallback and API key rotation for `gemini-3.5-flash-lite`.
* **Live Camera & Horizon Leveler:** Thread-safe `AVCaptureSession` pipeline paired with `CoreMotion` leveling, haptic alignment lock, shutter flash feedback, and auto-dismissing `"Saved to Photos"` toast.
* **Viewfinder Overlays & Controls:** Switchable Rule of Thirds, Golden Spiral, and Center Symmetry grids, tap-to-focus/subject locking, aspect ratio controls, and configurable auto-scan intervals.

## Prerequisites

* Xcode 27+ (for iOS 27 SDK and `FoundationModels` framework)
* iOS 27+ device (iPhone 16 Pro recommended for Apple Intelligence)
* Apple ID for personal team signing

## Getting Started

### 1. Open the Project

1. Launch Xcode 27
2. Select **File > Open...**
3. Navigate to `FrameAI/FrameAI.xcodeproj` and click **Open**

### 2. Add Swift Files to Target (if prompted)

If Xcode reports missing files:

1. In the Project Navigator, right-click the `FrameAI` folder
2. Select **Add Files to "FrameAI"...**
3. Select all `.swift` files from `FrameAI/FrameAI/`
4. Ensure **Copy items if needed** is unchecked
5. Verify the **FrameAI** target is checked
6. Click **Add**

### 3. Configure Signing

1. In the Xcode menu, select **Product > Scheme > FrameAI**
2. Go to the **Signing & Capabilities** tab
3. Select your Personal Team from the Apple ID dropdown
4. Ensure **Automatically manage signing** is enabled

### 4. Build and Run

1. Connect your iPhone (iOS 27+) via USB
2. Select your device from the toolbar scheme selector
3. Press **⌘R** or click the **Play** button

## Configuration

### Gemini API Key

1. Open **Settings** within the app (gear icon)
2. Paste your Gemini API key(s) in the field (comma-separated for automatic HTTP 429 key rotation)
3. Get your API key at [Google AI Studio](https://aistudio.google.com)

### On-Device AI Preference

The app prefers Apple Intelligence by default when available:

* Toggle **Prefer On-Device Apple AI** in Settings
* Check **Engine Status** to verify iOS 27+ `FoundationModels` availability

## Saved Photos & Permissions

Photos captured with the shutter button are saved directly to the iOS Photo Library. `Info.plist` includes:

* `NSCameraUsageDescription`: `"FrameAI needs camera access to analyze photo composition in real time."`
* `NSPhotoLibraryAddUsageDescription`: `"FrameAI saves captured photos to your Photo Library for composition review."`

## Deployment Notes

* Framework dependencies are handled automatically by Xcode
* No manual modifications to `project.pbxproj` are needed
* For App Store distribution, configure appropriate bundle identifiers and provisioning

```

```