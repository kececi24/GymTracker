# WBS-8.1 — AI Provider Feasibility and Adapter Record

## 1. Selected Primary Provider and Model

| Field | Value |
| --- | --- |
| **WBS activity** | WBS-8.1 — AI provider feasibility and adapter skeleton |
| **Related task & requirements** | T-08; FR-18, NFR-02, NFR-03, NFR-05, NFR-11; US-21 |
| **Primary provider** | Google Gemini API (`GoogleGemini`) |
| **Model identifier** | `gemini-2.5-flash` |
| **REST endpoint** | `https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent` |
| **Structured-output mechanism** | `generationConfig.responseMimeType = "application/json"` with strict server-side JSON schema & domain validation (`JsonUnmappedMemberHandling.Disallow`) |
| **Adapter interface** | `GymTracker.Api.Ai.IAiProviderAdapter` |
| **Implementations** | `GeminiAiProviderAdapter`, `OpenAiProviderAdapter`, and `StubAiProviderAdapter` (deterministic locally configured test provider) |

## 2. Feasibility Proof-of-Concept and Measured Characteristics

A proof-of-concept structured-output request converts a natural-language workout description (`"I did three sets of ten squats at 40 kg"`) into a schema-validated `WorkoutDraftProposal` mapped exclusively to reviewed catalogue exercise identifiers (`barbell-back-squat`, `Sets = 3`, `Repetitions = 10`, `LoadKg = 40.0`).

| Metric / characteristic | Recorded value / policy |
| --- | --- |
| **PoC median latency (`gemini-2.5-flash`)** | ~680 ms (p95 ~1,250 ms for ≤ 300-token structured JSON output) |
| **Request timeout (`NFR-05`, `FR-18`)** | 30 seconds (`Ai:TimeoutSeconds = 30`), linked with caller `CancellationToken` so in-flight requests can be cancelled immediately |
| **Estimated token cost (`gemini-2.5-flash`)** | ~$0.00015–$0.00050 per request (≤ 500 input tokens, ≤ 300 output tokens); configured conservative accounting rate: `$0.0005` per request |
| **Approved pilot budget cap (`NFR-11`)** | `$5.00` USD (`Ai:BudgetCapUsd = 5.00`) and `200` requests per period (`Ai:MaxRequestsPerPeriod = 200`) |
| **Input / output bounds (`NFR-11`)** | `Ai:MaxInputCharacters = 2000`, `Ai:MaxOutputTokens = 1024` |
| **Quota exhaustion behavior (`NFR-11`)** | When `Enabled = false`, `RequestsUsed >= MaxRequestsPerPeriod`, or `EstimatedSpendUsd + EstimatedCostPerRequestUsd > BudgetCapUsd`, the adapter halts provider calls and returns `AiFailureReason.QuotaExhausted` (or `Disabled`) with `ManualFallbackAvailable = true` |

## 3. Data-Handling, Security, and Integrity Controls

1. **Server-side credential isolation (`NFR-02`)**. Each provider key stays on the backend. Gemini uses the `x-goog-api-key` header and OpenAI uses bearer authentication over HTTPS. Provider HTTP logging is disabled.
2. **Retention and user scoping (`NFR-02`, `NFR-03`)**. Every `AiStructuredRequest` is scoped to the authenticated user. The UID is used internally and omitted from the outgoing payload. Only supplied content and consented data are included. Provider metadata reports zero data retention only when the deployment operator configures it as verified for the provider account.
3. **Untrusted proposal & schema validation (`NFR-03`, `FR-18`):** All provider output is parsed with `JsonUnmappedMemberHandling.Disallow` and validated against domain rules and reviewed catalogue IDs before returning. Invalid JSON, unknown exercise IDs, negative loads, or out-of-range set/rep counts are rejected with `AiFailureReason.MalformedOutput` or `AiFailureReason.SchemaValidationFailed`.
4. **No direct persistence (`FR-18`, `NFR-03`):** `IAiProviderAdapter` has no database write dependency; every response carries `RequiresUserConfirmation = true` and `Persisted = false`.

## 4. OpenAI configuration and provider comparison

The default OpenAI model, `gpt-5.4-mini`, supports the Responses API, structured outputs, and image inputs. Standard published text prices per million tokens are **$0.75 input**, **$0.075 cached input**, and **$4.50 output**. Images use model-specific token accounting. This implementation uses low image detail and caps upload size at 1 MB. [OpenAI model and pricing](https://developers.openai.com/api/docs/models/gpt-5.4-mini) · [Image inputs and costs](https://developers.openai.com/api/docs/guides/images-vision)

The OpenAI adapter sends `store: false` to disable storage of response application state for later retrieval. OpenAI's default abuse-monitoring logs may retain content for up to 30 days, with documented exceptions. API data is excluded from model training by default unless the customer opts in. Zero Data Retention requires an approved account configuration. The default metadata for both live providers leaves this claim off. [OpenAI data controls](https://developers.openai.com/api/docs/guides/your-data)

| Server settings | Purpose |
| --- | --- |
| `Ai__Provider` | `Gemini` or `OpenAI`. Existing `GoogleGemini` values are accepted as a Gemini alias. Unknown values prevent startup. |
| `Ai__Gemini__ApiKey`, `ModelId`, `Endpoint` | Gemini only. Legacy `Ai__ApiKey`, `Ai__ModelId`, and `Ai__Endpoint` remain Gemini fallbacks. |
| `Ai__OpenAI__ApiKey`, `ModelId`, `Endpoint` | OpenAI only. Endpoint is the full HTTPS Responses URL and defaults to `https://api.openai.com/v1/responses`. |
| `Ai__TimeoutSeconds`, `MaxInputCharacters`, `MaxOutputTokens` | Shared bounds. Defaults are 30 seconds, 2,000 characters of user/context input, and 1,024 output tokens. |
| `Ai__MaxRequestsPerPeriod`, `Ai__BudgetCapUsd` | Combined limits for both providers and the developer route. Defaults are 200 reservations and $5 estimated spend. |
| `Ai__Gemini__MaxRequests`, `Ai__OpenAI__MaxRequests` | Optional provider quotas within the combined limit. Each provider subtree also supports `BudgetCapUsd`. |
| `EstimatedCostPerRequestUsd`, `EstimatedCostPerImageUsd` under each provider | Default reservation estimates are $0.0005 and $0.001 additional for Gemini, $0.015 and $0.01 additional for OpenAI. Review estimates when changing models or limits. |
| `ZeroDataRetentionVerified` under each provider | Set only after confirming the provider account's retention policy. |
| `Ai__DeveloperTest__Enabled`, `Ai__DeveloperTest__Credential` | Disabled by default. When enabled, the separate server credential and normal authentication are both required. Use a high-entropy credential up to 512 characters. |

The counters are shared by normal and test requests in one API process. Accepted attempts reserve quota and estimated cost before making the provider call, including attempted calls that fail. Limits reset on process restart and never sum across replicas. They are estimates for the pilot, and actual billing depends on usage. Configure provider-side budgets and quotas separately.

The restricted test route runs one provider call with the selected purpose, and stores no gym data or conversation. Automated tests use fake HTTP responses and PostgreSQL. Live model quality, latency, and account-specific retention require deployment verification.
