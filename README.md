# FoundationModelBackends

`LanguageModel` backends for Apple's [FoundationModels](https://developer.apple.com/documentation/foundationmodels) framework.

Provides drop-in backends that conform to the `LanguageModel` protocol so they can be used anywhere `LanguageModelSession` accepts the on-device model.

## Backends

- `AnthropicLanguageModel` — Anthropic Messages API (Claude). Supports guided generation via the `respond` tool pattern.

## Requirements

- macOS 27 / iOS 27 / visionOS 27
- Swift 6.4
