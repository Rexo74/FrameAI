import SwiftUI
import AVFoundation
import UIKit

// MARK: - Composition Grid Mode Enum

enum CompositionGridMode: String, CaseIterable, Identifiable {
    case ruleOfThirds = \"ruleOfThirds\"
    case goldenSpiral = \"goldenSpiral\"
    case centerSymmetry = \"centerSymmetry\"
    case off = \"off\"
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .ruleOfThirds: return \"Rule of Thirds\"
        case .goldenSpiral: return \"Golden Spiral\"
        case .centerSymmetry: return \"Center Symmetry\"
        case .off: return \"Off\"
        }
    }
    
    var shortName: String {
        switch self {
        case .ruleOfThirds: return \"THIRDS\"
        case .goldenSpiral: return \"SPIRAL\"
        case .centerSymmetry: return \"CENTER\"
        case .off: return \"OFF\"
        }
    }
    
    var icon: String {
        switch self {
        case .ruleOfThirds: return \"grid\"
        case .goldenSpiral: return \"spiral\"
        case .centerSymmetry: return \"target\"
        case .off: return \"xmark\"
        }
    }
}

// MARK: - Composition Grid Overlay

struct CompositionGridOverlay: View {
    let mode: CompositionGridMode
    
    @State private var animationPhase: CGFloat = 0
    
    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height
            let centerX = width / 2
            let centerY = height / 2
            
            ZStack {
                switch mode {
                case .ruleOfThirds:
                    RuleOfThirdsGrid(width: width, height: height)
                case .goldenSpiral:
                    GoldenSpiralGrid(centerX: centerX, centerY: centerY, width: width, height: height)
                case .centerSymmetry:
                    CenterSymmetryGrid(centerX: centerX, centerY: centerY, width: width, height: height)
                case .off:
                    EmptyView()
                }
            }
            .animation(.easeInOut(duration: 0.3), value: mode)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Rule of Thirds Grid

struct RuleOfThirdsGrid: View {
    let width: CGFloat
    let height: CGFloat
    
    var body: some View {
        Path { path in
            // Vertical lines
            let v1 = width / 3
            let v2 = 2 * width / 3
            path.move(to: CGPoint(x: v1, y: 0))
            path.addLine(to: CGPoint(x: v1, y: height))
            path.move(to: CGPoint(x: v2, y: 0))
            path.addLine(to: CGPoint(x: v2, y: height))
            
            // Horizontal lines
            let h1 = height / 3
            let h2 = 2 * height / 3
            path.move(to: CGPoint(x: 0, y: h1))
            path.addLine(to: CGPoint(x: width, y: h1))
            path.move(to: CGPoint(x: 0, y: h2))
            path.addLine(to: CGPoint(x: width, y: h2))
        }
        .stroke(Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [8, 8]))
        .overlay(
            // Intersection points (power points)
            Path { path in
                let points = [
                    CGPoint(x: width / 3, y: height / 3),
                    CGPoint(x: 2 * width / 3, y: height / 3),
                    CGPoint(x: width / 3, y: 2 * height / 3),
                    CGPoint(x: 2 * width / 3, y: 2 * height / 3)
                ]
                for point in points {
                    let r: CGFloat = 6
                    path.addEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r))
                }
            }
            .fill(Color.white.opacity(0.5))
        )
    }
}

// MARK: - Golden Spiral Grid

struct GoldenSpiralGrid: View {
    let centerX: CGFloat
    let centerY: CGFloat
    let width: CGFloat
    let height: CGFloat
    
    private let phi: CGFloat = 1.61803398875
    
    var body: some View {
        ZStack {
            // Golden rectangles
            GoldenRectangles(centerX: centerX, centerY: centerY, width: width, height: height)
            
            // Spiral path
            GoldenSpiralPath(centerX: centerX, centerY: centerY, width: width, height: height)
            
            // Focal point (golden ratio intersection)
            Circle()
                .fill(Color.white.opacity(0.6))
                .frame(width: 10, height: 10)
                .position(
                    x: centerX - width * 0.191,
                    y: centerY - height * 0.191
                )
                .shadow(color: .white.opacity(0.5), radius: 4)
        }
    }
}

struct GoldenRectangles: View {
    let centerX: CGFloat
    let centerY: CGFloat
    let width: CGFloat
    let height: CGFloat
    
    private let phi: CGFloat = 1.61803398875
    
    var body: some View {
        Path { path in
            let w = min(width, height) * 0.85
            let h = w / phi
            let x = centerX - w / 2
            let y = centerY - h / 2
            
            var rect = CGRect(x: x, y: y, width: w, height: h)
            
            // Draw nested golden rectangles
            for _ in 0..<6 {
                path.addRect(rect)
                
                let newW = rect.width / phi
                let newH = rect.height / phi
                let newX = rect.maxX - newW
                let newY = rect.maxY - newH
                
                rect = CGRect(x: newX, y: newY, width: newW, height: newH)
            }
        }
        .stroke(Color.white.opacity(0.25), lineWidth: 1)
    }
}

struct GoldenSpiralPath: View {
    let centerX: CGFloat
    let centerY: CGFloat
    let width: CGFloat
    let height: CGFloat
    
    private let phi: CGFloat = 1.61803398875
    
    var body: some View {
        Path { path in
            let w = min(width, height) * 0.85
            let h = w / phi
            let x = centerX - w / 2
            let y = centerY - h / 2
            
            var rect = CGRect(x: x, y: y, width: w, height: h)
            var angle: CGFloat = 0
            
            for i in 0..<12 {
                let radius = min(rect.width, rect.height)
                let center = CGPoint(x: rect.midX, y: rect.midY)
                
                if i == 0 {
                    path.move(to: CGPoint(x: center.x + radius * cos(angle), y: center.y + radius * sin(angle)))
                } else {
                    path.addArc(
                        center: center,
                        radius: radius,
                        startAngle: Angle(radians: angle),
                        endAngle: Angle(radians: angle + .pi / 2),
                        clockwise: false
                    )
                }
                
                angle += .pi / 2
                
                let newW = rect.width / phi
                let newH = rect.height / phi
                let newX = rect.maxX - newW
                let newY = rect.maxY - newH
                
                rect = CGRect(x: newX, y: newY, width: newW, height: newH)
            }
        }
        .stroke(
            LinearGradient(
                colors: [Color.white.opacity(0.4), Color.orange.opacity(0.6), Color.white.opacity(0.2)],
                startPoint: .leading,
                endPoint: .trailing
            ),
            style: StrokeStyle(lineWidth: 2, lineCap: .round)
        )
        .shadow(color: .orange.opacity(0.3), radius: 3)
    }
}

// MARK: - Center Symmetry Grid

struct CenterSymmetryGrid: View {
    let centerX: CGFloat
    let centerY: CGFloat
    let width: CGFloat
    let height: CGFloat
    
    var body: some View {
        ZStack {
            // Crosshair
            Path { path in
                // Vertical
                path.move(to: CGPoint(x: centerX, y: 0))
                path.addLine(to: CGPoint(x: centerX, y: height))
                
                // Horizontal
                path.move(to: CGPoint(x: 0, y: centerY))
                path.addLine(to: CGPoint(x: width, y: centerY))
            }
            .stroke(Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [12, 12]))
            
            // Center circle
            Circle()
                .stroke(Color.white.opacity(0.5), lineWidth: 1.5)
                .frame(width: 60, height: 60)
                .position(x: centerX, y: centerY)
            
            // Inner center dot
            Circle()
                .fill(Color.white.opacity(0.6))
                .frame(width: 6, height: 6)
                .position(x: centerX, y: centerY)
            
            // Concentric circles
            ForEach([120, 180, 240], id: \.self) { diameter in
                Circle()
                    .stroke(Color.white.opacity(0.15), lineWidth: 1)
                    .frame(width: diameter, height: diameter)
                    .position(x: centerX, y: centerY)
            }
            
            // Diagonal lines (symmetry guides)
            Path { path in
                // Top-left to bottom-right
                path.move(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: width, y: height))
                
                // Top-right to bottom-left
                path.move(to: CGPoint(x: width, y: 0))
                path.addLine(to: CGPoint(x: 0, y: height))
            }
            .stroke(Color.white.opacity(0.1), style: StrokeStyle(lineWidth: 1, dash: [20, 20]))
        }
    }
}

// MARK: - Permission View

struct PermissionView: View {
    let authorizationStatus: AVAuthorizationStatus
    let onRequestAccess: () -> Void
    let onOpenSettings: () -> Void
    let onCheckAgain: () -> Void
    
    @State private var animate = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 32) {
                // Icon
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color.orange.opacity(0.3), Color.red.opacity(0.2)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 120, height: 120)
                        .shadow(color: .orange.opacity(0.3), radius: 20, x: 0, y: 10)
                    
                    Image(systemName: "camera.fill")
                        .font(.system(size: 48, weight: .light))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, .orange],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                .scaleEffect(animate ? 1.0 : 0.8)
                .opacity(animate ? 1.0 : 0.0)
                
                // Text content
                VStack(spacing: 12) {
                    Text(authorizationStatus == .denied ? \"Camera Access Denied\" : \"Camera Access Required\")
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    
                    Text(authorizationStatus == .denied
                        ? \"FrameAI needs camera access to analyze photo composition. Please enable it in Settings.\"
                        : \"FrameAI needs camera access to analyze photo composition in real time.\")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                }
                .opacity(animate ? 1.0 : 0.0)
                .offset(y: animate ? 0 : 20)
                
                // Buttons
                VStack(spacing: 16) {
                    if authorizationStatus == .notDetermined {
                        // Request Access Button
                        Button(action: {
                            let generator = UIImpactFeedbackGenerator(style: .medium)
                            generator.prepare()
                            generator.impactOccurred()
                            onRequestAccess()
                        }) {
                            HStack(spacing: 10) {
                                Image(systemName: "camera.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                Text(\"Grant Camera Access\")
                                    .font(.system(size: 17, weight: .semibold))
                            }
                            .foregroundStyle(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(
                                        LinearGradient(
                                            colors: [.white, .orange],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .shadow(color: .orange.opacity(0.4), radius: 12, x: 0, y: 6)
                            )
                        }
                        .padding(.horizontal, 40)
                        .opacity(animate ? 1.0 : 0.0)
                        .offset(y: animate ? 0 : 20)
                    } else {
                        // Open Settings Button
                        Button(action: {
                            let generator = UIImpactFeedbackGenerator(style: .medium)
                            generator.prepare()
                            generator.impactOccurred()
                            onOpenSettings()
                        }) {
                            HStack(spacing: 10) {
                                Image(systemName: "gearshape.fill")
                                    .font(.system(size: 18, weight: .semibold))
                                Text(\"Open Settings\")
                                    .font(.system(size: 17, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 18)
                            .background(
                                RoundedRectangle(cornerRadius: 16)
                                    .fill(.ultraThinMaterial)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 16)
                                            .stroke(Color.white.opacity(0.2), lineWidth: 1)
                                    )
                            )
                        }
                        .padding(.horizontal, 40)
                        .opacity(animate ? 1.0 : 0.0)
                        .offset(y: animate ? 0 : 20)
                        
                        // Check Again Button
                        Button(action: {
                            let generator = UIImpactFeedbackGenerator(style: .light)
                            generator.prepare()
                            generator.impactOccurred()
                            onCheckAgain()
                        }) {
                            Text(\"Check Again\")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        .padding(.top, 8)
                        .opacity(animate ? 1.0 : 0.0)
                        .offset(y: animate ? 0 : 20)
                    }
                }
                
                // Feature preview
                VStack(spacing: 8) {
                    Text(\"Features you'll unlock:\")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                    
                    HStack(spacing: 20) {
                        FeatureBadge(icon: \"grid\", text: \"Composition Grids\")
                        FeatureBadge(icon: \"level\", text: \"Horizon Level\")
                        FeatureBadge(icon: \"sparkles\", text: \"AI Guidance\")
                    }
                }
                .padding(.top, 20)
                .opacity(animate ? 1.0 : 0.0)
                .offset(y: animate ? 0 : 20)
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.spring(response: 0.6, dampingFraction: 0.8).delay(0.1)) {
                animate = true
            }
        }
    }
}

struct FeatureBadge: View {
    let icon: String
    let text: String
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.orange)
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule()
                .fill(Color.orange.opacity(0.1))
                .overlay(
                    Capsule()
                        .stroke(Color.orange.opacity(0.3), lineWidth: 1)
                )
        )
    }
}
