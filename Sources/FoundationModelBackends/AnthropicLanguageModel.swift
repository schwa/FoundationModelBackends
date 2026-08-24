import Foundation
import FoundationModels
import ImageIO
import UniformTypeIdentifiers

/// A ``FoundationModels/LanguageModel`` backed by Anthropic's Messages API.
///
/// In OS 27 the Foundation Models framework gained a `LanguageModel` protocol
/// that lets any backend — a cloud API, a local engine, or the on-device model
/// — plug into `LanguageModelSession` with the same API surface as Apple's
/// built-in models. This type adopts that protocol so we can keep targeting
/// Claude while deleting our former `PluggableFoundationModels` shim.
///
/// The model itself is intentionally light: it only declares its capabilities
/// and the configuration used to build an ``AnthropicExecutor``, which does the
/// actual networking. Structured output is produced via tool use — a synthetic
/// `respond` tool whose input schema is the request's ``GenerationSchema``.
public struct AnthropicLanguageModel: LanguageModel {
    public typealias Executor = AnthropicExecutor

    public var apiKey: String
    public var model: String
    public var maxTokens: Int
    public var endpoint: URL
    public var anthropicVersion: String

    public init(
        apiKey: String,
        model: String = "claude-sonnet-4-5",
        maxTokens: Int = 4096,
        endpoint: URL = URL(string: "https://api.anthropic.com/v1/messages")!,
        anthropicVersion: String = "2023-06-01"
    ) {
        self.apiKey = apiKey
        self.model = model
        self.maxTokens = maxTokens
        self.endpoint = endpoint
        self.anthropicVersion = anthropicVersion
    }

    public var capabilities: LanguageModelCapabilities {
        LanguageModelCapabilities([.guidedGeneration, .vision])
    }

    public var executorConfiguration: AnthropicExecutor.Configuration {
        AnthropicExecutor.Configuration(
            apiKey: apiKey,
            model: model,
            maxTokens: maxTokens,
            endpoint: endpoint,
            anthropicVersion: anthropicVersion
        )
    }
}

/// The executor that translates a Foundation Models generation request into an
/// Anthropic Messages API call and streams the result back through the channel.
public struct AnthropicExecutor: LanguageModelExecutor {
    public typealias Model = AnthropicLanguageModel

    /// Backend configuration. Must be `Hashable & Sendable`; the framework
    /// instantiates the executor from this value, so it carries everything the
    /// network call needs (the `URLSession` is always `.shared`).
    public struct Configuration: Hashable, Sendable {
        public var apiKey: String
        public var model: String
        public var maxTokens: Int
        public var endpoint: URL
        public var anthropicVersion: String
    }

    private let configuration: Configuration

    public init(configuration: Configuration) {
        self.configuration = configuration
    }

    public func respond(
        to request: LanguageModelExecutorGenerationRequest,
        model: AnthropicLanguageModel,
        streamingInto channel: LanguageModelExecutorGenerationChannel
    ) async throws {
        let respondToolName = "respond"
        let (system, messages) = try Self.translate(request.transcript)

        var tools: [WireTool] = []
        var toolChoice: WireToolChoice?
        if let schema = request.schema {
            // Force structured output by exposing a single `respond` tool whose
            // input schema is the requested generation schema, and requiring it.
            tools = [WireTool(name: respondToolName, description: "Return the final structured response.", input_schema: schema)]
            toolChoice = WireToolChoice(type: "tool", name: respondToolName)
        }

        let body = RequestBody(
            model: configuration.model,
            max_tokens: request.generationOptions.maximumResponseTokens ?? configuration.maxTokens,
            temperature: request.generationOptions.temperature,
            system: system,
            tool_choice: toolChoice,
            tools: tools.isEmpty ? nil : tools,
            messages: messages
        )

        let data = try await postJSON(body)
        let decoded = try JSONDecoder().decode(MessagesResponse.self, from: data)
        let inputTokens = decoded.usage?.input_tokens ?? 0
        let outputTokens = decoded.usage?.output_tokens ?? 0

        if request.schema != nil {
            // Guided generation: the structured output is the `respond` tool's
            // input. Forward its JSON verbatim as response text; the framework
            // decodes it against the schema into the caller's Generable type.
            for block in decoded.content where block.type == "tool_use" {
                guard block.name == respondToolName, let input = block.input else { continue }
                let json = String(data: input, encoding: .utf8) ?? "{}"
                await channel.send(.response(action: .appendText(json, segmentID: nil, tokenCount: outputTokens)))
                await sendUsage(on: channel, input: inputTokens, output: outputTokens)
                return
            }
            throw AnthropicError.noStructuredOutput(String(data: data, encoding: .utf8) ?? "")
        } else {
            // Plain text path: concatenate any text blocks and stream them back.
            let text = decoded.content
                .filter { $0.type == "text" }
                .compactMap(\.text)
                .joined()
            await channel.send(.response(action: .appendText(text, segmentID: nil, tokenCount: outputTokens)))
            await sendUsage(on: channel, input: inputTokens, output: outputTokens)
        }
    }

    private func sendUsage(
        on channel: LanguageModelExecutorGenerationChannel,
        input: Int,
        output: Int
    ) async {
        await channel.send(.response(action: .updateUsage(
            input: .init(totalTokenCount: input, cachedTokenCount: 0),
            output: .init(totalTokenCount: output, reasoningTokenCount: 0)
        )))
    }

    // MARK: - Networking

    private func postJSON(_ body: some Encodable) async throws -> Data {
        var request = URLRequest(url: configuration.endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(configuration.apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue(configuration.anthropicVersion, forHTTPHeaderField: "anthropic-version")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw AnthropicError.transport
        }
        guard (200..<300).contains(http.statusCode) else {
            throw AnthropicError.http(status: http.statusCode, body: String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    // MARK: - Transcript translation

    private static func translate(_ transcript: Transcript) throws -> (system: String?, messages: [WireMessage]) {
        var system: String?
        var messages: [WireMessage] = []
        for entry in transcript {
            switch entry {
            case .instructions(let instructions):
                system = text(from: instructions.segments)
            case .prompt(let prompt):
                messages.append(WireMessage(role: "user", content: try content(from: prompt.segments)))
            case .response(let response):
                messages.append(WireMessage(role: "assistant", content: try content(from: response.segments)))
            case .toolCalls, .toolOutput, .reasoning:
                continue
            @unknown default:
                continue
            }
        }
        return (system, messages)
    }

    private static func text(from segments: [Transcript.Segment]) -> String {
        segments.compactMap { segment in
            if case .text(let textSegment) = segment {
                return textSegment.content
            }
            return nil
        }
        .joined(separator: "\n")
    }

    private static func content(from segments: [Transcript.Segment]) throws -> [WireContent] {
        try segments.compactMap { segment in
            switch segment {
            case .text(let text):
                return .text(text.content)
            case .attachment(let attachment):
                guard case .image(let image) = attachment.content else {
                    return nil
                }
                return .image(try pngData(from: image).base64EncodedString())
            case .structure:
                return nil
            @unknown default:
                return nil
            }
        }
    }

    private static func pngData(from image: Transcript.ImageAttachment) throws -> Data {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else {
            throw AnthropicError.imageEncodingFailed
        }
        CGImageDestinationAddImage(destination, image.cgImage, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw AnthropicError.imageEncodingFailed
        }
        return data as Data
    }
}

// MARK: - Errors

public enum AnthropicError: Error, LocalizedError {
    case transport
    case http(status: Int, body: String)
    case noStructuredOutput(String)
    case imageEncodingFailed

    public var errorDescription: String? {
        switch self {
        case .transport:
            return "The Anthropic API returned a non-HTTP response."
        case .http(let status, let body):
            return "Anthropic API error (HTTP \(status)): \(body)"
        case .noStructuredOutput(let raw):
            return "No structured tool_use block in Anthropic response: \(raw)"
        case .imageEncodingFailed:
            return "The image could not be encoded for the Anthropic API."
        }
    }
}

// MARK: - Wire types

private struct WireToolChoice: Encodable {
    var type: String
    var name: String?
}

private struct WireTool: Encodable {
    var name: String
    var description: String
    /// `GenerationSchema` is `Codable` and serializes to JSON Schema, which is
    /// exactly the shape Anthropic expects for a tool's `input_schema`.
    var input_schema: GenerationSchema
}

private struct RequestBody: Encodable {
    var model: String
    var max_tokens: Int
    var temperature: Double?
    var system: String?
    var tool_choice: WireToolChoice?
    var tools: [WireTool]?
    var messages: [WireMessage]
}

private struct WireMessage: Encodable {
    var role: String
    var content: [WireContent]
}

private enum WireContent: Encodable {
    case text(String)
    case image(String)

    private enum CodingKeys: String, CodingKey { case type, text, source }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .text(let text):
            try container.encode("text", forKey: .type)
            try container.encode(text, forKey: .text)
        case .image(let data):
            try container.encode("image", forKey: .type)
            try container.encode(WireImageSource(type: "base64", media_type: "image/png", data: data), forKey: .source)
        }
    }
}

private struct WireImageSource: Encodable {
    var type: String
    var media_type: String
    var data: String
}

private struct MessagesResponse: Decodable {
    var content: [ContentBlock]
    var usage: Usage?

    struct Usage: Decodable {
        var input_tokens: Int?
        var output_tokens: Int?
    }

    struct ContentBlock: Decodable {
        var type: String
        var text: String?
        var id: String?
        var name: String?
        /// Raw JSON of `input` for `tool_use` blocks, captured verbatim.
        var input: Data?

        private enum CodingKeys: String, CodingKey { case type, text, id, name, input }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            type = try container.decode(String.self, forKey: .type)
            text = try container.decodeIfPresent(String.self, forKey: .text)
            id = try container.decodeIfPresent(String.self, forKey: .id)
            name = try container.decodeIfPresent(String.self, forKey: .name)
            if container.contains(.input) {
                let any = try container.decode(AnyCodable.self, forKey: .input)
                input = try JSONEncoder().encode(any)
            } else {
                input = nil
            }
        }
    }
}

/// Minimal type-erased JSON value used to round-trip Anthropic's tool input.
private struct AnyCodable: Codable {
    let value: Any

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            value = NSNull()
        } else if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map(\.value)
        } else if let object = try? container.decode([String: AnyCodable].self) {
            value = object.mapValues(\.value)
        } else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unsupported JSON value")
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case is NSNull: try container.encodeNil()
        case let bool as Bool: try container.encode(bool)
        case let int as Int: try container.encode(int)
        case let double as Double: try container.encode(double)
        case let string as String: try container.encode(string)
        case let array as [Any]: try container.encode(array.map(AnyCodable.init(value:)))
        case let object as [String: Any]: try container.encode(object.mapValues(AnyCodable.init(value:)))
        default:
            throw EncodingError.invalidValue(value, .init(codingPath: encoder.codingPath, debugDescription: "Unsupported"))
        }
    }

    init(value: Any) { self.value = value }
}
