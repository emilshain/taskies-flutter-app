# Reference run notes — `ref/Taskies.exe`

Date: 24 December 2026. Ran the reference Windows app from `ref/` to check onboarding, characters and chat behaviour against `spec.md`. All install options in the wizard were turned **off** before pressing "start!" (no copy to a permanent folder, no desktop shortcut, no autostart). The app stored its settings under `%AppData%\Taskies` as usual. The process was closed with `taskkill` after the check.

## What was seen

### 1. Setup wizard (3 pages, 600×640)

1. **"welcome to Taskies"** — "your desktop AI companions", Josh (calm · practical) and Hope (energetic · warm), a feature list (scan disk, organize files, open apps, answer questions), a "you stay in control" privacy note (mentions that on special days a short song is made by Taskies' music service using first name and light interests, switchable in Settings → Modules).
2. **"pick AI providers"** — step 2 of 3, one provider per character ("you can change these anytime from the ⚡ button in chat"). Dropdown options: **gemini, claude, gemma, ollama, codex, copilot, opencode, openclaw**. On this machine Claude showed "✓ Claude is signed in and ready."
3. **"you're all set!"** — install location (`%LocalAppData%\Taskies`), with three checkboxes selected by default: install to a permanent location, create a desktop shortcut, launch at Windows sign-in. Tip: ask Josh "how full is my C drive?". Button: "start!".

### 2. About You dialog (required on first run)

- Title "👋 A little about you". Fields: **Country** (default India), **City (optional)**, **Language on calls** (default English), **Gender** (must be picked: Female / Male / Non-binary / Prefer not to say; the app shows "Please pick your gender ("prefer not to say" is fine)." if left empty).
- **Name is not in this dialog.** The app learns the name from the first-meeting chat replies (spec F01: up to 3 replies).

### 3. Characters on the taskbar

- Two characters stand on the taskbar: Josh (left side) and Hope (right side), animated sprites with name labels in the splash.
- A speech bubble appeared above Josh: "psst... only 11 GB left on C:" (proactive disk tip; desktop-only behaviour).

### 4. Boot splash

- Small window (520×380): "Taskies", spinner with "waking up Josh and Hope…", both sprites with names, progress bar, rotating tip: "tip: press Win+Alt+S to screenshot the active window for vision AI."

### 5. Chat popover (520×~380, opened by clicking a character)

- **Header:** `JOSH · claude` (character name + current provider). Buttons: square (stop/new), pin, Do Not Disturb, settings (gear), provider switch (⚡), mood/emoji, refresh (↺), close (× on hover).
- **First-meeting message** (Josh): "Hi, I'm Josh! Hope and I are Taskies: two little helpers who live on your taskbar. Just talk or type to us. We set alarms and reminders, find your files, look things up, order food, read your horoscope, and plenty more. Click either of us to chat, or start a call when you'd rather just talk. Before we start, what should we call you?"
- Above it, a tip line: "tip: press Win+Alt+S to screenshot any window and ask me about it". Older content has an action suggestion strip ("Find files & duplicates", "Batch rename files") and "Type /help for every command, or use the ⚡ button above to switch AI provider."
- **A live voice call started automatically** when the chat opened ("Connecting your live voice call…", then a system line "🎙️ You're live, just talk. Click the call button again to hang up."). While the call is active the bottom input is a voice bar (waveform, mic, phone/hang-up). Clicking the phone icon ended the call.
- Closing the call and the popover led to a one-time **telemetry opt-in dialog**, "Help improve Taskies?": asks to share chats, replies and debug logs with the Taskies team's private Firebase database (Mumbai), "Nothing is shared unless you allow it". Buttons: "Don't allow" / "Allow". **"Don't allow" was chosen**; nothing was sent.
- A one-time **"Daily horoscope?"** dialog also appears (birth date day/month/year, "Maybe later" / "Yes, show me"). Dismissed with "Maybe later".

## Comparison with the Android MVP

| Behaviour | Reference | Android MVP | Action |
| --- | --- | --- | --- |
| Welcome / provider / finish wizard | 3 pages with desktop install options | 6-step mobile onboarding (About You, companions, theme, key, permissions) | Adapted (no install folder/shortcut/autostart on Android) |
| About You | Country, city, language, gender (required pick); name learned in chat | Now: name, **country**, city, language, gender; first-meeting name capture from up to 3 short replies | Fixed (country added; name capture added) |
| Providers | 8 providers, one per character | Gemini only (BYO key), provider dropdown labelled "more later"; Codex subscription note | Accepted for MVP (documented) |
| Taskbar walkers | Walk on taskbar, drag, speech bubbles | Floating overlay, drag + edge snap, tap to chat, size setting | Adapted |
| First-meeting intro | As quoted above | Matches, with Android wording ("live on your screen", Android abilities) | OK |
| Chat UI | Markdown, streaming, thinking, provider in header, pin, DND, settings, refresh, `/help` | Markdown, streaming, "AI is thinking…", DND + copy + clear in header, slash chips, `/help`, `/clear`, refresh via clear | Added header DND, hint text "Ask anything… (/help for commands)", extra `/open`, `/cancelreminder`, `/cancelalarm` |
| Live voice call | Starts a realtime call; bottom bar becomes voice UI | Dictation only; call is Phase 2 | Documented as out of MVP |
| Telemetry opt-in | Asks to share chats + logs with Taskies team | None — local-only | Deliberate difference (privacy) |
| Horoscope prompt | One-time dialog + daily horoscope | Not built (Phase 2) | Documented |
| Missed reminders | Shown as bubbles at launch | "You missed" card on Home | Added |
| Fact "I live in X" | Updates About You city | `addFact` now updates city | Added |
| Jokes | Spec says 62; extracted library has 61 entries | 61 jokes shipped | Count corrected in docs |

Out of scope for the quick check: sending real chat messages (would consume the user's signed-in Claude/voice quota), and the tray icon menu.
