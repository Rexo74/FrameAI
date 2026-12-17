import SwiftUI

// MARK: - Composition Feedback Model

struct CompositionFeedback: Codable, Sendable {
    let isWellComposed: Bool
    let tip: String
    let confidence: Double
}

#if canImport(FoundationModels) && canImport(Darwin)
@available(iOS 27, *)
extension CompositionFeedback: @Generable {
    struct Schema: Codable, Sendable {
        @Guide(description: "Where the main subject currently appears in the frame")
        let subjectBox: NormalizedRect
        
        @Guide(description: "The ideal position for best aesthetic composition")
        let targetBox: NormalizedRect
        
        @Guide(description: "A concise 3-5 word actionable photography tip")
        let guidance: String
        
        @Guide(description: "Composition quality score from 0 to 100", minimum: 0, maximum: 100)
        let compositionScore: Int
        
        @Guide(description: "True if the subject is well-aligned with the target position")
        let isAligned: Bool
    }
}
#endif
