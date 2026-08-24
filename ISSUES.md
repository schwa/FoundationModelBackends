# ISSUES.md

File format: <https://github.com/schwa/issues-format>

---

## 1: OpenAI backend is unavailable

+++
status: closed
priority: high
kind: feature
labels: openai, backend, effort:m
created: 2026-08-24T19:46:10Z
updated: 2026-08-24T19:59:36Z
closed: 2026-08-24T19:59:36Z
+++

The package only provides an Anthropic LanguageModel backend. Applications cannot use OpenAI models through LanguageModelSession for plain-text generation.

- `2026-08-24T19:50:42Z`: Related to #4; both may share OpenAI-compatible transport and wire types.
- `2026-08-24T19:59:36Z`: Added OpenAILanguageModel with bearer authentication over the shared OpenAI-compatible chat transport. No tests: repository has no test target; build verified.

---

## 2: OpenAI backend lacks guided generation

+++
status: closed
priority: medium
kind: feature
labels: openai, guided-generation, effort:s
depends: 1
created: 2026-08-24T19:46:10Z
updated: 2026-08-24T20:05:50Z
closed: 2026-08-24T20:05:50Z
+++

OpenAI models cannot be used for schema-constrained responses through Foundation Models guided generation.

- `2026-08-24T19:50:42Z`: Related to #5; guided generation behavior should stay consistent across OpenAI-compatible backends.
- `2026-08-24T20:05:50Z`: OpenAI now declares guided generation and sends Foundation Models schemas through Chat Completions JSON Schema response format. No tests: repository has no test target; build verified.

---

## 3: OpenAI backend lacks image input

+++
status: closed
priority: medium
kind: feature
labels: openai, vision, effort:s
depends: 1
created: 2026-08-24T19:46:10Z
updated: 2026-08-24T20:07:32Z
closed: 2026-08-24T20:07:32Z
+++

OpenAI models cannot receive Foundation Models image attachments, so vision prompts are unavailable.

- `2026-08-24T19:50:42Z`: Related to #6; image translation should stay consistent across OpenAI-compatible backends.
- `2026-08-24T20:07:32Z`: OpenAI now declares vision support and translates image attachments to base64 PNG image_url content blocks. No tests: repository has no test target; build verified.

---

## 4: LM Studio backend is unavailable

+++
status: closed
priority: high
kind: feature
labels: lmstudio, backend, effort:s
created: 2026-08-24T19:46:22Z
updated: 2026-08-24T19:56:27Z
closed: 2026-08-24T19:56:27Z
+++

The package cannot connect LanguageModelSession to an LM Studio OpenAI-compatible local server for plain-text generation.

- `2026-08-24T19:50:42Z`: Related to #1; both may share OpenAI-compatible transport and wire types.
- `2026-08-24T19:56:27Z`: Added an LMStudioLanguageModel backed by the OpenAI-compatible chat completions endpoint. No tests: repository has no test target; build verified.

---

## 5: LM Studio backend lacks guided generation

+++
status: closed
priority: medium
kind: feature
labels: lmstudio, guided-generation, effort:s
depends: 4
created: 2026-08-24T19:46:22Z
updated: 2026-08-24T20:06:03Z
closed: 2026-08-24T20:06:03Z
+++

LM Studio models cannot be used for schema-constrained responses through Foundation Models guided generation.

- `2026-08-24T19:50:42Z`: Related to #2; guided generation behavior should stay consistent across OpenAI-compatible backends.
- `2026-08-24T20:06:03Z`: LM Studio now declares guided generation using the shared OpenAI-compatible JSON Schema response format. No tests: repository has no test target; build verified.

---

## 6: LM Studio backend lacks image input

+++
status: closed
priority: medium
kind: feature
labels: lmstudio, vision, effort:s
depends: 4
created: 2026-08-24T19:46:22Z
updated: 2026-08-24T20:07:49Z
closed: 2026-08-24T20:07:49Z
+++

LM Studio vision models cannot receive Foundation Models image attachments.

- `2026-08-24T19:50:42Z`: Related to #3; image translation should stay consistent across OpenAI-compatible backends.
- `2026-08-24T20:07:49Z`: LM Studio now declares vision support using shared OpenAI-compatible image_url content blocks. Availability depends on the loaded LM Studio model. No tests: repository has no test target; build verified.

---

## 7: Embeddable backend settings UI is unavailable

+++
status: closed
priority: high
kind: feature
labels: ui, swiftui, configuration, effort:m
created: 2026-08-24T19:48:23Z
updated: 2026-08-24T20:03:14Z
closed: 2026-08-24T20:03:14Z
+++

Host apps have no reusable SwiftUI view for configuring Foundation Model backends. The package needs a separate UI target with a simple view that developers can embed and initialize with the backends their app supports.

- `2026-08-24T20:03:14Z`: Added the FoundationModelBackendsUI product and an embeddable BackendSettingsView whose supported backends are chosen by the host app. No tests: repository has no test target; build verified.

---

## 8: Backend selection UI does not adapt to available services

+++
status: closed
priority: medium
kind: feature
labels: ui, swiftui, backend-picker, effort:xs
depends: 7
created: 2026-08-24T19:48:23Z
updated: 2026-08-24T20:04:32Z
closed: 2026-08-24T20:04:32Z
+++

The settings UI needs to show a service picker only when the host app supplies more than one supported backend. A single supported backend should be configured directly without redundant selection UI.

- `2026-08-24T20:04:32Z`: BackendSettingsView now shows a service picker only when multiple backends are supplied and directly shows the sole backend otherwise. No tests: repository has no test target; build verified.

---

## 9: Preferred backend is not remembered

+++
status: closed
priority: medium
kind: feature
labels: ui, persistence, backend-picker, effort:xs
depends: 8
created: 2026-08-24T19:48:23Z
updated: 2026-08-24T20:05:06Z
closed: 2026-08-24T20:05:06Z
+++

When multiple services are available, the settings UI does not remember the user’s selected backend between launches. The preference must persist through AppStorage.

- `2026-08-24T20:05:06Z`: BackendSettingsView now restores and updates the preferred supported backend through AppStorage. No tests: repository has no test target; build verified.

---

## 10: Backend API keys cannot be entered or stored securely

+++
status: closed
priority: high
kind: feature
labels: ui, keychain, credentials, effort:m
depends: 7
created: 2026-08-24T19:48:23Z
updated: 2026-08-24T20:04:04Z
closed: 2026-08-24T20:04:04Z
+++

The settings UI needs a credential form for each supported service that requires an API key. Entered keys must persist in Keychain rather than AppStorage or other plaintext preferences.

- `2026-08-24T20:04:04Z`: Added secure API-key fields for Anthropic and OpenAI backed by Keychain, with visible persistence errors. No tests: repository has no test target; build verified.

---

## 11: Backend package has no unit-test target

+++
status: new
priority: high
kind: task
labels: testing, infrastructure
created: 2026-08-24T20:21:45Z
+++

The package has no test target or reusable HTTP mocking setup, so backend behavior cannot be verified without live services. Tests need deterministic request capture and fixture responses without network access or API keys.

---

## 12: Anthropic request and response translation is untested

+++
status: new
priority: medium
kind: task
labels: testing, anthropic
depends: 11
created: 2026-08-24T20:21:45Z
+++

Anthropic transcript roles, guided-generation tool schemas, image content, authorization headers, usage updates, malformed responses, and HTTP errors have no automated coverage.

---

## 13: OpenAI-compatible request and response translation is untested

+++
status: new
priority: medium
kind: task
labels: testing, openai, lmstudio
depends: 11
created: 2026-08-24T20:21:45Z
+++

OpenAI and LM Studio transcript roles, JSON Schema response formats, image content blocks, authorization behavior, usage updates, malformed responses, and HTTP errors have no automated coverage.

---

## 14: Backend settings persistence is untested

+++
status: new
priority: medium
kind: task
labels: testing,ui,keychain
depends: 11
created: 2026-08-24T20:21:45Z
+++

Conditional service selection, AppStorage preference restoration, and Keychain save/load/delete behavior have no automated coverage. Tests must isolate preferences and Keychain records from real application data.

---
