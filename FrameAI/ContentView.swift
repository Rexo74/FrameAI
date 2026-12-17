import SwiftUI
import PhotosUI
import UIKit

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var cameraManager = CameraManager()
    @StateObject private var visionAnalyzer = VisionAnalyzer.shared
    @State private var showSettingsAlert = false
    @State private var showSettings = false
    @State private var gridMode: CompositionGridMode = .off
    @State private var showGridSelector = true
    @State private var showPhotoThumbnail = false
    @State private var thumbnailImage: UIImage?
    @State private var aspectRatio: AspectRatio = .fourThree
    
    var body: some View {
        ZStack {
            Color.black
                .ignoresSafeArea()
            
            if cameraManager.authorizationStatus == .authorized,
               let session = cameraManager.session {
                CameraView(
                    cameraManager: cameraManager,
                    visionAnalyzer: visionAnalyzer,
                    gridMode: $gridMode,
                    showGridSelector: $showGridSelector,
                    aspectRatio: $aspectRatio,
                    showPhotoThumbnail: $showPhotoThumbnail,
                    thumbnailImage: $thumbnailImage)
                .onAppear {
                    cameraManager.onPhotoCaptured = { image in
                        thumbnailImage = image
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            showPhotoThumbnail = true
                        }
                    }
                    aspectRatio = AspectRatio(rawValue: UserDefaults.standard.string(forKey: "aspectRatio") ?? "4:3") ?? .fourThree
                    cameraManager.setAspectRatio(aspectRatio)
                }
                .onChange(of: aspectRatio) { _, newRatio in
                    cameraManager.setAspectRatio(newRatio)
                    UserDefaults.standard.set(newRatio.rawValue, forKey: "aspectRatio")
                }
            } else {
                PermissionView(
                    authorizationStatus: cameraManager.authorizationStatus,
                    onRequestAccess: { cameraManager.requestCameraAccess() },
                    onOpenSettings: { showSettingsAlert = true },
                    onCheckAgain: { cameraManager.checkAuthorizationStatus() }
                )
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .alert("Camera Access Required", isPresented: $showSettingsAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Open Settings") { openSettings() }
        } message: {
            Text("Please enable camera access in Settings to use FrameAI's composition analysis features.")
        }
        .onChange(of: scenePhase) { _, newPhase in
            switch newPhase {
            case .active:
                if cameraManager.authorizationStatus == .authorized {
                    cameraManager.startSession()
                }
            case .inactive, .background:
                cameraManager.stopSession()
            @unknown default:
                cameraManager.stopSession()
            }
        }
    }
    
    private func openSettings() {
        guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
        if UIApplication.shared.canOpenURL(settingsURL) {
            UIApplication.shared.open(settingsURL)
        }
    }
}




