import Foundation
#if canImport(FoundationModels)
import FoundationModels

@available(iOS 27.0, *)
@Generable
struct CompositionFeedback {
    @Guide(description: "Whether the photo is well composed")
    var isWellComposed: Bool

    @Guide(description: "A short actionable photography tip")
    var tip: String

    @Guide(description: "Confidence score between zero and one")
    var confidence: Double
}
#endif
