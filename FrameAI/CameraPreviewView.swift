import SwiftUI
import AVFoundation
import UIKit

// MARK: - UIViewRepresentable for AVCaptureVideoPreviewLayer

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    let aspectRatio: AspectRatio
    
    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.session = session
        view.videoPreviewLayer?.videoGravity = .resizeAspectFill
        view.setAspectRatio(aspectRatio)
        return view
    }
    
    func updateUIView(_ uiView: PreviewView, context: Context) {
        uiView.session = session
        uiView.setAspectRatio(aspectRatio)
    }
}

class PreviewView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }
    
    var videoPreviewLayer: AVCaptureVideoPreviewLayer? {
        layer as? AVCaptureVideoPreviewLayer
    }

    var session: AVCaptureSession? {
        get { videoPreviewLayer?.session }
        set { videoPreviewLayer?.session = newValue }
    }
    
    private var currentAspectRatio: AspectRatio = .fourThree
    
    func setAspectRatio(_ ratio: AspectRatio) {
        currentAspectRatio = ratio
        // Apply crop transform to the video preview layer
        // For .resizeAspectFill, we need to adjust the layer bounds or use a mask
        // Instead, we will apply a transform to simulate the crop
        updateCropTransform()
    }
    
    private func updateCropTransform() {
        guard let previewLayer = videoPreviewLayer else { return }
        let targetAspect = currentAspectRatio.dimensions.width / currentAspectRatio.dimensions.height
        let bounds = self.bounds
        let boundsAspect = bounds.width / bounds.height
        
        // Calculate the scale and transform to show the correct aspect ratio
        if abs(targetAspect - boundsAspect) < 0.01 {
            // Already correct aspect, reset transform
            previewLayer.transform = CATransform3DIdentity
            previewLayer.masksToBounds = false
        } else if targetAspect > boundsAspect {
            // Target is wider than bounds (e.g., 16:9 on portrait)
            // We need to crop the top and bottom
            let scale = boundsAspect / targetAspect
            let transform = CATransform3DMakeScale(1.0, 1.0 / scale, 1.0)
            previewLayer.transform = transform
            previewLayer.masksToBounds = true
        } else {
            // Target is taller than bounds (e.g., 4:3 on portrait)
            // We need to crop the left and right
            let scale = targetAspect / boundsAspect
            let transform = CATransform3DMakeScale(1.0 / scale, 1.0, 1.0)
            previewLayer.transform = transform
            previewLayer.masksToBounds = true
        }
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        updateCropTransform()
    }
}
