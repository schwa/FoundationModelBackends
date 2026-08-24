import Foundation
import FoundationModels
import ImageIO
import UniformTypeIdentifiers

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
        LanguageModelCapabilities([.guidedGeneration, .vision])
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
            messages: try Self.messages(from: request.transcript),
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

    private static func messages(from transcript: Transcript) throws -> [ChatMessage] {
        try transcript.compactMap { entry in
            switch entry {
            case .instructions(let instructions):
                return ChatMessage(role: "system", content: textContent(from: instructions.segments))
            case .prompt(let prompt):
                return ChatMessage(role: "user", content: try content(from: prompt.segments))
            case .response(let response):
                return ChatMessage(role: "assistant", content: textContent(from: response.segments))
            case .toolCalls, .toolOutput, .reasoning:
                return nil
            @unknown default:
                return nil
            }
        }
    }

    private static func textContent(from segments: [Transcript.Segment]) -> [ChatContent] {
        segments.compactMap { segment in
            guard case .text(let text) = segment else {
                return nil
            }
            return .text(text.content)
        }
    }

    private static func content(from segments: [Transcript.Segment]) throws -> [ChatContent] {
        try segments.compactMap { segment in
            switch segment {
            case .text(let text):
                return .text(text.content)
            case .attachment(let attachment):
                guard case .image(let image) = attachment.content else {
                    return nil
                }
                let data = NSMutableData()
                guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
                    throw LMStudioError.imageEncodingFailed
                }
                CGImageDestinationAddImage(destination, image.cgImage, nil)
                guard CGImageDestinationFinalize(destination) else {
                    throw LMStudioError.imageEncodingFailed
                }
                return .image("data:image/png;base64,\((data as Data).base64EncodedString())")
            case .structure:
                return nil
            @unknown default:
                return nil
            }
        }
    }
}

public enum LMStudioError: Error, LocalizedError {
    case transport
    case http(status: Int, body: String)
    case emptyResponse
    case imageEncodingFailed

    public var errorDescription: String? {
        switch self {
        case .transport:
            return "LM Studio returned a non-HTTP response."
        case .http(let status, let body):
            return "LM Studio error (HTTP \(status)): \(body)"
        case .emptyResponse:
            return "LM Studio returned no response text."
        case .imageEncodingFailed:
            return "The image could not be encoded for the OpenAI-compatible API."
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

private struct ChatMessage: Encodable {
    var role: String
    var content: [ChatContent]
}

private enum ChatContent: Encodable {
    case text(String)
    case image(String)

    private enum ImageCodingKeys: String, CodingKey { case url }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .image(let url):
            try container.encode("image_url", forKey: .type)
            var image = container.nestedContainer(keyedBy: ImageCodingKeys.self, forKey: .imageURL)
            try image.encode(url, forKey: .url)
        }
    }

    enum CodingKeys: String, CodingKey {
        case type, text
        case imageURL = "image_url"
    }
}

private struct ResponseMessage: Decodable {
    var content: String
}

private struct ChatResponse: Decodable {
    var choices: [Choice]
    var usage: Usage?

    struct Choice: Decodable {
        var message: ResponseMessage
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
