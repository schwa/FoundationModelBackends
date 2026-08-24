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
    @AppStorage("FoundationModelBackends.preferredBackend") private var preferredBackendRawValue = ""
    @State private var selectedBackend: ModelBackend?
    @State private var apiKeys: [ModelBackend: String] = [:]
    @State private var credentialError: String?

    public init(backends: [ModelBackend]) {
        self.backends = backends
        _selectedBackend = State(initialValue: backends.first)
    }

    public var body: some View {
        Form {
            if backends.count > 1 {
                Picker("Service", selection: $selectedBackend) {
                    ForEach(backends) { backend in
                        Text(backend.name).tag(Optional(backend))
                    }
                }
            }
            if let backend = selectedBackend {
                Section(backend.name) {
                    if backend != .lmStudio {
                        SecureField("API Key", text: apiKeyBinding(for: backend))
                            .textContentType(.password)
                    }
                }
            }
            if let credentialError {
                Text(credentialError)
                    .foregroundStyle(.red)
            }
        }
        .task {
            if let preferredBackend = ModelBackend(rawValue: preferredBackendRawValue), backends.contains(preferredBackend) {
                selectedBackend = preferredBackend
            }
            for backend in backends where backend != .lmStudio {
                do {
                    apiKeys[backend] = try CredentialStore.value(for: backend)
                } catch {
                    credentialError = error.localizedDescription
                }
            }
        }
        .onChange(of: selectedBackend) { _, backend in
            if let backend {
                preferredBackendRawValue = backend.rawValue
            }
        }
    }

    private func apiKeyBinding(for backend: ModelBackend) -> Binding<String> {
        Binding(
            get: { apiKeys[backend, default: ""] },
            set: { value in
                apiKeys[backend] = value
                do {
                    try CredentialStore.set(value, for: backend)
                    credentialError = nil
                } catch {
                    credentialError = error.localizedDescription
                }
            }
        )
    }
}

#Preview {
    BackendSettingsView(backends: [.anthropic, .openAI])
}
