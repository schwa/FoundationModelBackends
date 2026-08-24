import Foundation
import FoundationModels

public struct OpenAILanguageModel: LanguageModel {
    public typealias Executor = OpenAIExecutor

    public var apiKey: String
    public var model: String
    public var endpoint: URL
    public var maxTokens: Int

    public init(apiKey: String, model: String = "gpt-5-mini", endpoint: URL = URL(string: "https://api.openai.com/v1/chat/completions")!, maxTokens: Int = 4096) {
        self.apiKey = apiKey
        self.model = model
        self.endpoint = endpoint
        self.maxTokens = maxTokens
    }

    public var capabilities: LanguageModelCapabilities {
        LanguageModelCapabilities([.guidedGeneration, .vision])
    }

    public var executorConfiguration: OpenAIExecutor.Configuration {
        .init(apiKey: apiKey, model: model, endpoint: endpoint, maxTokens: maxTokens)
    }
}

public struct OpenAIExecutor: LanguageModelExecutor {
    public typealias Model = OpenAILanguageModel

    public struct Configuration: Hashable, Sendable {
        public var apiKey: String
        public var model: String
        public var endpoint: URL
        public var maxTokens: Int

        public init(apiKey: String, model: String, endpoint: URL, maxTokens: Int) {
            self.apiKey = apiKey
            self.model = model
            self.endpoint = endpoint
            self.maxTokens = maxTokens
        }
    }

    private let configuration: Configuration

    public init(configuration: Configuration) {
        self.configuration = configuration
    }

    public func respond(to request: LanguageModelExecutorGenerationRequest, model: OpenAILanguageModel, streamingInto channel: LanguageModelExecutorGenerationChannel) async throws {
        try await LMStudioExecutor.respond(
            to: request,
            configuration: .init(model: configuration.model, endpoint: configuration.endpoint, maxTokens: configuration.maxTokens, apiKey: configuration.apiKey),
            streamingInto: channel
        )
    }
}
