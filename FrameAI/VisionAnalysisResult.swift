import SwiftUI

// MARK: - Vision Analysis Result

struct VisionAnalysisResult: Codable, Sendable {
    let subjectBox: NormalizedRect
    let targetBox: NormalizedRect
    let guidance: String
    let compositionScore: Int
    let isAligned: Bool
    
    enum CodingKeys: String, CodingKey {
        case subjectBox = "subject_box"
        case targetBox = "target_box"
        case guidance
        case compositionScore = "composition_score"
        case isAligned = "is_aligned"
    }
}
