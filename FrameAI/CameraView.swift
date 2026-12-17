import SwiftUI
import AVFoundation
import UIKit

// MARK: - Camera View (Main Camera UI)

struct CameraView: View {
    @ObservedObject var cameraManager: CameraManager
    @ObservedObject var visionAnalyzer: VisionAnalyzer
    @Binding var gridMode: CompositionGridMode
    @Binding var showGridSelector: Bool
    @Binding var aspectRatio: AspectRatio
    @Binding var showPhotoThumbnail: Bool
    @Binding var thumbnailImage: UIImage?
    
    @State private var showSettings = false
    @State private var lastManualAnalyzeTime: Date = .distantPast
    @State private var showFlash = false
    @State private var lastIsWellComposed = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Group {
                    if let session = cameraManager.session {
                        CameraPreviewView(session: session, aspectRatio: aspectRatio)
                    } else {
                        Color.black
                    }
                }
                    .ignoresSafeArea()
                
                // Viewfinder framing lock glow
                if visionAnalyzer.lastResult?.isAligned == true {
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(Color.green, lineWidth: 4)
                        .shadow(color: Color.green.opacity(0.6), radius: 12)
                        .padding(4)
                        .transition(.opacity.combined(with: .scale))
                        .animation(.easeInOut(duration: 0.5), value: visionAnalyzer.lastResult?.isAligned)
                }
                
                if gridMode != .off {
                    CompositionGridOverlay(mode: gridMode)
                        .ignoresSafeArea()
                }
                
                if let result = visionAnalyzer.lastResult {
                    FramingHUDView(
                        result: result,
                        geometry: geometry,
                        isLocked: cameraManager.isSubjectLocked,
                        lockedSubjectBox: cameraManager.lockedSubjectBox,
                        activeEngine: visionAnalyzer.activeEngine,
                        cameraManager: cameraManager,
                        onTap: { location in
                            let normalized = CGPoint(
                                x: location.x / geometry.size.width,
                                y: location.y / geometry.size.height
                            )
                            cameraManager.lockSubject(at: normalized, currentSubjectBox: result.subjectBox)
                        }
                    )
                }
                
                // Shutter flash overlay
                Color.white
                    .opacity(showFlash ? 0.8 : 0)
                    .ignoresSafeArea()
                    .animation(.easeOut(duration: 0.12), value: showFlash)
                    .allowsHitTesting(false)
                
                VStack {
                    HStack {
                        Button(action: { showSettings = true }) {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 22, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(12)
                                .background(Circle().fill(.ultraThinMaterial).shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 2))
                        }
                        .padding(.leading, 16).padding(.top, 50)
                        
                        Spacer()
                        
                        HStack(spacing: 8) {
                            LevelIndicator(isLevel: cameraManager.isLevel)
                            if visionAnalyzer.isOffline { OfflineBadge() }
                            if cameraManager.autoScanEnabled { AutoScanBadge() }

                            Button(action: { cameraManager.switchCamera() }) {
                                Image(systemName: "camera.rotate")
                                    .font(.system(size: 18, weight: .medium))
                                    .foregroundStyle(.white)
                                    .padding(10)
                                    .background(Circle().fill(.ultraThinMaterial))
                            }
                            .accessibilityLabel("Switch camera")
                        }
                        .padding(.trailing, 16).padding(.top, 50)
                    }
                    
                    Spacer()
                    
                    if let result = visionAnalyzer.lastResult {
                        GuidancePill(
                            text: result.guidance,
                            isAnalyzing: visionAnalyzer.isAnalyzing,
                            isAligned: result.isAligned,
                            activeEngine: visionAnalyzer.activeEngine
                        )
                    }
                    
                    Spacer()
                    
                    CameraControlDeck(cameraManager: cameraManager, visionAnalyzer: visionAnalyzer, gridMode: $gridMode, showGridSelector: $showGridSelector, aspectRatio: $aspectRatio, showPhotoThumbnail: $showPhotoThumbnail, thumbnailImage: $thumbnailImage, lastManualAnalyzeTime: $lastManualAnalyzeTime, showFlash: $showFlash, lastIsWellComposed: $lastIsWellComposed, visionAnalyzerResult: visionAnalyzer.lastResult)
                        .padding(.bottom, 34)
                }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
    }
}

// MARK: - Level Indicator

struct LevelIndicator: View {
    let isLevel: Bool
    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(isLevel ? Color.green : Color.orange).frame(width: 8, height: 8).shadow(color: (isLevel ? Color.green : Color.orange).opacity(0.6), radius: 4)
            Text(isLevel ? "LEVEL" : "TILT").font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(.white)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().stroke(isLevel ? Color.green.opacity(0.4) : Color.orange.opacity(0.4), lineWidth: 1)))
    }
}

// MARK: - Offline Badge

struct OfflineBadge: View {
    @State private var pulse = false
    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(Color.red).frame(width: 6, height: 6).scaleEffect(pulse ? 1.3 : 1.0)
            Text("OFFLINE").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(Color.red.opacity(0.2)).overlay(Capsule().stroke(Color.red.opacity(0.4), lineWidth: 1)))
        .onAppear { withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) { pulse = true } }
    }
}

// MARK: - Auto-Scan Badge

struct AutoScanBadge: View {
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles").font(.system(size: 10, weight: .bold)).foregroundStyle(.orange)
            Text("AUTO").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.orange)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(Color.orange.opacity(0.15)).overlay(Capsule().stroke(Color.orange.opacity(0.4), lineWidth: 1)))
    }
}

// MARK: - Camera Control Deck

struct CameraControlDeck: View {
    @ObservedObject var cameraManager: CameraManager
    @ObservedObject var visionAnalyzer: VisionAnalyzer
    @Binding var gridMode: CompositionGridMode
    @Binding var showGridSelector: Bool
    @Binding var aspectRatio: AspectRatio
    @Binding var showPhotoThumbnail: Bool
    @Binding var thumbnailImage: UIImage?
    @Binding var lastManualAnalyzeTime: Date
    @Binding var showFlash: Bool
    @Binding var lastIsWellComposed: Bool
    let visionAnalyzerResult: VisionAnalysisResult?
    
    var body: some View {
        VStack(spacing: 16) {
            if showGridSelector {
                GridModeSelector(mode: $gridMode, onDismiss: { showGridSelector = false })
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            
            HStack(spacing: 24) {
                AspectRatioPicker(selection: $aspectRatio)
                Spacer()
                ScanModeToggle(
                    isAutoScan: $cameraManager.autoScanEnabled,
                    isAnalyzing: visionAnalyzer.isAnalyzing,
                    onManualAnalyze: {
                        let now = Date()
                        if now.timeIntervalSince(lastManualAnalyzeTime) >= 0.5 {
                            lastManualAnalyzeTime = now
                            if let pixelBuffer = cameraManager.getLatestPixelBuffer() {
                                visionAnalyzer.analyzeNow(pixelBuffer: pixelBuffer)
                            }
                        }
                    }
                )
                Spacer()
                ShutterButton(
                    isCapturing: cameraManager.isCapturingPhoto,
                    showFlash: $showFlash,
                    action: { cameraManager.capturePhoto() }
                )
                .disabled(cameraManager.isCapturingPhoto)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 28).fill(.ultraThinMaterial).overlay(RoundedRectangle(cornerRadius: 28).stroke(Color.white.opacity(0.1), lineWidth: 1)).shadow(color: .black.opacity(0.3), radius: 12, x: 0, y: 6))
            .padding(.horizontal, 20)
            
            if showPhotoThumbnail {
                PhotoThumbnailView(image: thumbnailImage, onDismiss: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { showPhotoThumbnail = false }
                })
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onChange(of: visionAnalyzerResult?.isAligned) { _, newValue in
            let isWellComposed = newValue ?? false
            if isWellComposed && !lastIsWellComposed {
                // Trigger single haptic on transition false -> true
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.prepare()
                generator.impactOccurred()
            }
            lastIsWellComposed = isWellComposed
        }
    }
}

// MARK: - Grid Mode Selector

struct GridModeSelector: View {
    @Binding var mode: CompositionGridMode
    let onDismiss: () -> Void
    
    var body: some View {
        HStack(spacing: 8) {
            ForEach(CompositionGridMode.allCases) { gridMode in
                GridModeButton(mode: gridMode, isSelected: mode == gridMode, action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { mode = gridMode }
                    let generator = UIImpactFeedbackGenerator(style: .light); generator.prepare(); generator.impactOccurred()
                })
            }
            Button(action: onDismiss) {
                Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white.opacity(0.6))
                    .frame(width: 36, height: 36).background(Circle().fill(.ultraThinMaterial))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1)).shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4))
    }
}

struct GridModeButton: View {
    let mode: CompositionGridMode; let isSelected: Bool; let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: mode.icon).font(.system(size: 16, weight: .medium)).foregroundStyle(isSelected ? .orange : .white.opacity(0.7))
                Text(mode.shortName).font(.system(size: 9, weight: .medium, design: .monospaced)).foregroundStyle(isSelected ? .orange : .white.opacity(0.5))
            }
            .frame(width: 56, height: 48)
            .background(RoundedRectangle(cornerRadius: 12).fill(isSelected ? Color.orange.opacity(0.15) : Color.clear).overlay(RoundedRectangle(cornerRadius: 12).stroke(isSelected ? Color.orange.opacity(0.5) : Color.white.opacity(0.1), lineWidth: 1)))
        }.buttonStyle(.plain)
    }
}

// MARK: - Aspect Ratio Picker

struct AspectRatioPicker: View {
    @Binding var selection: AspectRatio
    var body: some View {
        HStack(spacing: 4) {
            ForEach(AspectRatio.allCases) { ratio in
                AspectRatioButton(ratio: ratio, isSelected: selection == ratio, action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { selection = ratio }
                    let generator = UIImpactFeedbackGenerator(style: .light); generator.prepare(); generator.impactOccurred()
                })
            }
        }
        .padding(4).background(Capsule().fill(Color.black.opacity(0.4)).overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1)))
    }
}

struct AspectRatioButton: View {
    let ratio: AspectRatio; let isSelected: Bool; let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(ratio.rawValue).font(.system(size: 12, weight: isSelected ? .bold : .medium, design: .monospaced)).foregroundStyle(isSelected ? .black : .white)
                .frame(width: 44, height: 32).background(Capsule().fill(isSelected ? Color.white : Color.clear))
        }.buttonStyle(.plain)
    }
}

// MARK: - Scan Mode Toggle

struct ScanModeToggle: View {
    @Binding var isAutoScan: Bool; let isAnalyzing: Bool; let onManualAnalyze: () -> Void
    var body: some View {
        VStack(spacing: 8) {
            Button(action: { withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) { isAutoScan.toggle() }; let generator = UIImpactFeedbackGenerator(style: .light); generator.prepare(); generator.impactOccurred() }) {
                HStack(spacing: 6) { Image(systemName: isAutoScan ? "sparkles" : "hand.tap").font(.system(size: 14, weight: .semibold)); Text(isAutoScan ? "AUTO" : "MANUAL").font(.system(size: 11, weight: .bold, design: .monospaced)) }
                .foregroundStyle(isAutoScan ? .orange : .cyan).padding(.horizontal, 14).padding(.vertical, 8)
                .background(Capsule().fill(isAutoScan ? Color.orange.opacity(0.15) : Color.cyan.opacity(0.15)).overlay(Capsule().stroke(isAutoScan ? Color.orange.opacity(0.5) : Color.cyan.opacity(0.5), lineWidth: 1)))
            }.buttonStyle(.plain)
            
            if !isAutoScan {
                Button(action: onManualAnalyze) {
                    HStack(spacing: 4) {
                        if isAnalyzing { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.6) }
                        else { Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .semibold)) }
                        Text(isAnalyzing ? "ANALYZING" : "ANALYZE").font(.system(size: 10, weight: .bold, design: .monospaced))
                    }
                    .foregroundStyle(.white).padding(.horizontal, 16).padding(.vertical, 8)
                    .background(Capsule().fill(isAnalyzing ? Color.gray.opacity(0.3) : Color.blue.opacity(0.3)).overlay(Capsule().stroke(isAnalyzing ? Color.gray.opacity(0.5) : Color.blue.opacity(0.5), lineWidth: 1)))
                }.buttonStyle(.plain).disabled(isAnalyzing)
            }
        }
    }
}

// MARK: - Shutter Button

struct ShutterButton: View {
    let isCapturing: Bool
    @Binding var showFlash: Bool
    let action: () -> Void
    @State private var pressScale: CGFloat = 1.0
    
    var body: some View {
        Button(action: { 
            let generator = UIImpactFeedbackGenerator(style: .heavy)
            generator.prepare()
            generator.impactOccurred()
            withAnimation(.easeOut(duration: 0.06)) { showFlash = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                withAnimation(.easeOut(duration: 0.06)) { showFlash = false }
            }
            action() 
        }) {
            ZStack {
                Circle().stroke(Color.white, lineWidth: 4).frame(width: 76, height: 76)
                Circle().fill(Color.white).frame(width: 62, height: 62)
                if isCapturing {
                    Circle().stroke(Color.white, lineWidth: 3).frame(width: 62, height: 62)
                        .overlay(Circle().trim(from: 0, to: 0.25).stroke(Color.orange, lineWidth: 3).rotationEffect(.degrees(-90)).animation(.linear(duration: 1).repeatForever(autoreverses: false), value: isCapturing))
                }
            }
        }.buttonStyle(.plain)
        .scaleEffect(pressScale)
        .disabled(isCapturing)
        .onLongPressGesture(minimumDuration: 0, maximumDistance: .infinity, pressing: { pressing in 
            withAnimation(.easeOut(duration: 0.1)) { pressScale = pressing ? 0.92 : 1.0 } 
        }, perform: {})
    }
}

// MARK: - Photo Thumbnail View

struct PhotoThumbnailView: View {
    let image: UIImage?
    let onDismiss: () -> Void
    
    var body: some View {
        HStack {
            Spacer()
            ZStack(alignment: .topTrailing) {
                if let image = image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 80, height: 80)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
                        .onTapGesture {
                            if let url = URL(string: "photos-redirect://") {
                                UIApplication.shared.open(url)
                            }
                        }
                } else {
                    // Placeholder when no photo captured yet
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.black.opacity(0.3))
                        .frame(width: 80, height: 80)
                        .overlay(
                            Image(systemName: "photo.on.rectangle.angled")
                                .font(.system(size: 28, weight: .medium))
                                .foregroundStyle(.white.opacity(0.4))
                        )
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.1), lineWidth: 1))
                }
                Button(action: onDismiss) { 
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white, .black.opacity(0.6)) 
                }
                .offset(x: 8, y: -8)
            }.padding(.trailing, 24)
        }
    }
}
