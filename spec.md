# Taskies — Feature Specification

A feature-by-feature description of the **Taskies** Windows desktop app, written from static analysis of `ref/Taskies.exe` and public information from [taskies.tech](https://taskies.tech). It is the reference for rebuilding Taskies as a Flutter Android app (see [docs/android-app-research.md](docs/android-app-research.md)).

| Item | Value |
| --- | --- |
| Product | Taskies — "tiny AI companions for your taskbar" |
| Publisher | BhAI (taskies.tech, growth@taskies.tech) |
| Website | https://taskies.tech (games at https://taskies.tech/games) |
| Analysed binary | `ref/Taskies.exe`, 147,974,261 bytes, SHA-256 `6f26fcc4971667dd31f4581429ac8e5ffe4f0832db9505bac1119d3371e77e62` |
| Version | 1.0.43.0 (ProductVersion `1.0.43+281d0d78020ffff3bd046bd8161848d1b7ae4a7d`) |
| Platform | Windows 10 / 11, x64 |
| Tech stack | .NET 8 (`net8.0`, WPF), single-file bundle, self-contained win-x64 |
| Update channel | GitHub Releases of `ministryoftruthbhaidotcom/lilagents-app` |
| Analysis method | Static only. The binary was **not** executed. Details in [docs/reverse-engineering-notes.md](docs/reverse-engineering-notes.md). |

---

## 1. Product concept

Taskies puts two small animated characters on the user's Windows taskbar:

- **Josh** (internal id `bruce`) — calm, practical, thoughtful, reassuring, concise.
- **Hope** (internal id `jazz`) — energetic, upbeat, warm, encouraging, short punchy sentences.

They are "sibling agents" that live inside one app. Each has its **own AI session and provider**, its own chat popover, and its own memory of the shared conversation (in-memory session, optional saved history). A user can chat by typing, talk by dictating, or start a **live voice call**. The characters can act on the PC through tools (open apps, play media, find files, set alarms, order food in India, …), and they proactively speak up: greetings, reminders, morning briefs, night reflections, festival wishes, jokes and health nudges.

The marketing line: *"Two tiny AI companions that live on your taskbar. Meet Josh & Hope. They roll around while you work. Includes live voice calls, so you can talk to Josh & Hope in real time. No sign-up, no code."*

---

## 2. Glossary

| Term | Meaning |
| --- | --- |
| Character / companion | One of the two mascots (Josh = `bruce`, Hope = `jazz`). |
| Overlay | Transparent, click-through-aware WPF window layer where characters walk along the taskbar. |
| Popover | The chat window attached to a character. |
| Bubble | Small speech bubble shown by a character (reminders, greetings, teasers). |
| Session | In-memory chat with a provider for one character. |
| Provider | AI backend: Claude, Codex, Copilot, Gemini, OpenCode, Ollama or OpenClaw. |
| Tool | Function the AI can call (chat tools, realtime voice tools, module tools). |
| `[CMD: /x]` | Action token the AI appends to a chat reply; the app executes it. |
| Module | Pluggable capability pack (Swiggy, Domino's, Whiteboard, …) exposed as tools. |
| MCP | Model Context Protocol — used as client (Swiggy, Domino's, Windows-MCP) and for external servers. |

---

## 3. Architecture overview (as shipped)

```
Taskies.exe  (.NET 8 single-file bundle, self-contained)
└─ Taskies.dll (WPF app)
   ├─ Taskies            App startup, tray icon, single instance, --autostart, --diagnose
   ├─ Taskies.Overlay    OverlayWindow: taskbar characters, bubbles, context menu, calls
   ├─ Taskies.Character  WalkerCharacter, SpriteRenderer, BubbleWindow, sizes
   ├─ Taskies.Popover    PopoverWindow: chat UI, slash commands, streaming, mic, call
   ├─ Taskies.Providers  SessionFactory + Claude/Codex/Copilot/Gemini/OpenCode/Ollama/OpenClaw
   ├─ Taskies.Voice      Voice input (Windows speech) + Realtime voice agent and relay client
   ├─ Taskies.Tools      AgentTools: 36 chat tool declarations and executors
   ├─ Taskies.Modules.*  11 modules (Swiggy, Domino's, Places, Events, WhatsApp, Whiteboard,
   │                     Tier List, PC Control, Kitchen, Deals, Songs) + MCP module base
   ├─ Taskies.Core.*     Settings, memory, history, alarms, reminders, calendar, horoscope,
   │                     jokes, morning brief, reflection, occasions, places, PDF, telemetry,
   │                     model selection, updater, diagnostics
   ├─ Taskies.Browser    WebView2 browser tabs + closed-tab archive
   ├─ Taskies.Win32      P/Invoke: hotkeys, screen capture, glass window, taskbar info
   └─ Taskies.Windows    Dialogs: About You, alarms, catalog, duplicates, tabs, updates, etc.
```

Runtime data is kept under `%APPDATA%\Taskies` (legacy `%APPDATA%\LilAgents` is migrated). The program installs under `%LOCALAPPDATA%\Taskies`.

---

## 4. Feature specification

Priority tag: **[P1]** = must exist in the Android rebuild, **[P2]** = valuable, **[P3]** = optional / later, **[—]** = Windows-only, adapt or drop.

### F01 — Install, first run and onboarding

- **[P1] Setup wizard** (3 pages): choose install location, choose an AI provider / connect an account, then finish. It can copy the app to the chosen location and relaunch from there. Detects providers already installed on the machine and offers installers (e.g. Ollama, ~3 GB, or CLI install commands).
- **[P1] "About You" dialog** (required on first run): collects name (from the conversation), **country, city, language, gender**. Used for language, gendered grammar, regional services and addresses. Completable later in Settings.
- **[P1] First meeting**: first chat message introduces the character ("Hi, I'm Josh! Hope and I are Taskies: two little helpers who live on your taskbar…") and asks what to call the user; it reads up to 3 replies to capture the name.
- **[P2] Single instance**: a named mutex (`Taskies.SingleInstance.v1`); launching again signals the running instance (`Taskies.ShowAgents.v1`) to reveal both characters.
- **[P2] Boot splash** up to 12 s while characters load; hidden on later starts with `--autostart`.
- **[P2] Autostart**: registers/unregisters launch at Windows sign-in (`AutoStartService`, `/autostart on|off`).
- **[P3] Command-line flags**: `--autostart` (no splash), `--diagnose [--out file]` (runs provider diagnostics and exits).
- **[P2] System tray icon**: Characters (Josh/Hope visible), Character Size (Large/Medium/Small), Theme (Ember/Coal/Midnight/Cloud/Moss), Sounds Enabled, Disk Report (C:), App Catalog, Idea Board, Settings, version + Check for updates, Quit.
- **[P2] Boot splash, error dialogs, provider diagnostics window**.

Android mapping: onboarding = welcome carousel + permission requests (overlay, notifications, microphone) + API key or provider choice + About You; autostart = start-on-boot toggle (foreground service).

### F02 — Characters and overlay

- **[P1] Two animated sprites** rendered at 270×480 px source frames, three directional sets: `bruce` (240 frames), `bruce-left` (266), `jazz` (280). Frames show walking, idle, talking, greeting and reaction poses. Sizes: small / medium / large (`CharacterSize`).
- **[P1] Taskbar walkers**: characters stand and walk along the taskbar edge, stay inside work area, support multi-monitor and DPI scaling, snap to the taskbar edge (bottom/top/left/right).
- **[P2] Drag to move** a character; **Pin** stops walking.
- **[P2] Visibility** toggles per character (tray menu and settings).
- **[P1] Click character → chat popover** opens anchored to the character. A character can be shown/hidden independently.
- **[P2] Bubbles**: speech bubbles above a character for reminders, greetings, morning brief teaser, missed alarms, first meeting.
- **[P2] Hide in full screen**: characters step aside during full-screen apps/games; explained once.
- **[P2] Proactive behaviour**: characters talk to each other (e.g. Josh greets, then Hope greets the user aloud), show idle tips about features (`StartupGreeter`: hotkeys, reminders, drag, pin, mic, providers…).
- **[P2] Global hotkeys**: `Win+Alt+Space` summons/reveals the companions; `Win+Alt+S` takes a window screenshot and asks the character about it (`ScreenCaptureHelper`, picture reader / Gemini vision).
- **[P2] 5 colour themes**: ember, coal (default), midnight, cloud, moss. Applied to popovers, bubbles, dialogs, tray feedback.
- **[P3] Celebration overlay** (used for occasions/songs) and **Do Not Disturb** toggle from the chat header (silences proactive bubbles and sounds).

Android mapping: replace the taskbar with a **floating overlay** (chat-head style). Walk on the screen bottom edge / home bar area or float freely; drag, pin, hide, bubbles as overlay toasts. Full-screen hide = hide when another app is in immersive/fullscreen mode. Global hotkeys = quick-settings tile / notification action / home-screen widget.

### F03 — Chat popover

- **[P1] Chat UI** attached to a character: message list rendered as Markdown (headings, lists, code, links, bold), streaming replies, typing indicator ("AI is thinking…"), auto-scroll, message history replay (last 20 shown, earlier counted).
- **[P1] Text input**: placeholder "Ask anything... (/help for commands)", Enter to send. The AI's reply is streamed token by token.
- **[P1] Two independent sessions**: Josh and Hope each have their own provider, session and popover.
- **[P1] Refresh (↺)** clears the current in-memory session and starts fresh.
- **[P2] Provider switch (⚡ button)** changes the provider for that character on the fly (with "not available → switch / open settings" recovery).
- **[P1] Live voice call button (phone)** starts/ends a realtime call inside the popover; shows call state, mic mute toggle, call style button; background tool results are spoken back to the call.
- **[P2] Dictation (mic button)**: Windows speech recognition ("Click to talk, I'll keep listening until you click again or close the chat"); states: setting up engine, listening, stop.
- **[P2] Slash commands** (see F05) executed locally with formatted feedback.
- **[P2] `[CMD: /x]` tokens** at the end of an AI reply are detected and executed silently (see F05).
- **[P2] DND toggle**, **Pin character** toggle, **Open Settings**, **Switch provider** hints.
- **[P2] Feature showcase /help intro** lists things the character can do.
- **[P3] Drop PDFs onto the popover** to merge (`/mergepdf` flow), clipboard button (`/clip`), copy last reply (`/copy`).
- **[P2] Saved conversation history**: optional `history-<character>.json` (max 60 messages, roles user/assistant) restored when conversation memory is enabled. Otherwise the session is memory-only.

Android mapping: a chat bottom sheet / floating chat head opens the conversation. Material 3, markdown widget, streaming via SSE, provider switcher, mic button (speech_to_text), call button opens the live call screen. Persist sessions in local DB.

### F04 — Personas, AI providers and model selection

**Personas** (system prompts in `SharedCapabilities.cs`, `RealtimeInstructions.cs`):

- Josh: calm, practical, grounded, reassuring, concise. Hope: warm, upbeat, energetic, excited for the user. Both must answer as Josh/Hope, never as the underlying model, and know they are sibling characters in one app with separate sessions.
- Shared rules: default to conversation; only emit an action when the user explicitly asks; at most one `[CMD: /x]` per reply; never pretend an action happened; ordering food is only for modules/voice, not plain chat; games pointer to https://www.taskies.tech/games; tool-use discipline; only report tool results.
- Prompt also injects: OS info, region, remembered facts, About You block, language rule, current version rule, ordering constraint.

**Providers** (`SessionFactory.cs`, `AvailableProviders.cs`):

| Provider | How it runs | Notes |
| --- | --- | --- |
| Claude | Claude Code CLI on the machine | Sign-in via Claude CLI; full-access consent prompt. |
| Codex | Codex CLI | Sign-in via Codex; uses account models. |
| GitHub Copilot | Copilot CLI | Sign-in flow. |
| Gemini | Google Generative Language API (`generativelanguage.googleapis.com/v1beta/models`) | API key stored encrypted; supports vision, search grounding, tools. Also default realtime engine. |
| OpenCode | OpenCode CLI | Sign-in flow. |
| Ollama | Local Ollama server | Optional local install (~3 GB); model picker. |
| OpenClaw | WebSocket gateway (`ws://localhost:3001`) | Experimental, with auth token. |

- **[P2] Model auto-selection** (`BestModelResolver`): picks the best model per provider from live model lists (Claude, Codex, Gemini) with a cache.
- **[P2] Provider fallback** and **readiness checks**; clear messages when a CLI is missing; "Connect Claude or Codex in Settings to type" state.
- **[P2] Diagnostics**: per-provider health checks (`--diagnose` and Settings).
- **[P2] Secrets**: API keys and stored contacts/places are encrypted at rest with Windows DPAPI (`SecretProtector` → `ProtectedData`).

Android mapping: there are no local CLIs on Android. Use direct APIs with user-supplied keys stored in `flutter_secure_storage`: Gemini API (primary), OpenAI-compatible and Anthropic as options, optional Ollama on LAN. Keep the two personas and system-prompt rules.

### F05 — Agent tools, commands and actions

There are three layers: **chat tools** (function calling + legacy `[CMD:]`), **realtime voice tools**, and **slash commands**.

**5.1 Chat tools (36)** — declared in `AgentTools.DeclarationsJson`:

| Group | Tools |
| --- | --- |
| Files & disk | `get_disk_usage`, `list_files`, `read_file`, `read_file_preview`, `analyze_file` (text/PDF/Office + vision on images), `search_files`, `move_file`, `create_file`, `create_folder`, `find_duplicates`, `organize_folder` |
| Apps & web | `open_app`, `install_app`, `open_url`, `suggest_tool`, `open_suggested_tool`, `find_streaming`, `play_media`, `set_default_browser`, `open_tab_organizer` |
| Browser recall | `search_closed_tabs`, `reopen_closed_tab`, `remove_closed_tab` |
| Time | `schedule_reminder`, `list_reminders`, `cancel_reminder`, `set_alarm` |
| Memory | `remember_fact`, `forget_fact`, `list_facts` |
| Companion | `consult_partner` (ask the other character for a second opinion) |
| System | `read_clipboard`, `set_launch_at_startup`, `set_brightness`, `set_system_theme`, `quit_app` |

**5.2 Realtime voice tools (40)** — `RealtimeTools.cs`: `search_web`, `suggest_tool`, `open_suggested_tool`, `open_app`, `install_app`, `play_music`, `watch`, `close_tabs`, `find_file`, `organize_folder`, `set_reminder`, `set_alarm`, `set_brightness`, `dark_mode`, `remember`, `forget`, `list_facts`, `list_reminders`, `cancel_reminder`, `list_alarms`, `cancel_alarm`, `find_duplicates`, `merge_pdfs`, `disk_usage`, `move_file`, `rename_files`, `confirm_rename`, `cancel_scan`, `open_url`, `set_default_browser`, `open_app_catalog`, `recall_tabs`, `reopen_tab`, `forget_tab`, `set_autostart`, `read_clipboard`, `check_for_updates`, `quit_app`, `open_settings`. Plus module tools are merged in at call time.

**5.3 Slash commands (local, no AI)** — from `/help` and the command parser:

`/help`, `/clear`, `/copy`, `/clip`, `/remind <when> <message>`, `/reminders`, `/cancelreminder <id>`, `/alarm <time> [days] [label]`, `/alarms`, `/cancelalarm <id>`, `/quit`, `/update`, `/remember <fact>`, `/forget <substring>`, `/facts`, `/open <app>`, `/install <app>`, `/apps`, `/appstore`, `/play <song>`, `/watch <title> [platform] [browser]`, `/openurl <url> [browser]`, `/brightness <0-100>`, `/darkmode [dark|light]`, `/disk [drive]`, `/board`, `/whiteboard`, `/defaultbrowser [browser]`, `/autostart [on|off]`, `/tabs`, `/find <query>`, `/move "<src>" "<dest>"`, `/rename "<folder>" "<*.ext>" "<Pattern_###.ext>"`, `/confirmrename`, `/duplicates "<folder>"`, `/cancelscan`, `/organize "<folder>"`, `/recall <query>`, `/recallopen <id>`, `/recallforget <id>`, `/mergepdf "<a.pdf>" "<b.pdf>" …`, `/theme`, `/settings`, `/checkupdate`.

**5.4 `[CMD: /command]` protocol** (for providers without native tool calling):

- The system prompt teaches the model to end its reply with at most **one** `[CMD: /x]` token; the app parses and executes it silently.
- Two or more tokens in one reply → the app refuses all of them.
- Commands exist for: `/open`, `/openurl`, `/play`, `/watch`, `/find`, `/disk`, `/duplicates`, `/organize`, `/move`, `/rename`, `/confirmrename`, `/tabs`, `/recallopen`, `/recallforget`, `/recall`, `/remember`, `/forget`, `/alarm`, `/alarms`, `/cancelalarm`, `/remind`, `/reminders`, `/cancelreminder`, `/brightness`, `/darkmode`, `/apps`, `/install`, `/settings`, `/autostart`, `/defaultbrowser`, `/clip`, `/mergepdf`, `/quit`, `/update`.
- Destructive actions ask for confirmation (move, create, rename preview → confirm, install, orders).

**5.5 Safety rules**

- PC Control and file tools never type passwords/card numbers/codes, never press buy/pay/send, and cannot see/touch password managers, banking pages, WhatsApp, Windows Security or Taskies itself.
- Install links only come from the curated App Catalog; unknown apps are refused.
- Orders are always confirmed by the user first; payment by UPI QR (generated with QRCoder) or cash on delivery.

Android mapping: keep the tool concept, replace Windows actions with Android intents: open app (`android_intent_plus` / `device_apps`), open URL, set alarm/reminder, web search, clipboard, flashlight, DND, volume, media search, remember/forget facts. Drop file-system-wide tools and PC control. Module tools map to native mini-apps.

### F06 — Live voice calls and speech

- **[P1] Realtime voice agent**: full-duplex call with a character. Audio in/out with echo cancellation (`WebRtcEchoCanceller` via `webrtc-apm.dll`), level meter, call phases (idle, connecting, listening, speaking), mic mute, call debounce, "call idle" auto-end.
- **[P1] Engines**: `RealtimeEngineConfig` defaults to **Gemini**; optional **OpenAI Realtime** (`gpt-realtime`, selectable voices per character). The default path requests a session token from the **voice relay** (`https://lilagents-voice-relay.onrender.com/session`, with an invite code) which returns a WebSocket URL, model and voice; the setting `voiceRelayUrl` overrides the relay.
- **[P2] Realtime instructions**: character persona (Josh/Hope), current date/time, conversation-so-far memory, "remember without being asked", "only state what a tool returned", version rule, games pointer, memory instructions, plus **call styles**: `normal`, `brief`, `fuckoff`, `sexy` (layered onto the prompt; cycle button in the call UI).
- **[P2] Voice tools**: 40 tools (see F05) + module tools; `ToolRepeatGuard` prevents loops; background results are announced in the call.
- **[P2] Call opening**: first call greets; `CallKickoff` says the call just started; if both are visible, Hope greets after Josh.
- **[P2] Dictation**: Windows speech recognition with push-to-toggle mic; "Setting up voice, Windows is downloading the speech engine (~30 s on first use)".
- **[P3] Morning brief can be spoken** (`morningBriefSpeak`).

Android mapping: realtime call via WebSocket (Gemini Live API or OpenAI Realtime with ephemeral keys, or your own relay), `record` + `audio_session` + `flutter_sound`/`just_audio` for PCM streaming, foreground service with microphone type, speakerphone toggle. Fallback: speech_to_text → chat → flutter_tts.

### F07 — Memory and personalisation

- **[P1] Persistent facts**: `memory.json` stores durable facts about the user (text, addedAt) plus string preferences. Facts are injected into every chat/voice prompt. Tools: `remember_fact`, `forget_fact`, `list_facts`, `/remember`, `/forget`, `/facts`. Adding a "user lives in X" fact replaces older place facts and updates About You city.
- **[P1] About You**: name (learned), country, country code, city, language (28 languages), gender (female/male/non-binary/prefer not to say), birthday, anniversary, mom/dad birthdays. Injected as an "About the user" prompt block with gendered grammar rules per language.
- **[P2] Conversation memory**: optional `conversationMemoryEnabled`; per-character `history-<name>.json` (up to 60 messages), restored on open; sessions otherwise in-memory only.
- **[P2] Partner consult**: `consult_partner` asks the other character's AI for a second opinion / split work.
- **[P2] User preferences file** (`user_preferences.json`) used by the startup habit tracker and daily preferences.

Android mapping: store facts, profile, and messages in SQLite (Drift) or Isar; inject the same prompt blocks; add a "What Josh/Hope remembers" screen with delete controls. Keep secrets in secure storage.

### F08 — Reminders and alarms

- **[P1] One-off reminders**: `ReminderService` with persistence (`reminders` file) and recurrence kinds; parse natural times (`20m`, `2h`, `5pm`); fires as a character bubble; missed reminders (app closed / laptop asleep) are shown at next launch ("You missed your 7:30 alarm…"); can be cancelled by id or message match.
- **[P1] Recurring alarms**: `AlarmsRepository` / `AlarmService` — clock time, days (daily, weekdays, weekends, `mon,wed,fri`), label, looping alarm sound (`alarm.wav`), ringing UI, missed alarms; list/cancel; alarm editor dialog.
- **[P2] Health reminders**: hydration every N minutes (default 45) and eye-rest every N minutes (default 20), delivered as character bubbles.
- **[P2] Meeting reminders**: Outlook and Google Calendar sources with lead minutes (default 5).
- **[P2] Do Not Disturb**: suppresses proactive bubbles and sounds.
- **[P2] Notification sounds**: ping sounds (`ping-aa…ping-jj`, mp3/m4a) and alarm; Sounds Enabled setting.

Android mapping: `flutter_local_notifications` with exact alarms (`SCHEDULE_EXACT_ALARM`), full-screen intent for alarms, boot receiver to reschedule, or `android_alarm_manager_plus` for periodic checks. Use foreground-service bubble for "ringing" in-app; health reminders via periodic work.

### F09 — Proactive companion features

| Feature | Behaviour | Settings |
| --- | --- | --- |
| **[P2] Daily greeting** | Once a day, a character greets the user (by name if known, time-of-day emoji, e.g. "good afternoon, <name>"). | `dailyGreetingEnabled`, last date |
| **[P2] Morning brief** | In a morning window (default 5:00–23:00), a character delivers "☀️ Your morning brief": greeting + current headlines on the user's interests (via Gemini Search grounding) + optional horoscope; can be spoken; bubble teaser. | `morningBriefEnabled`, interests, speak, includeHoroscope, start/end hour, last date |
| **[P2] Night reflection** | In a night window (default 22:00–05:00), the AI writes a short reflection on the day, what mattered, and saves a correction/pending memory; delivered next time a character is on screen. | `reflectionEnabled`, night hours, last date |
| **[P2] Horoscope** | Consent dialog; zodiac from birth date or sign; daily horoscope fetched from `freehoroscopeapi.com`; shown once per day; prompt logic and decline handling. | `horoscopeEnabled`, zodiac, birthDate, counters, declined |
| **[P2] Special occasions** | On the user's birthday, anniversary, mom's/dad's birthdays, Mother's/Father's/Children's Day, New Year and country festivals (Diwali, Holi, Eid, Christmas, Thanksgiving, Lunar New Year, Women's/Men's Day), a character fires a celebration prompt and (with Songs) a personal song. | `occasionsEnabled`, dates, holidays toggle, last-fired map |
| **[P2] Jokes** | joke library (61 entries extracted; history says 62) with keyword matching; a character tells a joke every N minutes when enabled. | `jokesEnabled`, `jokesIntervalMinutes` |
| **[P2] Startup tips & habits** | Random feature tip bubbles at startup (hotkeys, mic, reminders, drag, pin…); startup habit tracker records apps seen each day (process, display name, streak, approved, lastSeen) in `user_preferences.json`. | — |
| **[P2] First meeting** | One-time introduction + name capture (see F01). | `firstMeetingDone` |
| **[P2] Missed reminders/alarms** | Shown as bubbles at launch. | — |
| **[P3] Auto update check** | Periodic check every few hours + on demand; update dialog with download progress and install. | — |

Android mapping: use WorkManager for daily greeting, morning brief, reflection, horoscope, jokes and occasion checks; local notifications with character avatar; respect DND and battery settings. Morning brief needs a search-capable model (Gemini grounding or a search API).

### F10 — Mini-app modules

11 modules registered in `ModuleHost`: ids `swiggy`, `dominos`, `places`, `events`, `whatsapp`, `whiteboard`, `tierlist`, `pc`, `kitchen`, `deals`, `songs`. Each exposes `*_` prefixed tools to chat/voice and a Settings card with connect/disconnect.

| Module | What it does | Tools (sample) | Android plan |
| --- | --- | --- | --- |
| **[P3] Swiggy** | Connect Swiggy account via MCP/OAuth in browser (sign-in lasts ~5 days). Order food/groceries, book a table; confirm before ordering; pay by UPI QR or COD. | `swiggy_food_search_restaurants`, `swiggy_food_search_menu`, `swiggy_food_update_food_cart`, `swiggy_food_get_food_cart`, `swiggy_food_flush_food_cart`, `swiggy_food_fetch_food_coupons`, `swiggy_food_apply_food_coupon` | Not in MVP. Later: deep links to Swiggy app or server-side MCP relay; needs official API/business access. |
| **[P3] Domino's India** | Order/reorder pizza, track order; SMS OTP sign-in; confirm; UPI QR or COD. | via MCP server | Later / deep link only. |
| **[P2] Deals** | "Where's the cheapest margherita?" — compares up to 5 open, well-rated Swiggy places by final price (taxes + delivery), ranks them as a tier list, leaves the cheapest in cart; uses saved bank/card offers (never card numbers). | `deals_find`, `deals_cards` | Depends on Swiggy; skip in MVP. |
| **[P2] Tier List** | Rank anything S→E tier with short reasons; web page at taskies.tech/tierlist; lists kept on PC/browser. | `tierlist_show`, `tierlist_change` | **Build natively in Flutter** (drag between tiers, AI generates ranked list with reasons). |
| **[P2] Whiteboard (Idea Board)** | Boards with columns and sticky notes, opened in the browser (taskies.tech/boards/…) with a local board store; add/move/remove notes and columns, arrange, read board, "put that on the board". | `whiteboard_open`, `whiteboard_add_note`, `whiteboard_add_column`, `whiteboard_move_note`, `whiteboard_remove_note`, `whiteboard_rename_column`, `whiteboard_arrange`, `whiteboard_read`, `whiteboard_use` | **Build natively in Flutter** (canvas/grid board, local storage, share/export). |
| **[P2] Kitchen** | Rough grocery inventory; "tell them what you bought, cooked or ran out of"; one daily nudge in chat/call; meal ideas; shopping list; updates from Instamart orders when Swiggy connected. | `kitchen_list`, `kitchen_update`, `kitchen_shopping`, `kitchen_meal_idea`, `kitchen_settings` | **Build natively in Flutter** (local inventory + AI meal ideas via tool; sync optional). |
| **[P3] Events** | Hand-picked city events feed downloaded to PC and matched locally (city never sent); suggests matching events with booking link, never repeats an event. | `events_find`, `events_set_city`, `events_share` | Phase 2/3: remote feed or curated list; deep links. |
| **[P2] Places** | Pin delivery address on a small OpenStreetMap map (Leaflet tiles) for orders/services; saved encrypted on PC. | `places_pick_on_map`, `places_saved` | **Build natively**: map picker (OSM tiles) + saved addresses for Android. |
| **[P3] WhatsApp calls** | "Call Mom on WhatsApp" — looks up contacts in WhatsApp for Windows chats, stores numbers encrypted, confirms, starts call. Only calls, no message reading/sending. | `whatsapp_call`, `whatsapp_save_contact`, `whatsapp_forget_contact` | Easy on Android: deep link `whatsapp://send?phone=` / contact picker. |
| **[P2] Songs** | On birthdays/occasions and when feeling low, AI writes short personal lyrics (first name + light interests only), music generated via ElevenLabs through Taskies' server; plays on a character; never during calls/fullscreen/DND. | `songs_cheer_up`, `songs_play`, `songs_stop` | Phase 3 (needs a music-generation backend). |
| **[—] PC Control** | PROTOTYPE. Sees and works Windows windows through **Windows-MCP** (`uvx windows-mcp@0.8.5 serve`, local HTTP MCP at 127.0.0.1): click, type, scroll, shortcuts, open apps, read page, Steam/Spotify, screenshots, web search, routines; AskFirst confirmation; Esc twice stops; Gemini vision for unreadable windows; strict safety denylist. | `pc_snapshot`, `pc_see`, `pc_click`, `pc_type`, `pc_scroll`, `pc_shortcut`, `pc_app`, `pc_window`, `pc_screenshot`, `pc_task`, `pc_routine`, `pc_stop`, … | **Drop.** Optional future: Android AccessibilityService-based device control (high-risk, not MVP). |
| **[P2] MCP client support** | `McpModule` base connects to remote MCP servers (streamable HTTP, OAuth, stored tokens) and exposes their tools to the agent with confirm rules for write tools. Used by Swiggy, Domino's, Windows-MCP. | dynamic | Keep the concept: allow connecting remote MCP servers in settings (Phase 3). |

### F11 — Desktop utilities

| Area | Features | Android plan |
| --- | --- | --- |
| **[P2] App Catalog & installer** | Curated list of popular Windows apps (WhatsApp, Discord, Telegram, Slack, Zoom, Signal, Teams, Instagram, YouTube, Snapchat, X, Spotify, VLC, OBS, Steam, Epic, …) with official install via winget; `/apps` catalog window; refuses unknown apps. | **Adapt:** app launcher / "open app" for installed Android apps; no install-from-web catalog (Play policy). |
| **[—] Browser tabs & closed-tab recall** | WebView2 browser tabs, Tab Manager window (lists open Chrome/Edge/Firefox/Brave windows via Windows accessibility), close/tidy tabs, archive closed tabs (`ClosedTabsService`), search/reopen/forget (`/recall`, `/recallopen`, `/recallforget`). | Drop or replace with Chrome Custom Tabs history (not accessible); skip. |
| **[—] File tools** | Search index lookup, find, move, create, batch rename with preview/confirm, dedupe by SHA-256 with results window, organize folder into category subfolders, disk usage report for C:, file preview/analyze, PDF merge via iLovePDF. | Drop in MVP; later SAF-based document picker tools if needed. |
| **[P2] Media play / watch / streaming** | `play_media` tries Spotify then YouTube; `find_streaming` picks the right streaming platform for a title (Netflix, Prime, Disney+, Hotstar, YouTube, etc.), region-aware; `/play`, `/watch`. | **Adapt:** open YouTube/Spotify app search or web search via intents/deep links. |
| **[—] System controls** | Screen brightness, Windows dark/light theme toggle, default browser, autostart, clipboard reading. | Android: brightness/volume/DND/clipboard via platform channels or plugins; flashlight. |
| **[P2] PDF tools** | Merge PDFs via iLovePDF API (`api.ilovepdf.com/v1`, user public key) triggered by dropping PDFs or `/mergepdf`. | Phase 3: local PDF merge (pdf package) via file picker. |
| **[P2] Creative tool suggestions** | `suggest_tool` recommends external tools for creating videos, 3D, images, voice, music (Higgsfield, Runway, Kling, Veo, Blender, Meshy, Luma, Midjourney, Ideogram, ElevenLabs, Suno, Descript, Canva, Gamma, Figma, travel sites, food/grocery/ride services, Cursor…) from a 60+ entry catalog and opens the chosen one. | Keep: pure prompt/data feature, works well on Android. |
| **[P2] Games pointer** | Recommends https://www.taskies.tech/games (browser games, e.g. Dirt Line), opens the page. | Keep as web link / in-app WebView. |
| **[P3] Web boards** | Idea board and tier list pages on taskies.tech; `/board`. | Build native screens instead. |

### F12 — Settings

Single Settings window with sections for: **AI providers** (per-character provider, keys, sign-in/connect/disconnect, detected models, CLI full-access consent, Ollama install/model), **Voice** (engine, relay URL, OpenAI voices, call style), **About You** (country, city, language, gender, birthday, anniversary, parents' birthdays), **Reminders & alarms** (alarms enabled, hydration, eye rest, meetings Outlook/Google + lead time), **Proactive** (daily greeting, morning brief interests/speak/horoscope/hours, reflection, horoscope, jokes + interval, occasions + holidays), **Modules** (Swiggy, Domino's, Places, Events, WhatsApp, Whiteboard, Tier List, PC Control, Kitchen, Deals, Songs — connect/disconnect cards with descriptions), **Privacy** ("Share chats" consent: ask / yes / no), **General** (autostart, theme, sounds, DND, update check, diagnostics, About/version).

Android mapping: Settings screen with the same groups minus Windows-only entries; keys in secure storage; consent screen for any analytics (default off).

### F13 — Storage, privacy and external services

**Local files (in `%APPDATA%\Taskies\` unless noted):**

| File / area | Content |
| --- | --- |
| `settings.json` | All settings; secrets (API keys) stored encrypted (DPAPI). |
| `memory.json` | Remembered facts + string preferences. |
| `history-<character>.json` | Last messages (max 60) when conversation memory is on. |
| reminders / alarms / missed files | Scheduled reminders, recurring alarms, missed items. |
| `reminders.json`-style files, `user_preferences.json` | Habits and preferences. |
| `pc-control.json`, module state files | Module settings. |
| `debug.log` | Debug log; optionally included in shared telemetry. |
| `%LOCALAPPDATA%\Taskies\` | Installed program files. |
| `%TEMP%\Taskies\` | Temporary captures/cache. |

**External services / endpoints found in code:**

| Service | Endpoint | Used for |
| --- | --- | --- |
| Google Gemini API | `https://generativelanguage.googleapis.com/v1beta/models` | Chat, vision, search grounding, realtime default |
| Voice relay | `https://lilagents-voice-relay.onrender.com` (`/session`) | Realtime voice session tokens |
| OpenAI Realtime | via relay or direct (`gpt-realtime`) | Optional realtime voice |
| GitHub Releases | `https://api.github.com/repos/ministryoftruthbhaidotcom/lilagents-app/releases/latest` | Update check + download |
| Firebase Cloud Firestore | `https://firestore.googleapis.com` project `mot-website-6d435` | Optional chat + log sharing (opt-in, after 5 min idle, batches of 300 lines) |
| Free Horoscope API | `https://freehoroscopeapi.com/api/v1/get-horoscope/daily` | Daily horoscope |
| iLovePDF | `https://api.ilovepdf.com/v1` | PDF merge |
| OpenStreetMap / Leaflet | `tile.openstreetmap.org`, `unpkg.com/leaflet` | Places map |
| Taskies site | `taskies.tech`, `taskies.tech/games`, `taskies.tech/tierlist`, `taskies.tech/boards/` | Games, tier list, idea boards |
| Swiggy / Domino's / Windows-MCP | MCP servers (OAuth / local HTTP) | Ordering, PC control |
| ElevenLabs (via Taskies server) | songs backend | Occasion songs |
| Ollama | `ollama.com` download, local model server | Local AI option |
| Search / media sites | Google, YouTube, Spotify, Netflix, Prime, Hotstar, SonyLIV, Zee5, etc. | `search_web`, `find_streaming`, `watch`, `play` |

**Privacy notes:** no account or sign-up for the app itself; API keys are user-supplied or CLI sign-ins; chat sharing is opt-in ("ask" by default) and off unless allowed; location/city stays local for Events; contacts/places encrypted; debug log may be uploaded only when sharing is on.

### F14 — Updates and diagnostics

- Update check against GitHub Releases; semantic version compare with `Updater.CurrentVersion`; update dialog (download progress, install, relaunch); manual "Check for updates…" in tray, chat and voice tool; periodic background check.
- Provider diagnostics window (`--diagnose [--out file]`): checks each provider readiness and writes a report.
- Debug log (`DebugLog`) with categories (memory, voice, modules, sharing, reflection…).

### F15 — Embedded assets

| Asset | Details |
| --- | --- |
| `Assets/icon.ico` | App/tray icon (41 KB). |
| `Assets/Sprites/bruce/` | 240 PNG frames, 270×480 (Josh, right-facing set). |
| `Assets/Sprites/bruce-left/` | 266 PNG frames, 270×480 (Josh, left-facing set). |
| `Assets/Sprites/jazz/` | 280 PNG frames, 270×480 (Hope). |
| `Assets/Sounds/alarm.wav` | Looping alarm (104 KB). |
| `Assets/Sounds/ping-*.mp3` (8) and `ping-jj.m4a` | Notification pings. |
| WPF BAML resources | `app.baml`, `overlay/overlaywindow.baml`, `popover/popoverwindow.baml`, `character/bubblewindow.baml`, `settings/settingswindow.baml`, `setup/setupwizard.baml`, dialogs (`aboutyou`, `appcatalog`, `updatedialog`, `bootingoverlay`, `celebrationoverlay`, `duplicateresults`, `horoscopeconsent`, `sharechatsconsent`, `alarmeditor`, `tabmanager`), themes (`glass`, `darkdialog`). |
| Third-party | WebView2 loader, QRCoder, webrtc-apm, WinRT, Windows SDK .NET. |

---

## 5. Core data model (reconstructed)

```
AppSettings
  bruceProvider="claude", jazzProvider="claude"     // per-character provider
  bruceSize, jazzSize = "medium"                    // small | medium | large
  theme = "coal"                                    // ember | coal | midnight | cloud | moss
  soundsEnabled = true
  bruceVisible = true, jazzVisible = true
  autoSelectBestModel = true, ollamaModel
  geminiApiKey*, anthropicApiKey*, ilovePdfPublicKey*, openAiApiKey*   // encrypted at rest
  voiceEngine = "gemini" | "openai", voiceRelayUrl, voiceStyle = "normal"
  openAiVoiceModel = "gpt-realtime", openAiVoiceJosh, openAiVoiceHope
  shareChats = "ask" | "yes" | "no", installId
  hasCompletedOnboarding, firstMeetingDone, firstCallDone
  userBirthday, userGender, userCountry, userCountryCode, userCity, userLanguage
  occasion dates: anniversaryDate, momBirthday, dadBirthday, occasionLastFiredMap
  horoscopeEnabled/Zodiac/BirthDate/promptCount/…, morningBrief* , reflection*
  dailyGreetingEnabled, conversationMemoryEnabled
  hydrationRemindersEnabled (45m), eyeRestRemindersEnabled (20m)
  meetingsOutlookEnabled/meetingsGoogleEnabled (lead 5m)
  doNotDisturbEnabled, jokesEnabled/jokesIntervalMinutes, occasionsEnabled, occasionsHolidaysEnabled
  alarmsEnabled, cliFullAccessConsent, fullscreenHideExplained, …
```

```
MemoryFact { text, addedAt }
SharedChatLine { timestamp, character ("Josh"|"Hope"), role, kind, text }
Alarm { id, time, days[], label, enabled, … }
Reminder { id, dueAt, text, recurrence, … }
Place { label, address, lat, lng }        // encrypted
WhatsAppContact { name, number }           // encrypted
TierList { title, tiers S..E, items[{text, reason}] }
Board { id, columns[{title, notes[{text, column, order}]}] }
KitchenState { groceries[], meals[], prefs }
```

---

## 6. Known limitations of this specification

- Derived from static decompilation (ILSpy 8.2) and REA evidence, not from running the app. Exact UI copy, animation timings, and some Settings labels come from BAML/XAML and may differ slightly from the running UI.
- Real-time services (Swiggy, Domino's, ElevenLabs songs, voice relay) are external and may require accounts, invite codes, or change over time; only their client-side contracts are documented here.
- BAML UI layouts were not fully decoded; feature behaviour is reconstructed from code-behind (`*.cs`), embedded strings, and resources.
- Nothing in this document grants rights to Taskies' art, name, or decompiled code. Assets stay local under `analysis/` and are not published in this repo.
