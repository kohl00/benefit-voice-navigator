# Benefit Voice Navigator

A macOS SwiftUI proof-of-concept for a healthcare benefits advocate using OpenAI Realtime voice workflows to operate a wrapped Benefits Navigator work surface.

The app runs without credentials in mock mode. For live Realtime voice, open Settings and paste an OpenAI API key under **Bring Your Own Key**, or launch with `OPENAI_API_KEY` in the environment. A saved Keychain key takes precedence over the environment variable.

## Requirements

- macOS 14 or newer
- Xcode command line tools or Xcode with Swift 5.9+
- An OpenAI API key for live Realtime voice sessions

## Get Started

Clone the repository and run the app bundle builder:

```bash
git clone <repository-url>
cd realtime-voice-control
./script/build_and_run.sh
```

The script builds a local macOS app bundle at `dist/BenefitVoiceNavigator.app` and opens it. The generated bundle is ignored by git.

Useful modes:

```bash
./script/build_and_run.sh --verify
./script/build_and_run.sh --logs
./script/build_and_run.sh --telemetry
```

## Use Your Own OpenAI Key

The app does not ship with an OpenAI API key.

For live Realtime voice, choose one of these options:

1. Open **Settings** in the app, paste your key under **Bring Your Own Key**, and save it to macOS Keychain.
2. Launch from a shell with `OPENAI_API_KEY` set for the current process. Use a history-safe prompt instead of pasting the key directly into the command line:

```bash
read -rsp "OpenAI API key: " OPENAI_API_KEY
echo
OPENAI_API_KEY="$OPENAI_API_KEY" ./script/build_and_run.sh
unset OPENAI_API_KEY
```

Do not commit API keys, `.env` files, logs, generated app bundles, or local Codex/agent state. The `.gitignore` excludes the common local files for this project.

### Keychain prompts during development

The saved OpenAI API key lives in macOS Keychain under `com.example.BenefitVoiceNavigator.openai`. Opening the app only checks whether that item exists; it does not read the secret key until a live voice session needs it.

For Keychain's **Always Allow** choice to survive rebuilds, run the app with a stable code-signing identity:

```bash
security find-identity -p codesigning -v
BENEFIT_VOICE_NAVIGATOR_CODESIGN_IDENTITY="Apple Development: Your Name (TEAMID)" ./script/build_and_run.sh
```

SwiftPM's default ad-hoc signature is tied to the executable hash, so macOS can treat each rebuilt binary as a different app and ask for Keychain access again. To avoid Keychain prompts entirely, remove the saved key and launch with `OPENAI_API_KEY` instead.

## Validate

```bash
swift build
swift run BenefitVoiceNavigatorValidation
./script/build_and_run.sh --verify
```

## Scope

- Synthetic member, plan, procedure, and coverage data only.
- Realtime model integration includes WebSocket control events plus PCM microphone capture/playback for live `gpt-realtime-2` sessions.
- Write actions such as call-note append require explicit confirmation.
- Production PHI use requires enterprise compliance review, BAA coverage, retention configuration, access controls, audit logging, and real Benefits Navigator integration approval.

## Distribution Notes

This repository is source-first. A local build produces `dist/BenefitVoiceNavigator.app`; for public releases, distribute a signed and notarized app bundle or ask users to build from source.

Before publishing a release:

- Run the validation commands above.
- Confirm no real API keys or PHI are present in the repository, generated logs, or release artifacts.
- Use a real bundle identifier and Developer ID signing identity if distributing outside local demos.
- Add organization-specific privacy, compliance, support, and licensing terms.
