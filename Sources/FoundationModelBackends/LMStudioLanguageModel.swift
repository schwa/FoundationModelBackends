import Foundation
import FoundationModels

public struct LMStudioLanguageModel: LanguageModel {
    public typealias Executor = LMStudioExecutor

    public var model: String
    public var endpoint: URL
    public var maxTokens: Int

    public init(model: String, endpoint: URL = URL(string: "http://localhost:1234/v1/chat/completions")!, maxTokens: Int = 4096) {
        self.model = model
        self.endpoint = endpoint
        self.maxTokens = maxTokens
    }

    public var capabilities: LanguageModelCapabilities {
        LanguageModelCapabilities([.guidedGeneration])
    }

    public var executorConfiguration: LMStudioExecutor.Configuration {
        .init(model: model, endpoint: endpoint, maxTokens: maxTokens, apiKey: nil)
    }
}

public struct LMStudioExecutor: LanguageModelExecutor {
    public typealias Model = LMStudioLanguageModel

    public struct Configuration: Hashable, Sendable {
        public var model: String
        public var endpoint: URL
        public var maxTokens: Int
        public var apiKey: String?

        public init(model: String, endpoint: URL, maxTokens: Int, apiKey: String?) {
            self.model = model
            self.endpoint = endpoint
            self.maxTokens = maxTokens
            self.apiKey = apiKey
        }
    }

    private let configuration: Configuration

    public init(configuration: Configuration) {
        self.configuration = configuration
    }

    public func respond(to request: LanguageModelExecutorGenerationRequest, model: LMStudioLanguageModel, streamingInto channel: LanguageModelExecutorGenerationChannel) async throws {
        try await Self.respond(to: request, configuration: configuration, streamingInto: channel)
    }

    static func respond(to request: LanguageModelExecutorGenerationRequest, configuration: Configuration, streamingInto channel: LanguageModelExecutorGenerationChannel) async throws {
        let body = ChatRequest(
            model: configuration.model,
            messages: Self.messages(from: request.transcript),
            temperature: request.generationOptions.temperature,
            maxTokens: request.generationOptions.maximumResponseTokens ?? configuration.maxTokens,
            responseFormat: request.schema.map { .init(type: "json_schema", jsonSchema: .init(name: "response", strict: true, schema: $0)) }
        )
        var urlRequest = URLRequest(url: configuration.endpoint)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let apiKey = configuration.apiKey {
            urlRequest.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        urlRequest.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        guard let response = response as? HTTPURLResponse else {
            throw LMStudioError.transport
        }
        guard (200..<300).contains(response.statusCode) else {
            throw LMStudioError.http(status: response.statusCode, body: String(data: data, encoding: .utf8) ?? "")
        }
        let result = try JSONDecoder().decode(ChatResponse.self, from: data)
        guard let text = result.choices.first?.message.content else {
            throw LMStudioError.emptyResponse
        }
        await channel.send(.response(action: .appendText(text, segmentID: nil, tokenCount: result.usage?.completionTokens ?? 0)))
        if let usage = result.usage {
            await channel.send(.response(action: .updateUsage(
                input: .init(totalTokenCount: usage.promptTokens, cachedTokenCount: 0),
                output: .init(totalTokenCount: usage.completionTokens, reasoningTokenCount: 0)
            )))
        }
    }

    private static func messages(from transcript: Transcript) -> [ChatMessage] {
        transcript.compactMap { entry in
            switch entry {
            case .instructions(let instructions):
                return ChatMessage(role: "system", content: text(from: instructions.segments))
            case .prompt(let prompt):
                return ChatMessage(role: "user", content: text(from: prompt.segments))
            case .response(let response):
                return ChatMessage(role: "assistant", content: text(from: response.segments))
            case .toolCalls, .toolOutput, .reasoning:
                return nil
            @unknown default:
                return nil
            }
        }
    }

    private static func text(from segments: [Transcript.Segment]) -> String {
        segments.compactMap { segment in
            guard case .text(let text) = segment else {
                return nil
            }
            return text.content
        }.joined(separator: "\n")
    }
}

public enum LMStudioError: Error, LocalizedError {
    case transport
    case http(status: Int, body: String)
    case emptyResponse

    public var errorDescription: String? {
        switch self {
        case .transport:
            return "LM Studio returned a non-HTTP response."
        case .http(let status, let body):
            return "LM Studio error (HTTP \(status)): \(body)"
        case .emptyResponse:
            return "LM Studio returned no response text."
        }
    }
}

private struct ChatRequest: Encodable {
    var model: String
    var messages: [ChatMessage]
    var temperature: Double?
    var maxTokens: Int
    var responseFormat: ResponseFormat?

    struct ResponseFormat: Encodable {
        var type: String
        var jsonSchema: JSONSchema

        enum CodingKeys: String, CodingKey {
            case type
            case jsonSchema = "json_schema"
        }

        struct JSONSchema: Encodable {
            var name: String
            var strict: Bool
            var schema: GenerationSchema
        }
    }

    enum CodingKeys: String, CodingKey {
        case model, messages, temperature
        case maxTokens = "max_tokens"
        case responseFormat = "response_format"
    }
}

private struct ChatMessage: Codable {
    var role: String
    var content: String
}

private struct ChatResponse: Decodable {
    var choices: [Choice]
    var usage: Usage?

    struct Choice: Decodable {
        var message: ChatMessage
    }

    struct Usage: Decodable {
        var promptTokens: Int
        var completionTokens: Int

        enum CodingKeys: String, CodingKey {
            case promptTokens = "prompt_tokens"
            case completionTokens = "completion_tokens"
        }
    }
}
