import Foundation
import AVFoundation
import SwiftUI
import CoreMotion
import Photos

@MainActor
class CameraManager: ObservableObject {
    @Published var authorizationStatus: AVAuthorizationStatus = .notDetermined
    @Published var session: AVCaptureSession?
    @Published var isSessionRunning = false
    @Published var isLevel = false
    @Published var rollAngle: Double = 0.0
    @Published var autoScanEnabled = false
    @Published var lockedSubjectBox: NormalizedRect?
    @Published var isSubjectLocked = false
    @Published var lastCapturedPhoto: UIImage?
    @Published var photoCaptureError: String?
    @Published var isCapturingPhoto = false
    @Published var showSavedToast: Bool = false
    @Published var permissionError: String? = nil
    
    // Callback for when photo capture completes
    var onPhotoCaptured: ((UIImage?) -> Void)?
    
    // Store latest pixel buffer for manual analysis
    private var latestPixelBuffer: CVPixelBuffer?
    private let pixelBufferLock = NSLock()
    
    private let sessionQueue = DispatchQueue(label: "com.frameai.camera.session", qos: .userInitiated)
 private let videoDataOutputQueue = DispatchQueue(label: "com.frameai.camera.videoDataOutput", qos: .userInitiated)
 private let photoOutputQueue = DispatchQueue(label: "com.frameai.camera.photoOutput", qos: .userInitiated)
 private let motionManager = CMMotionManager()
 
 private var photoOutput: AVCapturePhotoOutput?
 private var currentAspectRatio: AspectRatio = .fourThree
 
 // Vision Analyzer integration
 private let visionAnalyzer = VisionAnalyzer.shared
 
 init() {
 checkAuthorizationStatus()
 startMotionUpdates()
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
 sessionQueue.async { [weak self] in
 guard let self = self else { return }
 
 let session = AVCaptureSession()
 session.sessionPreset = .photo // High quality for capture
 
 // Add back wide-angle camera input
 guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
 let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
 session.canAddInput(videoInput) else {
 return
 }
 session.addInput(videoInput)
 
 // Add video data output on dedicated background queue
 let videoDataOutput = AVCaptureVideoDataOutput()
 videoDataOutput.alwaysDiscardsLateVideoFrames = true
 videoDataOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
 videoDataOutput.setSampleBufferDelegate(self, queue: self.videoDataOutputQueue)
 
 if session.canAddOutput(videoDataOutput) {
 session.addOutput(videoDataOutput)
 
 // Configure connection for portrait orientation
 if let connection = videoDataOutput.connection(with: .video) {
 connection.videoOrientation = .portrait
 }
 }
 
 // Add photo output for high-res capture
 let photoOutput = AVCapturePhotoOutput()
 photoOutput.isHighResolutionCaptureEnabled = true
 photoOutput.maxPhotoQualityPrioritization = .quality
 
 if session.canAddOutput(photoOutput) {
 session.addOutput(photoOutput)
 self.photoOutput = photoOutput
 }
 
 self.sessionQueue.async { [weak self] in
 guard let self = self else { return }
 self.session = session
 
 Task { @MainActor in
 self.isSessionRunning = true
 }
 }
 
 self.startSession()
 }
 }
 
 func startSession() {
 sessionQueue.async { [weak self] in
 guard let self = self, let session = self.session else { return }
 
 if !session.isRunning {
 session.startRunning()
 
 Task { @MainActor in
 self.isSessionRunning = true
 }
 }
 }
 }
 
 func stopSession() {
 sessionQueue.async { [weak self] in
 guard let self = self, let session = self.session else { return }
 
 if session.isRunning {
 session.stopRunning()
 
 Task { @MainActor in
 self.isSessionRunning = false
 }
 }
 }
 }
 
 func switchCamera() {
 // Implementation for switching between front/back cameras
 // Would require reconfiguring the session on the sessionQueue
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
 pixelBufferLock.lock()
 defer { pixelBufferLock.unlock() }
 return latestPixelBuffer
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
 guard motionManager.isDeviceMotionAvailable else { return }
 
 motionManager.deviceMotionUpdateInterval = 1.0 / 60.0 // 60 Hz
 motionManager.startDeviceMotionUpdates(to: .main) { [weak self] motion, error in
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
 PHPhotoLibrary.requestAuthorization { [weak self] status in
 guard status == .authorized || status == .limited else {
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

// MARK: - AVCaptureVideoDataOutputSampleBufferDelegate

extension CameraManager: AVCaptureVideoDataOutputSampleBufferDelegate {
 nonisolated func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
 guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
 
 // Store latest pixel buffer for manual analysis
 pixelBufferLock.lock()
 latestPixelBuffer = pixelBuffer
 pixelBufferLock.unlock()
 
 // Forward to VisionAnalyzer for auto-scan (throttled) or manual analysis
 Task { @MainActor in
 VisionAnalyzer.shared.analyzeIfNeeded(pixelBuffer: pixelBuffer, autoScanEnabled: self.autoScanEnabled)
 }
 }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension CameraManager: AVCapturePhotoCaptureDelegate {
 nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
 Task { @MainActor in
 self.isCapturingPhoto = false
 
 if let error = error {
 self.permissionError = error.localizedDescription
 self.onPhotoCaptured?(nil)
 DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.permissionError = nil }
 return
 }
 
 guard let imageData = photo.fileDataRepresentation(),
 let image = UIImage(data: imageData) else {
 self.permissionError = "Failed to process photo"
 self.onPhotoCaptured?(nil)
 DispatchQueue.main.asyncAfter(deadline: .now() + 3) { self.permissionError = nil }
 return
 }
 
 let finalImage = self.cropImageToAspectRatio(image, ratio: self.currentAspectRatio)
 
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
 
 guard let cgImage = image.cgImage?.cropping(to: cropRect) else {
 return image
 }
 
 return UIImage(cgImage: cgImage, scale: image.scale, orientation: image.imageOrientation)
 }
}

// MARK: - NormalizedRect Extension

extension NormalizedRect {
 func contains(_ point: CGPoint) -> Bool {
 return point.x >= x && point.x <= x + width &&
 point.y >= y && point.y <= y + height
 }
}
