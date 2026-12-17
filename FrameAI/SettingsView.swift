import SwiftUI
#if canImport(Security)
import Security
#endif
import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

// MARK: - Settings View

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey: String = APIKeyStore.read()
    @AppStorage("preferAppleAI") private var preferAppleAI: Bool = true
    @AppStorage("hapticsEnabled") private var hapticsEnabled: Bool = true
    @AppStorage("soundEnabled") private var soundEnabled: Bool = true
    @AppStorage("scanInterval") private var scanInterval: Double = 2.0
    @AppStorage("aspectRatio") private var aspectRatio: AspectRatio = .fourThree
    
    @State private var showKey = false
    @State private var testResult: String?
    @State private var isTesting = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                
                Form {
                    // Apple AI Section
                    Section {
                        ToggleRow(icon: "brain.head.profile", color: .indigo, title: "Prefer On-Device Apple AI", isOn: $preferAppleAI)
                        
                        #if canImport(FoundationModels)
                        HStack {
                            Text("Engine Status")
                                .foregroundStyle(.white.opacity(0.7))
                            Spacer()
                            Text(appleAIStatus.text)
                                .foregroundStyle(appleAIStatus.color)
                        }
                        .font(.caption)
                        #endif
                    } header: {
                        Text("On-Device AI")
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    
                    // API Key Section
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "key.fill")
                                    .foregroundStyle(.orange)
                                Text("Gemini API Key")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                            }
                            
                            Text("Get your key at makersuite.google.com")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.5))
                            
                            HStack {
                                Group {
                                    if showKey {
                                        TextField("YOUR_GEMINI_API_KEY", text: $apiKey)
                                    } else {
                                        SecureField("YOUR_GEMINI_API_KEY", text: $apiKey)
                                    }
                                }
                                .textFieldStyle(.roundedBorder)
                                .textContentType(.password)
                                .autocorrectionDisabled()
                                .textInputAutocapitalization(.never)

                                Button(action: { showKey.toggle() }) {
                                    Image(systemName: showKey ? "eye.slash" : "eye")
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                                .accessibilityLabel(showKey ? "Hide API key" : "Show API key")
                            }
                            
                            if !apiKey.isEmpty {
                                HStack(spacing: 12) {
                                    Button(action: testAPIKey) {
                                        HStack(spacing: 6) {
                                            if isTesting { ProgressView().scaleEffect(0.7) }
                                            else { Image(systemName: "checkmark.shield") }
                                            Text(isTesting ? "Testing..." : "Test Key")
                                        }
                                        .font(.caption.weight(.medium))
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .disabled(isTesting || apiKey.isEmpty)
                                    
                                    if let result = testResult {
                                        Text(result)
                                            .font(.caption)
                                            .foregroundStyle(result.hasPrefix("✓") ? .green : .red)
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("API Configuration")
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    
                    // Scan Settings
                    Section {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack {
                                Image(systemName: "timer").foregroundStyle(.blue)
                                Text("Auto-Scan Interval").foregroundStyle(.white)
                            }
                            
                            VStack(spacing: 8) {
                                HStack {
                                    Text("\(scanInterval, specifier: "%.1f")s")
                                        .font(.system(.title3, design: .monospaced).weight(.bold))
                                        .foregroundStyle(.orange)
                                        .frame(width: 60, alignment: .trailing)
                                    Slider(value: $scanInterval, in: 1.5...4.0, step: 0.5).tint(.orange)
                                }
                                Text("How often to analyze frames in Auto-Scan mode")
                                    .font(.caption).foregroundStyle(.white.opacity(0.5))
                            }
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("Scan Settings").foregroundStyle(.white.opacity(0.7))
                    }
                    
                    // Feedback Settings
                    Section {
                        ToggleRow(icon: "iphone.gen3.radiowaves.left.and.right", color: .purple, title: "Haptics", isOn: $hapticsEnabled)
                        ToggleRow(icon: "speaker.wave.2", color: .green, title: "Sound Cues", isOn: $soundEnabled)
                    } header: {
                        Text("Feedback").foregroundStyle(.white.opacity(0.7))
                    }
                    
                    // Camera Settings
                    Section {
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Image(systemName: "rectangle.ratio").foregroundStyle(.cyan)
                                Text("Default Aspect Ratio").foregroundStyle(.white)
                            }
                            Picker("", selection: $aspectRatio) {
                                ForEach(AspectRatio.allCases) { ratio in
                                    Text(ratio.displayName).tag(ratio)
                                }
                            }.pickerStyle(.segmented)
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("Camera").foregroundStyle(.white.opacity(0.7))
                    }
                    
                    // About
                    Section {
                        VStack(spacing: 8) {
                            HStack {
                                Image(systemName: "info.circle").foregroundStyle(.blue)
                                Text("FrameAI v1.0").foregroundStyle(.white)
                                Spacer()
                            }
                            Text("Real-time composition analysis using on-device sensors and AI.")
                                .font(.caption).foregroundStyle(.white.opacity(0.5))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.vertical, 4)
                    } header: {
                        Text("About").foregroundStyle(.white.opacity(0.7))
                    }
                }
                .scrollContentBackground(.hidden)
                .background(Color.black)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }.foregroundStyle(.white)
                }
            }
        }
        .preferredColorScheme(.dark)
        .onChange(of: apiKey) { _, newValue in
            APIKeyStore.save(newValue)
        }
    }
    
    private var appleAIStatus: (text: String, color: Color) {
        #if canImport(FoundationModels)
        if #available(iOS 27.0, *) {
            return SystemLanguageModel.default.isAvailable
                ? ("Ready", .green)
                : ("Unavailable", .red)
        }
        #endif
        return ("Requires iOS 27", .secondary)
    }

    private func testAPIKey() {
        isTesting = true; testResult = nil
        Task {
            do {
                guard let components = URLComponents(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent"),
                      let url = components.url else {
                    throw URLError(.badURL)
                }
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONEncoder().encode(["contents": [["parts": [["text": "test"]]]]])
                request.timeoutInterval = 10
                
                let (_, response) = try await URLSession.shared.data(for: request)
                if let http = response as? HTTPURLResponse {
                    await MainActor.run {
                        if 200...299 ~= http.statusCode {
                            testResult = "✓ API key works"
                        } else {
                            testResult = "✕ Request failed (\(http.statusCode))"
                        }
                        isTesting = false
                    }
                }
            } catch {
                await MainActor.run {
                    testResult = "✕ Network error"
                    isTesting = false
                }
            }
        }
    }
}

// MARK: - Toggle Row Helper

struct ToggleRow: View {
    let icon: String; let color: Color; let title: String; @Binding var isOn: Bool
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 18)).foregroundStyle(color).frame(width: 28)
            Text(title).foregroundStyle(.white)
            Spacer()
            Toggle("", isOn: $isOn).tint(color)
        }.padding(.vertical, 4)
    }
}

// MARK: - Aspect Ratio Enum

enum AspectRatio: String, CaseIterable, Identifiable {
    case fourThree = "4:3"; case sixteenNine = "16:9"; case oneOne = "1:1"
    var id: String { rawValue }
    var displayName: String { rawValue }
    var dimensions: (width: CGFloat, height: CGFloat) {
        switch self {
        case .fourThree: return (4, 3)
        case .sixteenNine: return (16, 9)
        case .oneOne: return (1, 1)
        }
    }
    func cropRect(for previewRect: CGRect) -> CGRect {
        let targetAspect = dimensions.width / dimensions.height
        let previewAspect = previewRect.width / previewRect.height
        if targetAspect > previewAspect {
            let newHeight = previewRect.width / targetAspect
            let yOffset = (previewRect.height - newHeight) / 2
            return CGRect(x: previewRect.minX, y: previewRect.minY + yOffset, width: previewRect.width, height: newHeight)
        } else {
            let newWidth = previewRect.height * targetAspect
            let xOffset = (previewRect.width - newWidth) / 2
            return CGRect(x: previewRect.minX + xOffset, y: previewRect.minY, width: newWidth, height: previewRect.height)
        }
    }
}


enum APIKeyStore {
    private static let service = Bundle.main.bundleIdentifier ?? "com.frameai.FrameAI"
    private static let account = "gemini-api-key"

    static func read() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8) {
            return value
        }

        let legacyValue = UserDefaults.standard.string(forKey: "geminiAPIKey") ?? ""
        if !legacyValue.isEmpty {
            if save(legacyValue) {
                UserDefaults.standard.removeObject(forKey: "geminiAPIKey")
            }
            return legacyValue
        }

        return ""
    }

    @discardableResult
    static func save(_ value: String) -> Bool {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        if value.isEmpty {
            let status = SecItemDelete(query as CFDictionary)
            return status == errSecSuccess || status == errSecItemNotFound
        }

        guard let data = value.data(using: .utf8) else { return false }

        let attributes: [String: Any] = [
            kSecValueData as String: data
        ]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)

        if updateStatus == errSecItemNotFound {
            var newItem = query
            newItem[kSecValueData as String] = data
            newItem[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            return SecItemAdd(newItem as CFDictionary, nil) == errSecSuccess
        }

        return updateStatus == errSecSuccess
    }
}

