# Taskies for Android (Flutter)

Research and specification for rebuilding **Taskies** — "two tiny AI companions that live on your taskbar" (Josh & Hope) — as a Flutter Android app.

> Status: **Phase 0 — research and spec.** No Flutter code yet. See [spec.md](spec.md) and [docs/](docs/).

## What is Taskies?

Taskies is a Windows desktop app by BhAI ([taskies.tech](https://taskies.tech)). Two small characters, **Josh** (calm, practical) and **Hope** (energetic, upbeat), walk along the taskbar. You talk to them by chat or live voice call. They remember facts about you, set reminders and alarms, greet you, and act on your PC through tools (open apps, play media, find files, order food in India, control windows, and more).

## What is in this repo

| Path | What it is |
| --- | --- |
| [spec.md](spec.md) | Feature-by-feature specification of the Windows app, derived from static analysis of `ref/Taskies.exe` (v1.0.43) and the public website. |
| [docs/android-app-research.md](docs/android-app-research.md) | Research: what type of Flutter Android app to build, scope for Android, architecture, packages, phased plan. |
| [docs/reverse-engineering-notes.md](docs/reverse-engineering-notes.md) | How the binary was analysed (static only), toolchain, evidence, and limitations. |
| `.agents/mcp.json` | Local REA MCP server registration for Freebuff. |
| `.agents/skills/reverse-engineer-anything/` | REA skill installed with `npx skills add morluto/rea`. |
| `skills-lock.json` | Skill lock file written by the skills CLI. |

`ref/Taskies.exe`, the extracted bundle and the decompiled source are **local only** and are excluded by `.gitignore`. They are not published here.

## Quick facts from the binary

- `Taskies.exe` (148 MB, v1.0.43, SHA-256 `6f26fcc4…e77e62`) is a **.NET 8 single-file WPF app** for Windows x64. Entry point: `Taskies.dll`.
- UI stack: WPF + **WebView2** (chat popover, browser-style pages), QRCoder (QR codes), WinRT / Windows SDK, WebRTC echo canceller.
- Embedded assets: 786 PNG sprite frames (270×480) for three sets (`bruce`, `bruce-left`, `jazz`), 9 notification sounds, app icon.
- AI providers: Claude, Codex, GitHub Copilot, Gemini, OpenCode, Ollama, OpenClaw (local CLI or API providers).
- Live voice: realtime voice agent through a relay (`lilagents-voice-relay.onrender.com`) or direct OpenAI Realtime.
- 11 modules: Swiggy, Domino's, Places, Events, WhatsApp, Whiteboard, Tier List, PC Control, Kitchen, Deals, Songs — plus an MCP client/server.
- 36 chat tools + 39 realtime voice tools + 40+ slash commands.

## Run REA again (optional)

```bash
npm install -g rea-agents
rea doctor                 # native engines (Ghidra/IDA) are optional for .NET targets
rea inspect-artifact ref/Taskies.exe
```

Freebuff loads `.agents/mcp.json` and `.agents/skills` when a session starts in this folder. Restart the session if they are new.

## Next step

Build the Flutter app from `spec.md` and `docs/android-app-research.md`. Flutter SDK and Android Studio are not installed on this machine yet.
