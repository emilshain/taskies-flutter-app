# Research: What Flutter Android app should I build for Taskies?

**Short answer:** Build a **floating AI-companion app for Android** — *Taskies: Josh & Hope live on your screen*. It is not a task manager, not a plain chatbot, and not a full clone of the Windows app.

The core idea that makes Taskies *Taskies* is two small characters that live on top of everything else and act like companions: they walk/float over your other apps, you tap one to chat or call it, they remember you, they remind you, and they can do small real things for you. On Android the taskbar is replaced by an **always-on-top floating overlay** (chat-head style). That is the app to make.

---

## 1. Evidence from the product and the binary

| Finding | Source |
| --- | --- |
| Positioning: "Two tiny AI companions that live on your taskbar. Meet Josh & Hope. They roll around while you work. Includes live voice calls, so you can talk to Josh & Hope in real time. No sign-up, no code." | taskies.tech |
| The app is two characters (Josh = calm/practical, Hope = energetic/upbeat), each with its own chat popover, provider and voice. | `SharedCapabilities.cs`, `RealtimeInstructions.cs`, `App.cs` |
| 786 sprite frames (270×480) across `bruce`, `bruce-left`, `jazz` sets — the characters are the product. | `Assets/Sprites/` |
| Chat popover with markdown, streaming, slash commands, provider switch, mic dictation, live call button, DND, pin. | `PopoverWindow.cs` |
| Realtime voice agent with echo cancellation, voice styles, 40 voice tools. | `Taskies.Voice.Realtime/*` |
| Persistent facts + About You profile + optional saved history. | `PersistentMemoryService.cs`, `AboutYou.cs`, `ConversationStore.cs` |
| Alarms, one-off reminders, hydration/eye-rest, meeting reminders, DND. | `Taskies.Core.Alarms`, `ReminderService.cs`, `HealthRemindersService.cs` |
| Proactive life: daily greeting, morning brief, night reflection, horoscope, occasions, jokes, first meeting. | `Taskies.Core.MorningBrief`, `Taskies.Core.Reflection`, `DailyGreetingService.cs`, `JokeLibrary.cs` |
| 11 mini-app modules; the portable ones are Whiteboard, Tier List, Kitchen, Places, WhatsApp call, Events; Swiggy/Domino's/PC Control are Windows/India/desktop-bound. | `Taskies.Modules*` |
| 36 chat tools + 40+ slash commands; many are Windows-only (disk, files, tabs, brightness, winget). | `AgentTools.cs`, `PopoverWindow.cs` |
| No sign-up; providers are local CLIs (Claude/Codex/Copilot/OpenCode), Gemini API key, Ollama, or OpenClaw. | `SessionFactory.cs`, `SetupWizard.cs` |

Conclusion: the product's identity is **companionship + always-present characters + voice + remembering you**. Port those first. Ordering food, PC control, browser-tab cleanup and disk tools are Windows/India extras and should not drive the Android MVP.

---

## 2. Alternatives considered and skipped

| Idea | Why not |
| --- | --- |
| A task/to-do manager named Taskies | The name suggests tasks, but the binary has no task lists, projects or boards — it is a companion. A to-do app would not be a rebuild of this product. |
| A plain chat app with two tabs (Josh / Hope) | Loses the one thing users see first: characters that live over other apps. It would be a generic AI chat client. |
| A full 1:1 clone of all Windows features | ~60% of the code is Windows-specific (WPF overlay, WebView2 tabs, Windows-MCP, winget catalog, file indexing, DPAPI, system tray, WinRT). It cannot work on Android and would delay the release for months. |
| A games app (taskies.tech/games) | The website hosts browser games as a side feature; the `.exe` is the companion app. |
| An Android launcher | Too invasive, high Play Store friction, and the desktop app is not a launcher. |

---

## 3. Recommended product

**Working name:** Taskies — Josh & Hope
**One-liner:** Two tiny AI companions that float on your screen, remember you, and help you get through your day.
**Category on Play:** Productivity / Personal assistant (with an optional "companion" positioning).

### Core loop

1. The user grants "Display over other apps" once.
2. Josh and/or Hope appear as small animated characters floating at the screen edge (or in a draggable bubble).
3. Tap a character → chat sheet opens with streaming answers, markdown, mic dictation, and a call button.
4. Long-press/drag to move; pin to stop wandering; minimize returns to floating.
5. The companion proactively shows bubbles: reminders, alarms, greetings, morning brief, festival wishes, hydration/eye-rest nudges, jokes.
6. It remembers facts and uses them; the user can review/delete memories.
7. It can act through tools: open apps, set alarm/reminder, web search, call/WhatsApp, open maps, play media links, create notes/boards/tier lists.

### Feature plan for Android

| Desktop feature | Android decision | Phase |
| --- | --- | --- |
| Two characters walking on the taskbar | **Adapt:** floating overlay characters/bubbles over other apps (foreground service + `SYSTEM_ALERT_WINDOW`), drag/pin/hide, tap to chat, bubbles via overlay | MVP |
| Chat popover (markdown, streaming, slash commands) | **Carry over:** chat bottom sheet, markdown, streaming, key commands (`/help`, `/clear`, `/remember`, `/forget`, `/facts`, `/remind`, `/alarm`, `/call`, `/theme`) | MVP |
| Josh & Hope personas + provider switch | **Carry over:** same persona prompts and rules; provider picker per character | MVP |
| AI providers (Claude/Codex/Copilot/OpenCode CLIs, Gemini, Ollama, OpenClaw) | **Adapt:** bring-your-own API keys — Gemini (primary, full tool + vision support), OpenAI, Anthropic; optional Ollama on LAN; optional Taskies relay later. No local CLIs on Android. | MVP |
| Persistent facts + About You + history memory | **Carry over:** local DB (facts, profile, messages), "What I remember" screen, per-character history toggle | MVP |
| One-off reminders + recurring alarms + sounds | **Carry over:** local notifications, exact alarms, repeating alarms with sound, missed list, alarm screen | MVP |
| DND, themes (5), character sizes (3), sounds toggle, visibility toggles | **Carry over:** settings | MVP |
| Proactive: daily greeting, first meeting, tips, jokes | **Carry over:** WorkManager/notification/bubble scheduling | MVP |
| Health nudges (hydration 45m, eye rest 20m) | **Carry over:** periodic local notifications/bubbles | MVP (simple) |
| Tier List (S–E ranking with reasons) | **Rebuild native:** drag-and-drop tiers, AI generates ranked items, local save, share as image | MVP |
| Whiteboard / Idea Board | **Rebuild native:** columns + sticky notes, AI adds/moves notes, local save | Phase 2 |
| Live voice calls (relay / OpenAI Realtime, styles, tools) | **Carry over core:** realtime call screen, mute, speaker, voice styles, core voice tools. Needs relay or user-provided realtime API key. Fallback: speech-to-text → text model → TTS. | Phase 2 |
| Morning brief (headlines + horoscope) | **Adapt:** scheduled notification/bubble using Gemini search grounding or news API; interests in settings | Phase 2 |
| Night reflection | **Carry over:** evening local notification/bubble + saved reflection in memory | Phase 2 |
| Horoscope | **Carry over:** daily zodiac card (API + consent) | Phase 2 |
| Special occasions + Songs (ElevenLabs) | Occasions first (wishes/cards); songs later if a music backend is available | Phase 2 / 3 |
| Kitchen (groceries, meal ideas) | **Rebuild native:** local pantry list + AI meal ideas | Phase 2 |
| Places (map pin for addresses) | **Rebuild native:** OSM map picker + saved addresses | Phase 2 |
| WhatsApp calls | **Adapt:** contact picker + WhatsApp deep link (call action on Android is limited; open chat/call intent) | Phase 2 |
| Events (city feed) | **Adapt:** curated feed/API later, deep links to booking | Phase 3 |
| Creative tool suggestions, games pointer, media watch/play | **Carry over:** prompt catalog + deep links to YouTube/Spotify/streaming apps; games web page in WebView | MVP / Phase 2 |
| Swiggy, Domino's, Deals (ordering, UPI QR) | **Do not build now.** Requires partner APIs/MCP servers and payment compliance. Later: deep links to Swiggy/Zomato apps, or a server-side MCP relay if permitted. | Phase 3+ |
| PC Control (Windows-MCP) | **Drop.** Optional future Android "device actions" via accessibility is high-risk; not needed. | — |
| File tools, disk report, duplicate finder, batch rename, tab manager, default browser, brightness, dark mode, winget installs, PDF merge | **Drop** in MVP. Later: SAF file picker tools (PDF merge, document summary). | — |
| MCP client (remote servers) | **Keep architecture ready;** expose "Connect an MCP server" in Phase 3 if useful. | Phase 3 |
| Chat sharing/telemetry (Firestore, opt-in) | **Do not copy.** If you want analytics, make it opt-in and documented; default off. | — |
| GitHub auto-update | **Adapt:** Play Store / Obtainium / in-app update check against your own releases. | Phase 2 |

---

## 4. Recommended MVP (v0.1) — exact scope

Ship this first; it is enough to feel like Taskies:

1. **Onboarding:** welcome, choose Josh/Hope, grant overlay + notification + microphone permissions, pick provider (Gemini API key by default), fill About You (name, city, language, gender), "first meeting" intro.
2. **Floating companions:** overlay service with two animated characters (sprite frames or Rive), walk/idle/talk states, drag, pin, show/hide, tap → chat.
3. **Chat sheet:** markdown + streaming, two independent sessions, provider switch, clear/refresh, slash commands (`/help`, `/clear`, `/remember`, `/forget`, `/facts`, `/remind`, `/alarm`, `/call`, `/theme`), error/retry states.
4. **Memory:** facts CRUD, About You, per-character conversation history toggle, "What Josh/Hope knows about you" screen.
5. **Reminders & alarms:** one-off reminders, recurring alarms with sound, list/cancel, missed items, hydration/eye-rest, DND.
6. **Core tools:** open app, open URL, web search, set alarm/reminder, remember/forget facts, WhatsApp/phone call, open maps, play media search, clipboard read, flashlight — via function calling.
7. **Proactive:** first meeting, daily greeting, random tips, jokes (62-joke library), hydration/eye-rest.
8. **Two native mini-apps:** Tier List and Kitchen (or Whiteboard if you prefer; Tier List is the most demo-friendly).
9. **Settings:** theme (5), size, sounds, provider/keys, voice style placeholder, About You, privacy (local-only badge).
10. **Home-screen widget (optional stretch):** static Josh/Hope + "Open chat" button.

Everything else is Phase 2/3.

---

## 5. Tech plan (Flutter)

**Stack**

| Concern | Choice |
| --- | --- |
| SDK | Flutter 3.35+ (Dart 3.9+), Android minSdk 26, targetSdk 35/36 |
| State | Riverpod (`flutter_riverpod`) |
| Routing | `go_router` |
| Local DB | Drift (SQLite) or Isar; Drift is stable and testable |
| Secure keys | `flutter_secure_storage` |
| Networking | `dio` (SSE/streaming for chat) + `web_socket_channel` (realtime voice, MCP) |
| Markdown | `flutter_markdown` (or `gpt_markdown`) |
| Overlay | `flutter_overlay_window` + small platform channel for the foreground service and window flags; or a native Kotlin `Service` + `WindowManager` drawn by Flutter engine |
| Animations | Sprite sheet playback (`SpriteWidget`/`flame`) or Rive; extract frame state names from the desktop sets only as reference |
| Notifications/alarms | `flutter_local_notifications` + `android_alarm_manager_plus` / WorkManager (`workmanager`) |
| Speech | `speech_to_text` (dictation), `flutter_tts` (speak replies/briefs) |
| Realtime audio | `record` + `just_audio` or `flutter_sound` (PCM16 streaming), `audio_session`, WebSocket |
| Android intents | `android_intent_plus`, `url_launcher`, `device_apps` (list/launch apps), `app_settings` |
| Misc | `battery_plus`, `permission_handler`, `share_plus`, `path_provider`, `package_info_plus` |

**App architecture (feature-first)**

```
lib/
  app/                 theme, router, di
  core/                config, secure storage, http client, prompts, utils
  data/                drift database, repositories (settings, memory, chat, reminders, alerts, modules)
  features/
    onboarding/
    companions/        overlay service bridge, sprite controller, overlay bubbles
    chat/              chat sheet, streaming provider clients, slash commands
    voice/             call screen, realtime client, speech_to_text, tts
    memory/            facts, about you
    reminders/         reminders + alarms + health nudges
    proactive/         greeting, morning brief, reflection, jokes, occasions
    miniapps/
      tierlist/
      kitchen/
      whiteboard/
      places/
    tools/             tool registry, intents, function declarations
    settings/
  main.dart
android/
  app/src/main/kotlin/.../OverlayService.kt, AlarmReceiver.kt, BootReceiver.kt, MainActivity.kt
```

**Repository pattern:** each domain exposes a `Repository` backed by Drift and a Riverpod `Notifier`. Prompt builders mirror `SharedCapabilities.cs` / `RealtimeInstructions.cs` (Josh/Hope intro, shared behaviour rules, memory block, About You block, tool discipline, "only claim what a tool returned").

**AI layer**

- Default: **Gemini API** (user key) with function calling, streaming, vision, and search grounding for the morning brief.
- Optional: OpenAI-compatible chat completions, Anthropic messages; keep a `ChatProvider` interface with `stream(messages, tools)`.
- For a "no-key" on-boarding later: your own tiny relay (Cloudflare Worker / Fly.io) holding keys, issuing short-lived tokens; never ship a shared API key inside the APK.
- Realtime voice: Gemini Live API or OpenAI Realtime (ephemeral token from relay); if not available, use on-device dictation + TTS.

**Android platform specifics**

| Need | Details |
| --- | --- |
| Floating overlay | `SYSTEM_ALERT_WINDOW` permission (user grants via Settings). Foreground service with `foregroundServiceType="specialUse"` (declare subtype `companion_overlay`) or `mediaPlayback` while a call runs. Show an ongoing notification ("Josh & Hope are on your screen") with Hide/Open actions. Handle Android 14/15 FGS start restrictions (start from visible activity or boot receiver with allowed types). |
| Play Store policy | Overlay apps are allowed but must declare `specialUse` FGS and explain the use in the Play Console; show an in-app disclosure before requesting overlay. Keep a non-overlay mode (home widget + notification) in case you publish a Play build without overlay. |
| Alarms | `POST_NOTIFICATIONS`, `SCHEDULE_EXACT_ALARM`; full-screen intent notification for ringing alarms; reschedule on boot. |
| Microphone | `RECORD_AUDIO`, runtime request; while on a call use `FOREGROUND_SERVICE_MICROPHONE` and `microphone` type. |
| Battery | Ask user to exempt the app from battery optimization for reliable bubbles; degrade gracefully. |
| Sprites | The 786 extracted frames are reference only (Taskies/BhAI art). Use them locally for prototyping or commission/create your own Josh & Hope art for release. |
| Permissions list | `SYSTEM_ALERT_WINDOW`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`, `FOREGROUND_SERVICE_MICROPHONE`, `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM`, `USE_EXACT_ALARM` (alarm-clock category only), `RECORD_AUDIO`, `INTERNET`, `QUERY_ALL_PACKAGES` (only if listing apps for `open_app`; otherwise use a launcher intent). |

---

## 6. Data model (Android, local-first)

```
Settings(key,value)                // theme, sizes, sounds, dnd, provider, voice style, history on/off
ApiKeys(provider) -> secure storage
Profile(name, country, city, language, gender, birthday, anniversary, momBirthday, dadBirthday)
Fact(id, text, createdAt)
Message(id, character, role, text, createdAt)         // max 60/character when history on
Reminder(id, dueAt, text, recurrence, done)
Alarm(id, hour, minute, daysMask, label, enabled)
Reflection(id, date, text)
TierList(id, title, tiersJson, createdAt, updatedAt)
Board(id, title, columnsJson, updatedAt)
KitchenItem(id, name, kind, updatedAt)
Place(id, label, address, lat, lng)
OccasionLog(id, date)
```

All local. Chat sharing is **not** copied from desktop. Export/import JSON in Settings is a nice Phase 2 addition.

---

## 7. Design direction

- **Characters first:** Josh (calm, teal/blue palette) and Hope (warm, amber/coral palette). Idle → walk → talk → react states. Small bubble with tail; character can sit at screen edge and peek in when a notification arrives.
- **Themes:** keep the five names — Ember, Coal (default dark), Midnight, Cloud, Moss — as Material 3 colour schemes.
- **Chat sheet:** compact bottom sheet over the overlay (like a chat head), provider chip (⚡), call button, mic button, pin, DND; rounded glassy cards; JetBrains Mono/Cascadia-like accents for chips.
- **Onboarding:** 4 short pages with a live preview of the overlay; request permissions at the moment they are needed and explain each in one sentence.
- **Tone:** short, friendly, never noisy. DND is one tap away.

---

## 8. Milestones (with git pushes after each)

| Milestone | Deliverable | Push |
| --- | --- | --- |
| M0 Research (done) | spec.md, research doc, RE notes, REA setup | yes |
| M1 Scaffold | `flutter create` (org `tech.taskies` or your own), folder structure, theme, router, Drift schema, CI (analyze + test) | yes |
| M2 Companions overlay | Overlay permission flow, foreground service, overlay characters (idle/walk/drag/pin/hide), tap opens chat | yes |
| M3 Chat + memory | Provider interface (Gemini first), streaming chat sheet, personas, memory facts, About You, provider switch, slash commands | yes |
| M4 Reminders & proactive | Alarms/reminders, hydration/eye-rest, DND, daily greeting, first meeting, jokes, tips | yes |
| M5 Core tools | Function-calling tool registry + Android intents (open app/URL, web search, call/WhatsApp, maps, media, clipboard, flashlight) | yes |
| M6 Mini-apps | Tier List + Kitchen (or Whiteboard) with AI tool hooks | yes |
| M7 Voice | Realtime call screen (relay or BYO key), mute, speaker, styles; dictation + TTS fallback | yes |
| M8 Polish & release | Onboarding polish, settings, tests, release APK/AAB, Play listing assets, privacy policy | yes |

*(No Flutter code yet: Flutter SDK is not installed on this machine. Milestone M1 starts once Flutter + Android toolchain are available or you ask me to install them.)*

---

## 9. Risks and decisions for you

1. **Art & branding:** Josh/Hope sprite art and the Taskies name belong to BhAI. For a public release, do you have permission to reuse them, or should the Android app use new original characters/art? (The extracted sprites are kept local for prototyping only.)
2. **App name:** keep "Taskies" (risk of Play Store confusion with to-do apps and possible trademark issue) or subtitle it, e.g. "Taskies: Josh & Hope".
3. **AI keys:** bring-your-own Gemini key (free, no backend) vs. a relay backend with your key (better onboarding, needs hosting + billing safeguards). MVP can do BYO key.
4. **Overlay in Play Store:** overlay + `specialUse` service is allowed but needs a disclosure and may get review questions. Keep a fallback mode (widget/notification) if needed.
5. **Ordering modules (Swiggy/Domino's):** skip them unless you have partner/API access or are willing to use deep links only.
6. **Voice relay:** the desktop relay (`lilagents-voice-relay.onrender.com`) is Taskies' own service with an invite code; do not depend on it. Plan your own relay or BYO key.
7. **Package/application id:** e.g. `tech.taskies.app` (needs to be a domain you control) or `com.emilshain.taskies`.

The recommended default choices for a first version: **new original art inspired by the two-character concept, name "Taskies: Josh & Hope", BYO Gemini key, overlay + widget fallback, no ordering modules.**

---

## 10. Permissions and store checklist (MVP)

- [ ] In-app disclosure dialog explaining overlay + notification access before requesting.
- [ ] Ongoing notification with "Hide companions" action.
- [ ] Battery-optimization prompt only after first reminder is set (never at launch).
- [ ] Privacy policy: local-only storage; API keys in secure storage; no analytics.
- [ ] Data safety form: no data collected/shared (if BYO key and local-only).
- [ ] Adaptive icon, feature graphic, 4–6 screenshots showing overlay, chat, call, tier list, reminders.
- [ ] Target API 35+, 16 KB page-size compatible native libs (Flutter 3.35+ satisfies this).
