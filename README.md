# Taskies for Android (Flutter)

Flutter rebuild of **Taskies** — two tiny AI companions (Josh & Hope) that float on your Android screen, chat with you, remember what matters and keep your day on track.

> Status: **Phase 1 — MVP scaffold implemented.** App code, Android project, assets and tests are in the repo. `flutter analyze` is clean, all unit tests pass, and a debug APK builds. Not yet run on a device or emulator.

## What works in the MVP

- **Onboarding** (6 steps): welcome, About You (name, country, city, language, gender), companions + sizes, theme + sounds, Gemini API key, notification and overlay permissions.
- **Floating companions**: always-on-top overlay with animated Josh & Hope sprites ("display over other apps" + foreground service). Drag to move (snaps to the left/right edge), tap a character to open Taskies on its chat, show/hide each character, small/medium/large sizes.
- **Chat**: separate Josh and Hope sessions, Markdown replies, token streaming (Gemini SSE), tool calling, retry, copy, clear, voice input (system speech recognizer), first-meeting intro with name capture, "AI is thinking…" indicator, Do Not Disturb in the header, slash-command chips and `/help`.
- **Memory**: About You profile, shared remembered facts (add/delete, `/remember`, `/forget`), local chat history (last 60 messages per character).
- **Reminders & alarms**: natural times (`20m`, `1h`, `5pm`, `tomorrow 9am`), date/time picker, one-off and recurring alarms (daily / weekdays / weekends / custom days / once), local notifications (exact alarms with inexact fallback, full-screen alarm intent), boot reschedule, missed reminders shown on Home.
- **Core Android tools (20)**: remember/forget/list facts, set/list/cancel reminders, set/list/cancel alarms, open app, open URL, web search, call/WhatsApp dialer, maps, media search, read clipboard, create tier list, kitchen update/list, DND.
- **Proactive**: first meeting, daily greeting, tip of the day, joke library (61 jokes), hydration and eye-rest nudges, Do Not Disturb.
- **Mini-apps**: Tier List (S–E, drag-and-drop and tap-to-move, AI can create lists) and Kitchen (inventory, running-low flags, AI tools).
- **Settings**: 5 themes (Ember, Coal, Midnight, Cloud, Moss), companion visibility and sizes, Gemini model + API key (Android Keystore AES-GCM storage) with test and model refresh, reply style, proactive toggles and intervals, local-only privacy note, clear chats.
- **Local-first**: SQLite (`sqflite`) stores settings, facts, messages, reminders, alarms, tier lists and kitchen items. The API key is encrypted with an Android Keystore key (`MainActivity.kt`). No account, no telemetry.

### Not in the MVP (Phase 2/3)

- Live voice calls (the reference app uses a realtime voice agent through a relay). Chat and dictation only for now; the reply-style setting is already wired into the prompt.
- Spoken replies (TTS).
- Other AI providers (OpenAI-compatible, Anthropic, Ollama on LAN). Gemini is primary; the provider dropdown is ready for more. A ChatGPT/Codex subscription cannot be used directly from a third-party Android app, so bring-your-own Gemini key is the default.
- Morning brief, night reflection, horoscope, special occasions/songs, calendar meeting reminders, whiteboard, places map picker, app-catalog installs, PC control, remote MCP servers.
- Home-screen widget / quick-settings tile.

## Run it

Toolchain used on this machine (outside the repo, in `../spliit-workspace/.tooling`): Flutter 3.50.4 (Dart 3.14.4), Android SDK platform 37 (compileSdk 37, needed by `flutter_local_notifications` 23), targetSdk 36, build-tools 36.0.0, JDK 21. No NDK or CMake is needed: the app has no native code.

```bash
export JAVA_HOME="C:/Users/EmilShain/Code/spliit-workspace/.tooling/jdk21"
export ANDROID_HOME="C:/Users/EmilShain/Code/spliit-workspace/.tooling/sdk"
FLUTTER=/c/Users/EmilShain/Code/spliit-workspace/.tooling/flutter/bin/flutter
"$FLUTTER" pub get
"$FLUTTER" analyze
"$FLUTTER" test
"$FLUTTER" build apk --debug   # -> build/app/outputs/flutter-apk/app-debug.apk
"$FLUTTER" run                 # phone or emulator connected over adb
```

The debug APK is large (~1.4 GB): Flutter's debug engine libraries for all ABIs keep their debug symbols (`keepDebugSymbols` in `android/app/build.gradle.kts`), so AGP does not call the NDK's `llvm-strip`. A release build with split ABIs will be much smaller.

Chat needs a Gemini API key. Get a free key at https://aistudio.google.com/apikey and paste it in onboarding or Settings → AI provider. Reminders, alarms, tier lists, kitchen and memory work without a key.

## Repository layout

| Path | What it is |
| --- | --- |
| `lib/` | Flutter app: `core/` (models, themes, SQLite, prompts, tools, time parsing), `services/` (Gemini, notifications, overlay, native bridge, secure keys), `state/`, `features/` (onboarding, home, chat, memory, reminders, tierlist, kitchen, settings, overlay), `app/`, `data/`. |
| `android/` | Android project (`com.emilshain.taskies`; `MainActivity.kt` with the native channel: `openApp`, `openMain`, Android Keystore (AES-GCM) secret storage, system speech recognizer; overlay service, notification receivers, permissions). |
| `assets/` | Animated WebP sprites (Josh & Hope), static PNGs, notification sounds and launcher icon — built from the reference bundle by `analysis/make_assets.py`. |
| `test/` | Unit tests for settings round-trip, time parsing, alarms/days and tier-list models. |
| `spec.md` | Feature-by-feature specification of the Windows app (v1.0.43), derived from static analysis. |
| `docs/android-app-research.md` | Android scope, architecture, packages and phased plan. |
| `docs/reverse-engineering-notes.md` | How the binary was analysed (static only), toolchain, evidence and limitations. |
| `docs/reference-run-notes.md` | What was seen when running `ref/Taskies.exe` and how the Android MVP compares. |

`ref/Taskies.exe`, the extracted bundle, the decompiled source and `analysis/` are local only and excluded by `.gitignore`.

## What is Taskies?

Taskies is a Windows desktop app by BhAI ([taskies.tech](https://taskies.tech)). Two small characters, **Josh** (calm, practical) and **Hope** (energetic, upbeat), walk along the taskbar. You talk to them by chat or live voice call. They remember facts about you, set reminders and alarms, greet you and act on your PC through tools.

## Quick facts from the reference binary

- `Taskies.exe` (148 MB, v1.0.43, SHA-256 `6f26fcc4…e77e62`) is a **.NET 8 single-file WPF app** for Windows x64. Entry point: `Taskies.dll`.
- UI stack: WPF + WebView2 (chat popover, browser-style pages), QRCoder, WinRT / Windows SDK, WebRTC echo canceller.
- Embedded assets: 786 PNG sprite frames (270×480) for three sets (`bruce`, `bruce-left`, `jazz`), 9 notification sounds, app icon.
- AI providers: Claude, Codex, GitHub Copilot, Gemini, Gemma, OpenCode, Ollama, OpenClaw (local CLI or API providers).
- Live voice: realtime voice agent through a relay or direct OpenAI Realtime.
- 11 modules: Swiggy, Domino's, Places, Events, WhatsApp, Whiteboard, Tier List, PC Control, Kitchen, Deals, Songs — plus an MCP client/server.
- 36 chat tools + 40 realtime voice tools + 40+ slash commands.

## Run REA again (optional)

```bash
npm install -g rea-agents
rea doctor                 # native engines (Ghidra/IDA) are optional for .NET targets
rea inspect-artifact ref/Taskies.exe
```

Freebuff loads `.agents/mcp.json` and `.agents/skills` when a session starts in this folder. Restart the session if they are new.
