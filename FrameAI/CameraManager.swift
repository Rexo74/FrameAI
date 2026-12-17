import Foundation
import AVFoundation
import SwiftUI
import CoreMotion
import Photos
import UIKit

@MainActor
class CameraManager: ObservableObject {
    @Published var authorizationStatus: AVAuthorizationStatus = .notDetermined
    @Published var session: AVCaptureSession?
    @Published var isSessionRunning = false
    @Published var isLevel = false
    @Published var rollAngle: Double = 0.0
    @Published var autoScanEnabled = false {
        didSet { frameAnalysisGate.setEnabled(autoScanEnabled) }
    }
    @Published var lockedSubjectBox: NormalizedRect?
    @Published var isSubjectLocked = false
    @Published var lastCapturedPhoto: UIImage?
    @Published var photoCaptureError: String?
    @Published var isCapturingPhoto = false
    @Published var showSavedToast: Bool = false
    @Published var permissionError: String? = nil
    
    // Callback for when photo capture completes
    var onPhotoCaptured: ((UIImage?) -> Void)?
    
    private let latestPixelBufferStore = LatestPixelBufferStore()
    private let frameAnalysisGate = FrameAnalysisGate()
    private lazy var frameDelegate = CameraFrameDelegate(
        pixelBufferStore: latestPixelBufferStore,
        analysisGate: frameAnalysisGate
    )

    private let sessionQueue = DispatchQueue(label: "com.frameai.camera.session", qos: .userInitiated)
    private let videoDataOutputQueue = DispatchQueue(label: "com.frameai.camera.videoDataOutput", qos: .userInitiated)
    private let motionManager = CMMotionManager()

    private var photoOutput: AVCapturePhotoOutput?
    private var isSessionConfigurationInProgress = false
    private var currentAspectRatio: AspectRatio = .fourThree
 
 init() {
    checkAuthorizationStatus()
 }
 
 deinit {
 motionManager.stopDeviceMotionUpdates()
 stopSession()
 }
 
 func checkAuthorizationStatus() {
 authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
 
 if authorizationStatus == .authorized {
 setupSession()
 }
 }
 
 func requestCameraAccess() {
 AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
 Task { @MainActor in
 self?.authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
 if granted {
 self?.setupSession()
 }
 }
 }
 }
 
 private func setupSession() {
    guard session == nil, !isSessionConfigurationInProgress else { return }
    isSessionConfigurationInProgress = true

    let sessionQueue = self.sessionQueue
    let videoDataOutputQueue = self.videoDataOutputQueue
    let frameDelegate = self.frameDelegate

    sessionQueue.async { [weak self, videoDataOutputQueue, frameDelegate] in
        let captureSession = AVCaptureSession()
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .photo

        guard
            let videoDevice = AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: .back
            ),
            let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
            captureSession.canAddInput(videoInput)
        else {
            captureSession.commitConfiguration()
            Task { @MainActor [weak self] in
                self?.isSessionConfigurationInProgress = false
                self?.permissionError = "Unable to configure the rear camera"
            }
            return
        }

        captureSession.addInput(videoInput)

        let videoDataOutput = AVCaptureVideoDataOutput()
        videoDataOutput.alwaysDiscardsLateVideoFrames = true
        videoDataOutput.videoSettings = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ]
        videoDataOutput.setSampleBufferDelegate(frameDelegate, queue: videoDataOutputQueue)

        if captureSession.canAddOutput(videoDataOutput) {
            captureSession.addOutput(videoDataOutput)
            if let connection = videoDataOutput.connection(with: .video) {
                connection.videoOrientation = .portrait
            }
        }

        let newPhotoOutput = AVCapturePhotoOutput()
        var configuredPhotoOutput: AVCapturePhotoOutput?
        if captureSession.canAddOutput(newPhotoOutput) {
            captureSession.addOutput(newPhotoOutput)
            newPhotoOutput.isHighResolutionCaptureEnabled = true
            newPhotoOutput.maxPhotoQualityPrioritization = .quality
            configuredPhotoOutput = newPhotoOutput
        }

        captureSession.commitConfiguration()

        Task { @MainActor [weak self] in
            guard let self else { return }
            self.session = captureSession
            self.photoOutput = configuredPhotoOutput
            self.isSessionConfigurationInProgress = false
            self.startSession()
        }
    }
 }

 func startSession() {
    guard let captureSession = session else { return }

    let sessionQueue = self.sessionQueue
    sessionQueue.async { [weak self, captureSession] in
        if !captureSession.isRunning {
            captureSession.startRunning()
        }

        let running = captureSession.isRunning
        Task { @MainActor [weak self] in
            self?.isSessionRunning = running
            if running {
                self?.startMotionUpdates()
            }
        }
    }
 }

 func stopSession() {
    guard let captureSession = session else { return }

    let sessionQueue = self.sessionQueue
    sessionQueue.async { [weak self, captureSession] in
        if captureSession.isRunning {
            captureSession.stopRunning()
        }

        let running = captureSession.isRunning
        Task { @MainActor [weak self] in
            self?.isSessionRunning = running
            self?.motionManager.stopDeviceMotionUpdates()
        }
    }
 }

 func switchCamera() {
    guard let captureSession = session else { return }

    let sessionQueue = self.sessionQueue
    sessionQueue.async { [weak self, captureSession] in
        guard let currentInput = captureSession.inputs
                .compactMap({ $0 as? AVCaptureDeviceInput })
                .first(where: { $0.device.hasMediaType(.video) })
        else {
            return
        }

        let newPosition: AVCaptureDevice.Position =
            currentInput.device.position == .back ? .front : .back

        guard
            let newDevice = AVCaptureDevice.default(
                .builtInWideAngleCamera,
                for: .video,
                position: newPosition
            ),
            let newInput = try? AVCaptureDeviceInput(device: newDevice)
        else {
            Task { @MainActor [weak self] in
                self?.permissionError = "Requested camera is unavailable"
            }
            return
        }

        captureSession.beginConfiguration()
        captureSession.removeInput(currentInput)

        guard captureSession.canAddInput(newInput) else {
            if captureSession.canAddInput(currentInput) {
                captureSession.addInput(currentInput)
            }
            captureSession.commitConfiguration()
            Task { @MainActor [weak self] in
                self?.permissionError = "Unable to switch camera"
            }
            return
        }

        captureSession.addInput(newInput)
        captureSession.commitConfiguration()
    }
 }
 
 // MARK: - Aspect Ratio
 
 func setAspectRatio(_ ratio: AspectRatio) {
 currentAspectRatio = ratio
 }
 
 var aspectRatio: AspectRatio {
 currentAspectRatio
 }
 
 // MARK: - Photo Capture
 
 func capturePhoto() {
 guard let photoOutput = photoOutput, !isCapturingPhoto else { return }
 
 isCapturingPhoto = true
 photoCaptureError = nil
 
 sessionQueue.async { [weak self] in
 guard let self = self else { return }
 
 let settings = AVCapturePhotoSettings()
 settings.isHighResolutionPhotoEnabled = true
 settings.photoQualityPrioritization = .quality
 
 // Use HEIC for better quality/size ratio
 if photoOutput.availablePhotoCodecTypes.contains(.hevc) {
 settings.photoCodecType = .hevc
 }
 
 photoOutput.capturePhoto(with: settings, delegate: self)
 }
 }
 
 // MARK: - Manual Analysis Support
 
 /// Get the latest pixel buffer for manual analysis
 func getLatestPixelBuffer() -> CVPixelBuffer? {
    latestPixelBufferStore.latest()
 }
 
 // MARK: - Subject Locking
 
 /// Call when user taps on preview to lock onto a subject
 func lockSubject(at normalizedPoint: CGPoint, currentSubjectBox: NormalizedRect?) {
 if let box = currentSubjectBox,
 box.contains(normalizedPoint) {
 lockedSubjectBox = box
 } else {
 let boxSize = 0.15
 lockedSubjectBox = NormalizedRect(
 x: max(0, min(1 - boxSize, normalizedPoint.x - boxSize / 2)),
 y: max(0, min(1 - boxSize, normalizedPoint.y - boxSize / 2)),
 width: boxSize,
 height: boxSize
 )
 }
 isSubjectLocked = true
 
 let generator = UIImpactFeedbackGenerator(style: .light)
 generator.prepare()
 generator.impactOccurred()
 }
 
 func unlockSubject() {
 lockedSubjectBox = nil
 isSubjectLocked = false
 
 let generator = UIImpactFeedbackGenerator(style: .light)
 generator.prepare()
 generator.impactOccurred()
 }
 
 // MARK: - CoreMotion
 
 private func startMotionUpdates() {
 guard motionManager.isDeviceMotionAvailable,
       !motionManager.isDeviceMotionActive else { return }
 
 motionManager.deviceMotionUpdateInterval = 1.0 / 60.0 // 60 Hz
 motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
 guard let self = self, let motion = motion else { return }
 
 let roll = motion.attitude.roll * 180.0 / .pi
 
 Task { @MainActor in
 self.rollAngle = roll
 let wasLevel = self.isLevel
 self.isLevel = abs(roll) <= 1.0
 
 if self.isLevel && !wasLevel {
 self.triggerLevelHaptic()
 }
 }
 }
 }
 
 private func triggerLevelHaptic() {
 let generator = UIImpactFeedbackGenerator(style: .light)
 generator.prepare()
 generator.impactOccurred()
 }
 
 // MARK: - Photo Library
 
 private func savePhotoToLibrary(_ image: UIImage) {
 PHPhotoLibrary.requestAuthorization(for: .addOnly) { [weak self] status in
 guard status == .authorized else {
 Task { @MainActor in
 self?.permissionError = "Photo Library access denied"
 self?.onPhotoCaptured?(nil)
 DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self?.permissionError = nil }
 }
 return
 }
 
 PHPhotoLibrary.shared().performChanges {
 PHAssetChangeRequest.creationRequestForAsset(from: image)
 } completionHandler: { success, error in
 Task { @MainActor in
 if success {
 self?.lastCapturedPhoto = image
 self?.showSavedToast = true
 DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self?.showSavedToast = false }
 self?.onPhotoCaptured?(image)
 } else {
 self?.permissionError = error?.localizedDescription ?? "Failed to save photo"
 self?.onPhotoCaptured?(nil)
 DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self?.permissionError = nil }
 }
 }
 }
 }
 }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension CameraManager: AVCapturePhotoCaptureDelegate {
 nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
    let imageData = photo.fileDataRepresentation()
    let errorMessage = error?.localizedDescription

    Task { @MainActor in
        self.isCapturingPhoto = false

        if let errorMessage {
            self.permissionError = errorMessage
            self.onPhotoCaptured?(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                self.permissionError = nil
            }
            return
        }

        guard let imageData, let image = UIImage(data: imageData) else {
            self.permissionError = "Failed to process photo"
            self.onPhotoCaptured?(nil)
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                self.permissionError = nil
            }
            return
        }

        let finalImage = self.cropImageToAspectRatio(
            image,
            ratio: self.currentAspectRatio
        )
        self.savePhotoToLibrary(finalImage)
    }
 }
 
 private func cropImageToAspectRatio(_ image: UIImage, ratio: AspectRatio) -> UIImage {
 let targetAspect = ratio.dimensions.width / ratio.dimensions.height
 let imageAspect = image.size.width / image.size.height
 
 if abs(targetAspect - imageAspect) < 0.01 {
 return image
 }
 
 var cropRect: CGRect
 
 if targetAspect > imageAspect {
 let newHeight = image.size.width / targetAspect
 let yOffset = (image.size.height - newHeight) / 2
 cropRect = CGRect(x: 0, y: yOffset, width: image.size.width, height: newHeight)
 } else {
 let newWidth = image.size.height * targetAspect
 let xOffset = (image.size.width - newWidth) / 2
 cropRect = CGRect(x: xOffset, y: 0, width: newWidth, height: image.size.height)
 }
 
 guard cropRect.width > 0,
       cropRect.height > 0,
       cropRect.maxX <= image.size.width,
       cropRect.maxY <= image.size.height else {
    return image
 }

 let format = UIGraphicsImageRendererFormat()
 format.scale = image.scale
 format.opaque = false

 return UIGraphicsImageRenderer(size: cropRect.size, format: format).image { _ in
    image.draw(at: CGPoint(x: -cropRect.minX, y: -cropRect.minY))
 }
 }
}

// MARK: - NormalizedRect Extension

extension NormalizedRect {
 func contains(_ point: CGPoint) -> Bool {
 return point.x >= x && point.x <= x + width &&
 point.y >= y && point.y <= y + height
 }
}

private final class FrameAnalysisGate: @unchecked Sendable {
    private let lock = NSLock()
    private var enabled = false
    private var lastScheduledNanoseconds: UInt64 = 0

    func setEnabled(_ value: Bool) {
        lock.lock()
        defer { lock.unlock() }
        enabled = value
        if !value {
            lastScheduledNanoseconds = 0
        }
    }

    func shouldSchedule() -> Bool {
        lock.lock()
        defer { lock.unlock() }

        guard enabled else { return false }

        let now = DispatchTime.now().uptimeNanoseconds
        let minimumInterval: UInt64 = 500_000_000
        guard now - lastScheduledNanoseconds >= minimumInterval else { return false }

        lastScheduledNanoseconds = now
        return true
    }
}


private final class LatestPixelBufferStore: @unchecked Sendable {
    private let lock = NSLock()
    private var pixelBuffer: CVPixelBuffer?

    func store(_ newPixelBuffer: CVPixelBuffer) {
        lock.lock()
        defer { lock.unlock() }
        pixelBuffer = newPixelBuffer
    }

    func latest() -> CVPixelBuffer? {
        lock.lock()
        defer { lock.unlock() }
        return pixelBuffer
    }
}

private final class PixelBufferTransfer: @unchecked Sendable {
    let pixelBuffer: CVPixelBuffer

    init(_ pixelBuffer: CVPixelBuffer) {
        self.pixelBuffer = pixelBuffer
    }
}

private final class CameraFrameDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let pixelBufferStore: LatestPixelBufferStore
    private let analysisGate: FrameAnalysisGate

    init(pixelBufferStore: LatestPixelBufferStore, analysisGate: FrameAnalysisGate) {
        self.pixelBufferStore = pixelBufferStore
        self.analysisGate = analysisGate
        super.init()
    }

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        pixelBufferStore.store(pixelBuffer)

        guard analysisGate.shouldSchedule() else { return }

        let transfer = PixelBufferTransfer(pixelBuffer)
        Task { @MainActor in
            VisionAnalyzer.shared.analyzeIfNeeded(
                pixelBuffer: transfer.pixelBuffer,
                autoScanEnabled: true
            )
        }
    }
}
