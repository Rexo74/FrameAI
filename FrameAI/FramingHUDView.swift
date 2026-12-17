import SwiftUI
import AVFoundation
import AudioToolbox
import UIKit

// MARK: - Framing HUD View

struct FramingHUDView: View {
    let result: VisionAnalysisResult?
    let geometry: GeometryProxy
    let isLocked: Bool
    let lockedSubjectBox: NormalizedRect?
    let activeEngine: String
    let cameraManager: CameraManager
    let onTap: (CGPoint) -> Void
    
    @State private var animatedTargetBox: NormalizedRect?
    @State private var animatedSubjectBox: NormalizedRect?
    @State private var edgeGlowColor: Color = .clear
    @State private var edgeGlowOpacity: Double = 0
    @State private var wasAligned = false
    
    private let interpolationDuration: TimeInterval = 0.35
    
    var body: some View {
        ZStack {
            EdgeGlowView(color: edgeGlowColor, opacity: edgeGlowOpacity)
            
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { location in
                    guard !isLocked else { return }
                    onTap(location)
                }
                .allowsHitTesting(!isLocked)
            
            if let targetBox = animatedTargetBox ?? result?.targetBox {
                TargetZoneBrackets(
                    rect: normalizedToScreen(targetBox, in: geometry),
                    isAligned: result?.isAligned ?? false,
                    isLocked: isLocked
                )
            }
            
            if let subjectBox = animatedSubjectBox ?? result?.subjectBox, !isLocked {
                SubjectZoneBrackets(rect: normalizedToScreen(subjectBox, in: geometry))
            }
            
            if let subjectBox = animatedSubjectBox ?? result?.subjectBox,
               let targetBox = animatedTargetBox ?? result?.targetBox,
               !(result?.isAligned ?? false),
               !isLocked {
                GuideDotArrow(
                    from: normalizedToScreenCenter(subjectBox, in: geometry),
                    to: normalizedToScreenCenter(targetBox, in: geometry),
                    geometry: geometry
                )
            }
            
            if isLocked, let lockedBox = lockedSubjectBox {
                LockedSubjectIndicator(rect: normalizedToScreen(lockedBox, in: geometry))
            }

            if cameraManager.showSavedToast {
                ToastPill(text: "Saved to Photos", positive: true)
                    .position(x: geometry.size.width / 2, y: geometry.size.height - 170)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(2)
            }

            if let permissionError = cameraManager.permissionError {
                PermissionWarningBadge(message: permissionError)
                    .position(x: geometry.size.width / 2, y: geometry.size.height - 210)
                    .transition(.opacity)
                    .zIndex(3)
            }
        }
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: cameraManager.showSavedToast)
        .animation(.easeOut(duration: 0.2), value: cameraManager.permissionError)
        .onChange(of: result) { _, newResult in
            updateAnimations(with: newResult)
        }
        .onChange(of: result?.isAligned) { _, isAligned in
            handleAlignmentChange(isAligned: isAligned ?? false)
        }
        .onAppear {
            if let result = result {
                animatedTargetBox = result.targetBox
                animatedSubjectBox = result.subjectBox
                wasAligned = result.isAligned
                updateEdgeGlow(for: result)
            }
        }
    }
    
    private func normalizedToScreen(_ rect: NormalizedRect, in geometry: GeometryProxy) -> CGRect {
        CGRect(x: rect.x * geometry.size.width, y: rect.y * geometry.size.height, width: rect.width * geometry.size.width, height: rect.height * geometry.size.height)
    }
    
    private func normalizedToScreenCenter(_ rect: NormalizedRect, in geometry: GeometryProxy) -> CGPoint {
        let screenRect = normalizedToScreen(rect, in: geometry)
        return CGPoint(x: screenRect.midX, y: screenRect.midY)
    }
    
    private func updateAnimations(with result: VisionAnalysisResult?) {
        guard let result = result else { return }
        withAnimation(.easeOut(duration: interpolationDuration)) {
            animatedTargetBox = result.targetBox
            animatedSubjectBox = result.subjectBox
        }
        updateEdgeGlow(for: result)
    }
    
    private func updateEdgeGlow(for result: VisionAnalysisResult) {
        withAnimation(.easeInOut(duration: 0.5)) {
            if result.isAligned || result.compositionScore >= 85 {
                edgeGlowColor = .green
                edgeGlowOpacity = 0.4
            } else {
                edgeGlowColor = .orange
                edgeGlowOpacity = 0.3
            }
        }
    }
    
    private func handleAlignmentChange(isAligned: Bool) {
        guard isAligned && !wasAligned else { wasAligned = isAligned; return }
        
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.prepare()
        generator.impactOccurred()
        AudioServicesPlaySystemSound(1104)
        
        wasAligned = true
        withAnimation(.easeOut(duration: 0.3).repeatCount(2, autoreverses: true)) {
            edgeGlowOpacity = 0.8
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            withAnimation(.easeOut(duration: 0.5)) { edgeGlowOpacity = 0.4 }
        }
    }
}

// MARK: - Edge Glow View

struct EdgeGlowView: View {
    let color: Color
    let opacity: Double
    
    var body: some View {
        GeometryReader { geometry in
            let glowWidth: CGFloat = 8
            ZStack {
                LinearGradient(colors: [color.opacity(opacity), color.opacity(0)], startPoint: .top, endPoint: .bottom)
                    .frame(height: glowWidth).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                LinearGradient(colors: [color.opacity(0), color.opacity(opacity)], startPoint: .top, endPoint: .bottom)
                    .frame(height: glowWidth).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                LinearGradient(colors: [color.opacity(opacity), color.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: glowWidth).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                LinearGradient(colors: [color.opacity(0), color.opacity(opacity)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: glowWidth).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
            }
            .ignoresSafeArea().allowsHitTesting(false)
        }
    }
}

// MARK: - Save Toast

struct ToastPill: View {
    let text: String
    let positive: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: positive ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(positive ? Color.green : Color.orange)
            Text(text)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Capsule().fill(.ultraThinMaterial))
        .overlay(
            Capsule().stroke(
                positive ? Color.green.opacity(0.5) : Color.orange.opacity(0.5),
                lineWidth: 1
            )
        )
        .shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4)
        .allowsHitTesting(false)
    }
}

// MARK: - Permission Warning Badge

struct PermissionWarningBadge: View {
    let message: String

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11, weight: .bold))
            Text(message)
                .font(.system(size: 11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.red.opacity(0.7)))
        .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
        .allowsHitTesting(false)
    }
}

// MARK: - Target Zone Brackets

struct TargetZoneBrackets: View {
    let rect: CGRect
    let isAligned: Bool
    let isLocked: Bool
    private let bracketLength: CGFloat = 30
    private let bracketThickness: CGFloat = 3
    var color: Color { isAligned ? .green : .orange }
    
    var body: some View {
        let insetRect = rect.insetBy(dx: -4, dy: -4)
        ZStack {
            CornerBracket(corner: .topLeft, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: color)
            CornerBracket(corner: .topRight, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: color)
            CornerBracket(corner: .bottomLeft, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: color)
            CornerBracket(corner: .bottomRight, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: color)
            if isAligned && !isLocked { CenterCrosshair(rect: insetRect, color: .green).transition(.scale.combined(with: .opacity)) }
            if isLocked { LockBadge(position: CGPoint(x: insetRect.maxX - 40, y: insetRect.minY - 30)).transition(.scale.combined(with: .opacity)) }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isAligned)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: isLocked)
        .allowsHitTesting(false)
    }
}

enum CornerPosition { case topLeft, topRight, bottomLeft, bottomRight }

struct CornerBracket: View {
    let corner: CornerPosition
    let rect: CGRect
    let length: CGFloat
    let thickness: CGFloat
    let color: Color
    
    var body: some View {
        Path { path in
            let (x, y): (CGFloat, CGFloat)
            switch corner {
            case .topLeft: x = rect.minX; y = rect.minY
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x + length, y: y))
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x, y: y + length))
            case .topRight: x = rect.maxX; y = rect.minY
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x - length, y: y))
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x, y: y + length))
            case .bottomLeft: x = rect.minX; y = rect.maxY
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x + length, y: y))
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x, y: y - length))
            case .bottomRight: x = rect.maxX; y = rect.maxY
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x - length, y: y))
                path.move(to: CGPoint(x: x, y: y)); path.addLine(to: CGPoint(x: x, y: y - length))
            }
        }
        .stroke(color, style: StrokeStyle(lineWidth: thickness, lineCap: .round, lineJoin: .round))
        .shadow(color: color.opacity(0.5), radius: 4)
    }
}

struct CenterCrosshair: View {
    let rect: CGRect; let color: Color
    var body: some View {
        let centerX = rect.midX; let centerY = rect.midY; let size: CGFloat = 24
        Path { path in
            path.move(to: CGPoint(x: centerX - size, y: centerY)); path.addLine(to: CGPoint(x: centerX + size, y: centerY))
            path.move(to: CGPoint(x: centerX, y: centerY - size)); path.addLine(to: CGPoint(x: centerX, y: centerY + size))
        }
        .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round)).shadow(color: color.opacity(0.6), radius: 6)
    }
}

struct LockBadge: View {
    let position: CGPoint
    var body: some View {
        HStack(spacing: 4) { Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold)); Text("LOCKED").font(.system(size: 10, weight: .bold, design: .monospaced)) }
        .foregroundStyle(.white).padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(Color.black.opacity(0.7)).overlay(Capsule().stroke(Color.white.opacity(0.3), lineWidth: 1)))
        .position(position)
    }
}

// MARK: - Subject Zone Brackets

struct SubjectZoneBrackets: View {
    let rect: CGRect
    private let bracketLength: CGFloat = 20; private let bracketThickness: CGFloat = 2
    var body: some View {
        let insetRect = rect.insetBy(dx: -2, dy: -2)
        ZStack {
            CornerBracket(corner: .topLeft, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: .white.opacity(0.4))
            CornerBracket(corner: .topRight, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: .white.opacity(0.4))
            CornerBracket(corner: .bottomLeft, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: .white.opacity(0.4))
            CornerBracket(corner: .bottomRight, rect: insetRect, length: bracketLength, thickness: bracketThickness, color: .white.opacity(0.4))
        }.allowsHitTesting(false)
    }
}

// MARK: - Guide Dot & Arrow

struct GuideDotArrow: View {
    let from: CGPoint; let to: CGPoint; let geometry: GeometryProxy
    @State private var pulse = false
    var body: some View {
        let dx = to.x - from.x; let dy = to.y - from.y; let distance = sqrt(dx * dx + dy * dy); let angle = atan2(dy, dx) * 180 / .pi
        ZStack {
            if distance > 30 {
                Path { path in
                    let startOffset: CGFloat = 35; let endOffset: CGFloat = 45
                    let startX = from.x + cos(angle * .pi / 180) * startOffset
                    let startY = from.y + sin(angle * .pi / 180) * startOffset
                    let endX = to.x - cos(angle * .pi / 180) * endOffset
                    let endY = to.y - sin(angle * .pi / 180) * endOffset
                    path.move(to: CGPoint(x: startX, y: startY)); path.addLine(to: CGPoint(x: endX, y: endY))
                }
                .stroke(LinearGradient(colors: [.white.opacity(0.6), .orange.opacity(0.8)], startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [8, 6]))
                .shadow(color: .orange.opacity(0.5), radius: 3)
                
                Arrowhead(center: CGPoint(x: to.x - cos(angle * .pi / 180) * 48, y: to.y - sin(angle * .pi / 180) * 48), angle: angle, color: .orange)
            }
            Circle().fill(RadialGradient(colors: [.orange, .orange.opacity(0.3), .clear], center: .center, startRadius: 0, endRadius: 20))
                .frame(width: 16, height: 16).position(to).scaleEffect(pulse ? 1.4 : 1.0).opacity(pulse ? 0.5 : 1.0)
                .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: pulse)
                .shadow(color: .orange.opacity(0.6), radius: 8)
            Text("MOVE HERE").font(.system(size: 9, weight: .bold, design: .monospaced)).foregroundStyle(.orange)
                .padding(.horizontal, 8).padding(.vertical, 3).background(Capsule().fill(Color.black.opacity(0.6)))
                .position(x: to.x, y: to.y - 45)
        }.onAppear { pulse = true }.allowsHitTesting(false)
    }
}

struct Arrowhead: View {
    let center: CGPoint; let angle: Double; let color: Color
    var body: some View {
        let size: CGFloat = 14; let rad = angle * .pi / 180
        Path { path in
            let tipX = center.x + cos(rad) * size; let tipY = center.y + sin(rad) * size
            let baseX = center.x - cos(rad) * size * 0.6; let baseY = center.y - sin(rad) * size * 0.6
            let leftX = baseX + cos(rad + .pi/2) * size * 0.6; let leftY = baseY + sin(rad + .pi/2) * size * 0.6
            let rightX = baseX - cos(rad + .pi/2) * size * 0.6; let rightY = baseY - sin(rad + .pi/2) * size * 0.6
            path.move(to: CGPoint(x: tipX, y: tipY)); path.addLine(to: CGPoint(x: leftX, y: leftY))
            path.move(to: CGPoint(x: tipX, y: tipY)); path.addLine(to: CGPoint(x: rightX, y: rightY))
        }
        .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)).shadow(color: color.opacity(0.5), radius: 3)
    }
}

// MARK: - Locked Subject Indicator

struct LockedSubjectIndicator: View {
    let rect: CGRect; @State private var pulse = false
    var body: some View {
        let insetRect = rect.insetBy(dx: -6, dy: -6)
        ZStack {
            CornerBracket(corner: .topLeft, rect: insetRect, length: 35, thickness: 4, color: .green)
            CornerBracket(corner: .topRight, rect: insetRect, length: 35, thickness: 4, color: .green)
            CornerBracket(corner: .bottomLeft, rect: insetRect, length: 35, thickness: 4, color: .green)
            CornerBracket(corner: .bottomRight, rect: insetRect, length: 35, thickness: 4, color: .green)
            RoundedRectangle(cornerRadius: 12).stroke(Color.green, lineWidth: 2).frame(width: insetRect.width, height: insetRect.height)
                .position(x: insetRect.midX, y: insetRect.midY).scaleEffect(pulse ? 1.05 : 1.0).opacity(pulse ? 0.6 : 1.0)
                .animation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true), value: pulse)
            VStack(spacing: 4) { Image(systemName: "lock.fill").font(.system(size: 16, weight: .bold)); Text("SUBJECT LOCKED").font(.system(size: 11, weight: .bold, design: .monospaced)) }
                .foregroundStyle(.green).padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(Color.black.opacity(0.7)).overlay(Capsule().stroke(Color.green.opacity(0.5), lineWidth: 1)))
                .position(x: insetRect.midX, y: insetRect.minY - 35)
        }.onAppear { pulse = true }.allowsHitTesting(false)
    }
}

// MARK: - Guidance Pill (Glassmorphic Floating)

struct GuidancePill: View {
    let text: String; let isAnalyzing: Bool; let isAligned: Bool; let activeEngine: String
    var body: some View {
        HStack(spacing: 8) {
            if isAnalyzing { ProgressView().progressViewStyle(CircularProgressViewStyle(tint: .white)).scaleEffect(0.7) }
            else { Image(systemName: isAligned ? "checkmark.circle.fill" : "arrow.up.forward").font(.system(size: 14, weight: .semibold)).foregroundStyle(isAligned ? .green : .orange) }
            Text(text).font(.system(size: 14, weight: .medium)).foregroundStyle(.white).lineLimit(1)
            
            // Engine Badge
            Text(activeEngine)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(.white.opacity(0.7))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(Capsule().fill(Color.black.opacity(0.4)).overlay(Capsule().stroke(Color.white.opacity(0.1), lineWidth: 1)))
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(Capsule().fill(.ultraThinMaterial).overlay(Capsule().stroke(isAligned ? Color.green.opacity(0.4) : Color.orange.opacity(0.3), lineWidth: 1)).shadow(color: .black.opacity(0.3), radius: 8, x: 0, y: 4))
        .padding(.top, 50).transition(.move(edge: .top).combined(with: .opacity))
    }
}

#Preview {
    GeometryReader { geometry in
        FramingHUDView(result: VisionAnalysisResult(subjectBox: NormalizedRect(x: 0.3, y: 0.4, width: 0.2, height: 0.25), targetBox: NormalizedRect(x: 0.5, y: 0.33, width: 0.25, height: 0.3), guidance: "Tilt slightly left", compositionScore: 72, isAligned: false), geometry: geometry, isLocked: false, lockedSubjectBox: nil, activeEngine: "Apple AI", cameraManager: CameraManager(), onTap: { _ in })
    }.frame(width: 390, height: 844).background(Color.black)
}
