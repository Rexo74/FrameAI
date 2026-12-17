import Foundation
import AVFoundation
import CoreImage
import UIKit
import SwiftUI
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Vision Analyzer Service

@MainActor
final class VisionAnalyzer: ObservableObject {
    static let shared = VisionAnalyzer()
    
    @AppStorage("preferAppleAI") var preferAppleAI: Bool = true
    @Published var activeEngine: String = "Gemini"
    
    @Published var isAnalyzing = false
    @Published var lastResult: VisionAnalysisResult?
    @Published var lastError: String?
    @Published var isOffline = false
    
    private var apiKey: String {
        UserDefaults.standard.string(forKey: "geminiAPIKey") ?? ""
    }
    
    /// API keys for rotation (comma-separated in UserDefaults)
    private var apiKeys: [String] {
        let keysString = UserDefaults.standard.string(forKey: "geminiAPIKeys") ?? ""
        return keysString
            .components(separatedBy: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }
    
    private let geminiEndpoint = "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent"
    
    private var lastAutoScanTime: Date = .distantPast
    private var autoScanInterval: TimeInterval {
        UserDefaults.standard.object(forKey: "scanInterval") as? Double ?? 2.5
    }
    private var analysisTask: Task<Void, Never>?
    private var apiKeyRequests: [String] = []
    private var currentKeyIndex = 0
    
    var isAppleAIAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(iOS 27, *) {
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }
    
    private init() {}
    
    deinit {
        analysisTask?.cancel()
    }
    
    // MARK: - Public API
    
    func analyzeIfNeeded(pixelBuffer: CVPixelBuffer, autoScanEnabled: Bool) {
        guard autoScanEnabled else { return }

        let now = Date()
        guard now.timeIntervalSince(lastAutoScanTime) >= autoScanInterval else { return }
        lastAutoScanTime = now

        analyzeFrame(pixelBuffer: pixelBuffer)
    }
    
    func analyzeNow(pixelBuffer: CVPixelBuffer) {
        analyzeFrame(pixelBuffer: pixelBuffer)
    }
    
    // MARK: - Private Implementation
    
    private func analyzeFrame(pixelBuffer: CVPixelBuffer) {
        guard !isAnalyzing else { return }
        
        isAnalyzing = true
        lastError = nil
        
        analysisTask = Task {
            var result: VisionAnalysisResult?
            
            if preferAppleAI && isAppleAIAvailable {
                do {
                    result = try await queryAppleAI(pixelBuffer: pixelBuffer)
                    activeEngine = "Apple AI"
                } catch {
                    // Fallback to Gemini on error
                    result = try? await queryGemini(pixelBuffer: pixelBuffer, apiKeyIndex: 0)
                    activeEngine = "Gemini"
                }
            } else {
                result = try? await queryGemini(pixelBuffer: pixelBuffer, apiKeyIndex: 0)
                activeEngine = "Gemini"
            }
            
            await MainActor.run {
                if let result = result {
                    self.lastResult = result
                    self.isOffline = false
                } else {
                    self.lastError = "Analysis failed"
                    self.isOffline = true
                }
                self.isAnalyzing = false
            }
        }
    }
    
    private func queryAppleAI(pixelBuffer: CVPixelBuffer) async throws -> VisionAnalysisResult {
        #if canImport(FoundationModels)
        if #available(iOS 27, *) {
            let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
            let context = CIContext(options: [.useSoftwareRenderer: false])

            guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else {
                throw VisionAnalyzerError.imageProcessingFailed
            }

            let attachment = Attachment(cgImage, orientation: .right)
            let session = LanguageModelSession(instructions: """
                You are a concise photography composition coach. Evaluate the supplied camera frame.
                Return whether the composition looks balanced, one actionable tip under eight words,
                and a confidence score from zero to one.
                """)

            let response = try await session.respond(generating: CompositionFeedback.self) {
                "Evaluate the composition of this camera frame."
                attachment
            }

            let confidence = min(max(response.content.confidence, 0.0), 1.0)
            let score = Int((confidence * 100).rounded())

            return VisionAnalysisResult(
                subjectBox: NormalizedRect(x: 0.4, y: 0.35, width: 0.2, height: 0.25),
                targetBox: NormalizedRect(x: 0.4, y: 0.35, width: 0.2, height: 0.25),
                guidance: response.content.tip,
                compositionScore: score,
                isAligned: response.content.isWellComposed
            )
        }
        #endif
        throw VisionAnalyzerError.imageProcessingFailed
    }
    
    private func queryGemini(pixelBuffer: CVPixelBuffer, apiKeyIndex: Int) async throws -> VisionAnalysisResult {
        guard let jpegData = downscaleAndCompress(pixelBuffer: pixelBuffer) else {
            throw VisionAnalyzerError.imageProcessingFailed
        }
        
        return try await sendToGemini(jpegData: jpegData, apiKeyIndex: apiKeyIndex)
    }

    private func downscaleAndCompress(pixelBuffer: CVPixelBuffer) -> Data? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        let context = CIContext(options: [.useSoftwareRenderer: false])
        let extent = ciImage.extent

        guard extent.width > 0, extent.height > 0 else { return nil }

        let maxDimension: CGFloat = 512
        let scale = min(maxDimension / extent.width, maxDimension / extent.height, 1.0)
        let scaledImage = ciImage.transformed(
            by: CGAffineTransform(scaleX: scale, y: scale)
        )

        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            return nil
        }

        return UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.6)
    }
    
    private func sendToGemini(jpegData: Data, apiKeyIndex: Int) async throws -> VisionAnalysisResult {
        // Try rotating API keys on 429 errors
        var keys = apiKeys.isEmpty ? [apiKey] : apiKeys
        var lastError: Error?
        
        for (index, key) in keys.enumerated() {
            if key.isEmpty { continue }
            
            do {
                let result = try await sendToGeminiWithKey(jpegData: jpegData, apiKey: key)
                return result
            } catch VisionAnalyzerError.rateLimited {
                // Rate limited, try next key
                continue
            } catch {
                lastError = error
            }
        }
        
        // If we get here with an empty API key, throw appropriate error
        if apiKey.isEmpty && apiKeys.isEmpty {
            throw VisionAnalyzerError.apiKeyNotConfigured
        }
        
        throw lastError ?? VisionAnalyzerError.apiError(statusCode: -1, message: "Unknown error")
    }
    
    private func sendToGeminiWithKey(jpegData: Data, apiKey: String) async throws -> VisionAnalysisResult {
        guard !apiKey.isEmpty else { throw VisionAnalyzerError.apiKeyNotConfigured }
        
        let base64Image = jpegData.base64EncodedString()
        let request = buildGeminiRequest(base64Image: base64Image)
        let requestData = try JSONEncoder().encode(request)
        
        guard var components = URLComponents(string: geminiEndpoint) else {
            throw VisionAnalyzerError.invalidResponse
        }
        guard let requestURL = components.url else {
            throw VisionAnalyzerError.invalidResponse
        }
        var urlRequest = URLRequest(url: requestURL)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.httpBody = requestData
        urlRequest.timeoutInterval = 30
        
        var (data, response): (Data, URLResponse)
        do {
            (data, response) = try await URLSession.shared.data(for: urlRequest)
        } catch {
            throw VisionAnalyzerError.apiError(statusCode: -1, message: "Network error")
        }
        
        guard let httpResponse = response as? HTTPURLResponse else { throw VisionAnalyzerError.invalidResponse }
        
        if httpResponse.statusCode == 429 { throw VisionAnalyzerError.rateLimited }
        
        guard 200...299 ~= httpResponse.statusCode else {
            throw VisionAnalyzerError.apiError(statusCode: httpResponse.statusCode, message: "API Error")
        }
        
        let geminiResponse = try JSONDecoder().decode(GeminiResponse.self, from: data)
        
        guard let text = geminiResponse.candidates.first?.content.parts.first?.text,
              let resultData = text.data(using: .utf8),
              let result = try? JSONDecoder().decode(VisionAnalysisResult.self, from: resultData) else {
            throw VisionAnalyzerError.parseError
        }
        
        return result
    }
    
    private func buildGeminiRequest(base64Image: String) -> GeminiRequest {
        let systemPrompt = """
        You are a professional photography composition analyzer. Analyze the image and return ONLY raw JSON with this exact structure:
        {
          "subject_box": {"x": 0.0, "y": 0.0, "width": 0.0, "height": 0.0},
          "target_box": {"x": 0.0, "y": 0.0, "width": 0.0, "height": 0.0},
          "guidance": "Short 3-5 word tip like Tilt slightly left or Step back for headroom",
          "composition_score": 85,
          "is_aligned": false
        }
        
        Coordinates are normalized (0.0 to 1.0) representing where the main subject currently is (subject_box) and where it should be positioned for best aesthetic framing (target_box).
        """
        
        let responseSchema = GeminiRequest.ResponseSchema(
            type: "object",
            properties: [
                "subject_box": GeminiRequest.Property(type: "object", format: nil, description: "Current subject bounding box", properties: ["x": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0), "y": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0), "width": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0), "height": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0)], required: ["x", "y", "width", "height"], items: nil, minimum: nil, maximum: nil),
                "target_box": GeminiRequest.Property(type: "object", format: nil, description: "Ideal subject position", properties: ["x": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0), "y": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0), "width": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0), "height": GeminiRequest.Property(type: "number", format: "double", description: nil, properties: nil, required: nil, items: nil, minimum: 0.0, maximum: 1.0)], required: ["x", "y", "width", "height"], items: nil, minimum: nil, maximum: nil),
                "guidance": GeminiRequest.Property(type: "string", format: nil, description: "Short 3-5 word tip", properties: nil, required: nil, items: nil, minimum: nil, maximum: nil),
                "composition_score": GeminiRequest.Property(type: "integer", format: nil, description: "Score 0-100", properties: nil, required: nil, items: nil, minimum: 0, maximum: 100),
                "is_aligned": GeminiRequest.Property(type: "boolean", format: nil, description: "Is aligned", properties: nil, required: nil, items: nil, minimum: nil, maximum: nil)
            ],
            required: ["subject_box", "target_box", "guidance", "composition_score", "is_aligned"]
        )
        
        return GeminiRequest(
            contents: [GeminiRequest.Content(parts: [GeminiRequest.Part(text: nil, inlineData: GeminiRequest.InlineData(mimeType: "image/jpeg", data: base64Image))])],
            systemInstruction: GeminiRequest.SystemInstruction(parts: [GeminiRequest.Part(text: systemPrompt, inlineData: nil)]),
            generationConfig: GeminiRequest.GenerationConfig(responseMimeType: "application/json", responseSchema: responseSchema)
        )
    }
}

// MARK: - API Request/Response Models

private struct GeminiRequest: Codable {
    let contents: [Content]
    let systemInstruction: SystemInstruction
    let generationConfig: GenerationConfig
    
    struct Content: Codable {
        let parts: [Part]
    }
    
    struct Part: Codable {
        let text: String?
        let inlineData: InlineData?
        
        enum CodingKeys: String, CodingKey {
            case text
            case inlineData = "inline_data"
        }
    }
    
    struct InlineData: Codable {
        let mimeType: String
        let data: String
        
        enum CodingKeys: String, CodingKey {
            case mimeType = "mime_type"
            case data
        }
    }
    
    struct SystemInstruction: Codable {
        let parts: [Part]
    }
    
    struct GenerationConfig: Codable {
        let responseMimeType: String
        let responseSchema: ResponseSchema
        
        enum CodingKeys: String, CodingKey {
            case responseMimeType = "response_mime_type"
            case responseSchema = "response_schema"
        }
    }
    
    struct ResponseSchema: Codable {
        let type: String
        let properties: [String: Property]
        let required: [String]
    }
    
    struct Property: Codable {
        let type: String
        let format: String?
        let description: String?
        let properties: [String: Property]?
        let required: [String]?
        let items: Property?
        let minimum: Double?
        let maximum: Double?
    }
}

private struct GeminiResponse: Codable {
    let candidates: [Candidate]
    
    struct Candidate: Codable {
        let content: Content
        
        struct Content: Codable {
            let parts: [Part]
            
            struct Part: Codable {
                let text: String
            }
        }
    }
}

enum VisionAnalyzerError: LocalizedError {
    case apiKeyNotConfigured
    case invalidResponse
    case apiError(statusCode: Int, message: String)
    case parseError
    case imageProcessingFailed
    case rateLimited
}
