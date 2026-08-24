# ISSUES.md

File format: <https://github.com/schwa/issues-format>

---

## 1: OpenAI backend is unavailable

+++
status: new
priority: high
kind: feature
labels: openai, backend
created: 2026-08-24T19:46:10Z
+++

The package only provides an Anthropic LanguageModel backend. Applications cannot use OpenAI models through LanguageModelSession for plain-text generation.

---

## 2: OpenAI backend lacks guided generation

+++
status: new
priority: medium
kind: feature
labels: openai, guided-generation
depends: 1
created: 2026-08-24T19:46:10Z
+++

OpenAI models cannot be used for schema-constrained responses through Foundation Models guided generation.

---

## 3: OpenAI backend lacks image input

+++
status: new
priority: medium
kind: feature
labels: openai, vision
depends: 1
created: 2026-08-24T19:46:10Z
+++

OpenAI models cannot receive Foundation Models image attachments, so vision prompts are unavailable.

---

## 4: LM Studio backend is unavailable

+++
status: new
priority: high
kind: feature
labels: lmstudio, backend
created: 2026-08-24T19:46:22Z
+++

The package cannot connect LanguageModelSession to an LM Studio OpenAI-compatible local server for plain-text generation.

---

## 5: LM Studio backend lacks guided generation

+++
status: new
priority: medium
kind: feature
labels: lmstudio, guided-generation
depends: 4
created: 2026-08-24T19:46:22Z
+++

LM Studio models cannot be used for schema-constrained responses through Foundation Models guided generation.

---

## 6: LM Studio backend lacks image input

+++
status: new
priority: medium
kind: feature
labels: lmstudio, vision
depends: 4
created: 2026-08-24T19:46:22Z
+++

LM Studio vision models cannot receive Foundation Models image attachments.

---

## 7: Embeddable backend settings UI is unavailable

+++
status: new
priority: high
kind: feature
labels: ui, swiftui, configuration
created: 2026-08-24T19:48:23Z
+++

Host apps have no reusable SwiftUI view for configuring Foundation Model backends. The package needs a separate UI target with a simple view that developers can embed and initialize with the backends their app supports.

---

## 8: Backend selection UI does not adapt to available services

+++
status: new
priority: medium
kind: feature
labels: ui, swiftui, backend-picker
depends: 7
created: 2026-08-24T19:48:23Z
+++

The settings UI needs to show a service picker only when the host app supplies more than one supported backend. A single supported backend should be configured directly without redundant selection UI.

---

## 9: Preferred backend is not remembered

+++
status: new
priority: medium
kind: feature
labels: ui, persistence, backend-picker
depends: 8
created: 2026-08-24T19:48:23Z
+++

When multiple services are available, the settings UI does not remember the user’s selected backend between launches. The preference must persist through AppStorage.

---

## 10: Backend API keys cannot be entered or stored securely

+++
status: new
priority: high
kind: feature
labels: ui,keychain,credentials
depends: 7
created: 2026-08-24T19:48:23Z
+++

The settings UI needs a credential form for each supported service that requires an API key. Entered keys must persist in Keychain rather than AppStorage or other plaintext preferences.

---
