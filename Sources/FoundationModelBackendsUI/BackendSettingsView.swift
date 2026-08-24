import SwiftUI

public enum ModelBackend: String, CaseIterable, Identifiable, Sendable {
    case anthropic
    case openAI
    case lmStudio

    public var id: Self { self }

    public var name: LocalizedStringResource {
        switch self {
        case .anthropic: "Anthropic"
        case .openAI: "OpenAI"
        case .lmStudio: "LM Studio"
        }
    }
}

public struct BackendSettingsView: View {
    private let backends: [ModelBackend]

    public init(backends: [ModelBackend]) {
        self.backends = backends
    }

    public var body: some View {
        Form {
            ForEach(backends) { backend in
                Section(backend.name) {
                    LabeledContent("Service") {
                        Text(backend.name)
                    }
                }
            }
        }
    }
}

#Preview {
    BackendSettingsView(backends: [.anthropic, .openAI])
}
