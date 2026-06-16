# Real Demo Call Implementation Plan

## Objective

Enable Benefit Voice Navigator to answer and handle a real phone call for a demo while preserving the current safety boundary: synthetic member data only, explicit confirmation for write actions, and visible advocate oversight in the macOS app.

This is not something the macOS app can do by itself. The current app captures the Mac microphone, streams 24 kHz PCM audio to OpenAI Realtime over WebSocket, and plays model audio through the Mac speakers. A PSTN call needs a public telephony ingress and a server-side control plane.

## Current App Evidence

- `README.md` scopes the app as a macOS SwiftUI proof of concept using OpenAI Realtime voice workflows with synthetic data only.
- `RealtimeSessionFactory.swift` already has the right Realtime intent: `gpt-realtime-2`, `output_modalities: ["audio"]`, audio input/output config, tool definitions, low reasoning effort, and safety instructions.
- `OpenAIRealtimeWebSocketClient.swift` connects to `wss://api.openai.com/v1/realtime?model=gpt-realtime-2`, sends `session.update`, streams `input_audio_buffer.append`, and returns function outputs with `conversation.item.create` plus `response.create`.
- `RealtimeAudioBridge.swift` is desktop-local. It captures `AVAudioEngine` microphone input and plays PCM output locally, so it cannot ingest or emit a Twilio phone leg without a bridge.
- `NavigatorStore.swift` owns tool execution and UI state on the main actor. That is useful for the app, but not directly suitable as a public webhook handler or horizontally restartable call service.

## Recommendation

Build a small server-side `RealCallBridge` and route the real call through Twilio Elastic SIP Trunking into OpenAI Realtime SIP. The bridge accepts OpenAI's incoming-call webhook, configures the Realtime session with the same instructions/tools as the app, opens a sideband WebSocket for tool execution and monitoring, and pushes call state back to the macOS app.

Recommended first demo flow:

```mermaid
sequenceDiagram
    participant Caller
    participant Twilio as Twilio Number / SIP Trunk
    participant OpenAI as OpenAI Realtime SIP
    participant Bridge as RealCallBridge
    participant App as macOS App

    Caller->>Twilio: Calls demo number
    Twilio->>OpenAI: SIP INVITE to sip:$PROJECT_ID@sip.api.openai.com;transport=tls
    OpenAI->>Bridge: realtime.call.incoming webhook
    Bridge->>OpenAI: Accept call with model, voice, instructions, tools
    Bridge->>OpenAI: Sideband WebSocket using call_id
    Bridge->>App: Call started, caller, CallSid/call_id, transcript/tool events
    OpenAI->>Caller: Realtime voice greeting
    OpenAI->>Bridge: Function tool call
    Bridge->>Bridge: Execute synthetic Benefits Navigator tool
    Bridge->>OpenAI: function_call_output + response.create
    OpenAI->>Caller: Spoken answer
    App->>Bridge: Optional approve append/escalate control
```

Why this path:

- It keeps the speaking agent on OpenAI Realtime instead of replacing it with Twilio TTS.
- It avoids a custom G.711 mu-law to PCM16 conversion loop for the first demo.
- It matches OpenAI's documented telephony path: Twilio as SIP trunk provider, OpenAI `realtime.call.incoming` webhook, call accept/reject APIs, and a sideband WebSocket for monitoring/tool calls.
- It gives the desktop app a realistic role: dashboard, approval console, and demo operator surface rather than internet-facing telephony infrastructure.

## Alternatives Considered

| Path | Fit | Pros | Cons | Use if |
| --- | --- | --- | --- | --- |
| OpenAI Realtime SIP via Twilio Elastic SIP Trunking | Best first real-call demo | Direct phone-to-Realtime path, preserves OpenAI voice model/tool behavior, less audio plumbing | Requires SIP trunk setup, OpenAI webhook, backend service | Goal is a real caller talking to `gpt-realtime-2` |
| Twilio ConversationRelay | Fastest Twilio-native prototype | Twilio handles STT/TTS and sends app text prompts over WebSocket | Does not use OpenAI Realtime audio voice; requires ConversationRelay onboarding; app sees text, not raw audio | Voice timbre is less important than quick telephony demo |
| Twilio Media Streams bridge | Deepest custom control | Raw bidirectional audio bridge can reuse existing OpenAI WebSocket pattern | Must transcode, resample, buffer, handle barge-in, and manage marks/clears | SIP path is unavailable or we need non-SIP Twilio Programmable Voice |
| Mac speakerphone workaround | Not acceptable | Minimal code | Bad latency, echo, no call control, not a real integration | Never for a vetted demo |

## External Setup Required

1. OpenAI Platform

- Enable Realtime API access for the project.
- Create a project webhook endpoint for incoming Realtime calls.
- Store `OPENAI_API_KEY` and `OPENAI_WEBHOOK_SECRET` on the bridge host only.
- Configure the OpenAI SIP target as `sip:$PROJECT_ID@sip.api.openai.com;transport=tls`.

2. Twilio

- Use a voice-capable local or toll-free number. For a demo-only inbound call, local voice is enough.
- Configure Elastic SIP Trunking with an origination URI pointing to the OpenAI SIP endpoint.
- Attach the Twilio number to that trunk.
- For outbound demo calls, use the Calls API only after explicit operator confirmation and TCPA/quiet-hours guardrails. The first milestone should be inbound only.

3. Hosting

- Use a public HTTPS endpoint for OpenAI webhooks and a secure bridge dashboard channel. For repeated demos, deploy to a stable host rather than a changing free tunnel.
- The bridge needs outbound WebSocket access to OpenAI.
- The macOS app can connect to the bridge over localhost or an authenticated WebSocket/SSE endpoint.

## Proposed Repo Changes

### 1. Shared Demo Domain

Goal: make the bridge and app use the same synthetic members, procedures, coverage rules, tool definitions, and safety language.

- Move `SampleData` content to JSON fixtures under `Sources/BenefitVoiceNavigatorCore/Resources` or `Resources/demo-data`.
- Add a Swift loader used by the existing app and validation target.
- Add a TypeScript loader used by `RealCallBridge`.
- Add a parity validation that asserts the Swift and bridge fixture shapes match.
- Keep `RealtimeToolCatalog` as the source shape for tool definitions, either generated into JSON or mirrored with a schema parity test.

Reason: duplicating hard-coded healthcare demo data in the bridge would cause subtle demo drift.

### 2. RealCallBridge Service

Recommended stack: TypeScript + Node.js.

Reason: Twilio and OpenAI webhook/WebSocket examples are strongest in Node, signature middleware is mature, and the bridge is a server-side web service rather than a SwiftUI concern.

Initial files:

- `Bridge/package.json`
- `Bridge/src/server.ts`
- `Bridge/src/openaiRealtimeSip.ts`
- `Bridge/src/toolExecutor.ts`
- `Bridge/src/appEvents.ts`
- `Bridge/src/config.ts`
- `Bridge/test/*.test.ts`

Core endpoints:

- `POST /openai/realtime-call` verifies OpenAI webhook signatures, deduplicates events, and accepts or rejects `realtime.call.incoming`.
- `GET /app/events` streams bridge events to the macOS app through SSE or WebSocket.
- `POST /app/calls/:id/approve` approves guarded write actions, initially `append_call_note`.
- `GET /healthz` reports bridge readiness without exposing secrets.

Core responsibilities:

- Reject non-demo callers unless explicitly allowed by config.
- Accept calls with `gpt-realtime-2`, selected voice, current instructions, and tool definitions.
- Open `wss://api.openai.com/v1/realtime?call_id={call_id}` as a sideband connection.
- Execute function calls against the synthetic tool executor.
- Pause write tools until the app/operator approves them.
- Emit transcript deltas, final transcript, tool calls, tool outputs, and call lifecycle events to the app.

### 3. macOS App Integration

Add a "Real Call Bridge" mode next to the current local mic mode.

UI/state changes:

- Settings field for bridge URL and bridge connection status.
- Voice Copilot panel shows real-call status: idle, ringing, connected, ended, bridge disconnected.
- Transcript panel merges caller/assistant transcript from bridge events.
- Tool/audit panel shows call ID, tool calls, tool outputs, and signature/guardrail events.
- Append-note confirmation button can approve a pending bridge write action.
- Local mic toggle remains available for mock/local Realtime sessions but is visibly separate from real-call mode.

State model additions:

- `RealCallBridgeClient`
- `RealCallStatus`
- `RealCallEvent`
- `PendingRealCallAction`

Important boundary: the macOS app should not store Twilio auth tokens, OpenAI API keys for server calls, webhook secrets, or public webhook logic.

### 4. Safety And Compliance Guardrails

For the demo:

- Synthetic data only. Do not invite callers to provide real PHI.
- Start every call with a short synthetic-demo disclosure.
- Only accept calls from configured demo caller numbers by default.
- Disable recording by default.
- If recording is enabled later, play a consent disclosure, configure retention/deletion, and document jurisdiction-specific consent requirements.
- Do not enable PCI workflows or ask for payment data.
- Keep OpenAI and Twilio credentials server-side.
- Log event metadata and synthetic transcript, but never log secrets or auth headers.

For production or PHI:

- Require HIPAA/BAA review with both OpenAI and Twilio.
- Review Twilio service eligibility and provider configuration.
- Add access controls, audit retention, redaction, least-privilege secrets, and formal incident handling.
- Replace synthetic tools with approved Benefits Navigator APIs only after integration approval.

## Milestones

### Milestone 0: Decision Spike

Deliverables:

- Confirm OpenAI Realtime SIP access in the target project.
- Confirm Twilio account can create Elastic SIP trunks and attach a voice number.
- Confirm whether the demo must be inbound only or also operator-triggered outbound.
- Confirm whether OpenAI Realtime voice is required. If not required, ConversationRelay becomes a viable faster fallback.

Exit criteria:

- A test Twilio number can ring the OpenAI SIP endpoint and produce an OpenAI `realtime.call.incoming` webhook in a throwaway bridge endpoint.

### Milestone 1: Shared Synthetic Tool Layer

Deliverables:

- Shared fixture format for members, procedures, and coverage rules.
- Bridge-side tool executor with `lookup_member`, `search_procedure`, `lookup_coverage`, `get_plan_notes`, `draft_call_note`, `append_call_note`, `escalate_to_human`, and `wait_for_user`.
- Parity tests between Swift app output and bridge output for the three routed calls.

Exit criteria:

- Given the Maria/Jordan/Devon demo scenarios, bridge tool outputs match the existing app's expected coverage status, source document, authorization flag, and note text.

### Milestone 2: SIP Call Acceptance And Sideband Control

Deliverables:

- `POST /openai/realtime-call` webhook handler with signature verification.
- Incoming-call allowlist/deny behavior.
- OpenAI call accept/reject client.
- Sideband WebSocket listener.
- Function-call execution and `function_call_output` responses.

Exit criteria:

- A mocked `realtime.call.incoming` event leads to one accept request with the configured model, voice, instructions, and tools.
- A mocked function call produces the expected function output and sends `response.create`.
- Duplicate webhook delivery does not accept the same call twice.

### Milestone 3: Desktop Call Monitor

Deliverables:

- Bridge event stream to the macOS app.
- Real call status panel and transcript/event display.
- Operator approval path for write actions.
- Clear separation between local mic mode and real-call bridge mode.

Exit criteria:

- During a mocked bridge session, the app shows ringing, connected, transcript, tool calls, pending approval, approved append, and ended states.

### Milestone 4: End-To-End Demo Call

Deliverables:

- Twilio SIP trunk and phone number configured.
- Deployed bridge with HTTPS webhook and server-side secrets.
- Demo runbook with setup, call script, expected transcript, and fallback steps.

Exit criteria:

- Calling the Twilio number from an allowed phone reaches the Realtime agent.
- The caller can ask the Maria knee MRI scenario.
- The agent looks up the member/procedure/coverage using tools.
- The app displays the live call and tool trail.
- Append-note action is blocked until the operator approves it.
- The call can close cleanly and the final synthetic wrap-up packet is visible.

## Test Plan

Automated:

- Bridge unit tests for tool executor outputs.
- Webhook signature tests for valid, invalid, replayed, and duplicate events.
- OpenAI accept/reject request contract tests.
- Sideband WebSocket event parser tests for transcript deltas, audio transcript finals, function calls, errors, and call completion.
- Swift validation tests for bridge event parsing and UI-state derivation.
- Existing `swift run BenefitVoiceNavigatorValidation`.

Manual:

- Call from allowed number.
- Call from blocked number.
- Ask for a known member/procedure.
- Ask for an unknown member number.
- Ask for unsupported real PHI and verify refusal/reframe.
- Try to append a note before operator approval.
- Disconnect bridge mid-call and verify graceful fallback or hangup.
- Verify no secrets appear in app logs, bridge logs, or audit events.

Operational metrics to capture:

- Time from caller answer to first greeting.
- Caller speech end to first assistant audio.
- Tool call latency.
- Webhook delivery latency.
- Sideband disconnects.
- Call completion reason.

## Known Risks

- Realtime SIP and Twilio SIP setup are external-account dependent; this cannot be fully validated from the repo alone.
- Tool logic currently lives inside `NavigatorStore` on the main actor. Moving it server-side needs either shared fixtures plus duplicated executor logic or a deeper refactor into a pure core module.
- A public bridge increases security surface area. Signature validation, idempotency, caller allowlists, and no-secrets logging are non-negotiable.
- If the demo requires ConversationRelay instead of SIP, the voice will be Twilio/provider TTS rather than the current OpenAI Realtime voice.
- If the demo requires raw Media Streams, codec conversion and interruption handling become the highest-risk engineering items.

## Source Evidence

- OpenAI Realtime overview: https://developers.openai.com/api/docs/guides/realtime
- OpenAI Realtime WebSocket guide: https://developers.openai.com/api/docs/guides/realtime-websocket
- OpenAI Realtime SIP guide: https://developers.openai.com/api/docs/guides/realtime-sip
- OpenAI Realtime server controls: https://developers.openai.com/api/docs/guides/realtime-server-controls
- OpenAI Realtime tools guide: https://developers.openai.com/api/docs/guides/realtime-mcp
- Twilio ConversationRelay TwiML: https://www.twilio.com/docs/voice/twiml/connect/conversationrelay
- Twilio ConversationRelay WebSocket messages: https://www.twilio.com/docs/voice/conversationrelay/websocket-messages
- Twilio Media Streams TwiML: https://www.twilio.com/docs/voice/twiml/stream
- Twilio webhook security: https://www.twilio.com/docs/usage/security
- Twilio Elastic SIP and OpenAI tutorial: https://www.twilio.com/en-us/blog/developers/tutorials/product/openai-realtime-api-elastic-sip-trunking
