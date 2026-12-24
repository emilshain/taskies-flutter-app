# Reverse-engineering notes

How the Taskies Windows binary was analysed for [spec.md](../spec.md). All analysis was **static**; `ref/Taskies.exe` was never executed.

## Target

| Field | Value |
| --- | --- |
| File | `ref/Taskies.exe` (local only, not in git) |
| Size | 147,974,261 bytes |
| PE | PE32+ GUI, x86-64, 10 sections, Windows 6.0 subsystem |
| SHA-256 | `6f26fcc4971667dd31f4581429ac8e5ffe4f0832db9505bac1119d3371e77e62` |
| VersionInfo | ProductName/FileDescription/CompanyName `Taskies`; FileVersion `1.0.43.0`; ProductVersion `1.0.43+281d0d78020ffff3bd046bd8161848d1b7ae4a7d`; OriginalFilename `Taskies.dll` |
| Format | .NET single-file bundle (bundle version 6.0), self-contained .NET 8 (`net8.0`, `Microsoft.NETCore.App 8.0.25`, `Microsoft.WindowsDesktop.App 8.0.25`), WPF, x64 |

## Tools used

| Tool | Version | Purpose |
| --- | --- | --- |
| REA (`rea-agents`) | 7.2.0 | MCP server + CLI. `inspect-artifact` on the exe, `inspect-managed-artifact` / `inventory-managed-features` on `Taskies.dll`. |
| Freebuff skill installer (`skills` CLI) | latest via npx | Installed `morluto/rea` skill `reverse-engineer-anything` into `.agents/skills` (copy mode, agent `universal`). |
| sfextract (.NET tool) | 2.3.0 | Unpacked the single-file bundle into `analysis/extracted` (1261 files). |
| ILSpy `ilspycmd` (.NET tool) | 8.2.0.7535 | Decompiled `Taskies.dll` to C# (`analysis/decompiled`, 305 `.cs` files). Run with `DOTNET_ROLL_FORWARD=Major` on the installed .NET 8 runtime. |
| Python | 3.14 | Parsed `Taskies.deps.json`, the `AgentTools.DeclarationsJson` tool list, PNG headers. |
| git / GitHub CLI | 2.56.0 / 2.106.1 | Repo and pushes. |

REA setup details:

- `npm install -g rea-agents` (7.2.0).
- `npx skills add morluto/rea --skill reverse-engineer-anything -a universal --copy -y` → `.agents/skills/reverse-engineer-anything/SKILL.md` (+ `references/`), lock in `skills-lock.json`.
- `.agents/mcp.json` registers `rea mcp` as a local MCP server.
- `rea doctor` on this Windows machine: managed/artifact inspection is healthy (Node 24, host win32 x64); **Ghidra / IDA / JADX / Kuna are not configured**. They are needed only for native deep analysis (`rea analyze` on a native program) and were not required here.
- `rea analyze ref/Taskies.exe` returned `provider_unavailable` (no native provider configured); `rea inspect ref/Taskies.exe` likewise. `rea inspect-artifact ref/Taskies.exe` succeeded: root format `dotnet-bundle`, 1261 nodes, 1262 occurrences, 1261 edges, 0 integrity contradictions.
- `rea inspect-managed-artifact analysis/extracted/Taskies.dll` and `rea inventory-managed-features` succeeded (PE/CLI, x86_64, 15,694 metadata rows examined).

## Commands that reproduced the analysis

```bash
# Bundle extraction
sfextract ref/Taskies.exe -o analysis/extracted

# Decompilation (ILSpy 8.2 needs roll-forward to the installed .NET 8 runtime)
DOTNET_ROLL_FORWARD=Major ilspycmd -p -o analysis/decompiled analysis/extracted/Taskies.dll

# REA evidence
rea inspect-artifact ref/Taskies.exe            > analysis/rea-artifact.log
rea inspect-managed-artifact analysis/extracted/Taskies.dll > analysis/rea-managed-artifact.log
rea inventory-managed-features analysis/extracted/Taskies.dll > analysis/rea-managed-features.log

# Tool inventory extracted from AgentTools.DeclarationsJson
python analysis/parse_tools.py
```

## What was extracted

- **Bundle:** 1261 files (290 MB): `Taskies.dll` (3.0 MB IL), `Taskies.r2r.dll` (137 MB, ReadyToRun composite image with the app's precompiled code), framework DLLs, `Taskies.deps.json`, `Taskies.runtimeconfig.json`, `Assets/`, satellite resource folders.
- **Dependencies (non-framework):** `Microsoft.Web.WebView2 1.0.4191.47`, `QRCoder 1.8.0`, `System.Data.OleDb`, `System.Management`, `System.Drawing.Common`, `System.Security.Cryptography.ProtectedData`, `System.Text.Json 8.0.5`, `System.Configuration.ConfigurationManager`, `System.Diagnostics.*`, plus `webrtc-apm.dll` (WebRTC audio processing), `WinRT.Runtime.dll`, `Microsoft.Windows.SDK.NET.dll`.
- **Embedded app resources (BAML):** `app.baml`, `overlay/overlaywindow.baml`, `popover/popoverwindow.baml`, `character/bubblewindow.baml`, `settings/settingswindow.baml`, `setup/setupwizard.baml`, `windows/*.baml` (14 dialogs), `themes/glass.baml`, `themes/darkdialog.baml`. ILSpy output includes `.baml` files plus the matching `*.cs` code-behind.
- **Assets:** `Assets/icon.ico`; `Assets/Sprites/{bruce:240, bruce-left:266, jazz:280}` PNG frames, each 270×480; `Assets/Sounds/alarm.wav`, 8 `ping-*.mp3`, 1 `ping-jj.m4a`.
- **Decompiled source:** 305 C# files in 40+ namespaces (see `spec.md` section 3 for the architecture map).

## Verification of key claims

| Claim | Where verified |
| --- | --- |
| Single-file .NET 8 WPF bundle, entry point `Taskies.dll` | `grep`/`tail` bundle signature, `sfextract` output ("Entry point: Taskies.dll, Bundle version: 6.0"), `Taskies.runtimeconfig.json`, decompiled `Taskies.csproj` (`UseWPF=True`, `netcoreapp8.0`). |
| Two characters = Josh (`bruce`) and Hope (`jazz`) | `App.cs` tray menu, `WalkerCharacter.cs`, `SharedCapabilities.cs` personas. |
| 36 chat tools | `analysis/parse_tools.py` parses `AgentTools.DeclarationsJson` → 36 entries. |
| 39 realtime tools | `grep 'new RealtimeTool('` on `RealtimeTools.cs` → 39 names. |
| 11 modules | `ModuleHost.Registered()` array: Swiggy, Dominos, Places, Events, WhatsApp, Whiteboard, TierList, PcControl, Kitchen, Deals, Songs. |
| Voice relay URL + invite code | `AppFlavor.DefaultRelayUrl`, `WalkerCharacter.cs`, `PopoverWindow.cs`, `TaskWorker.cs`; no relay traffic was sent. |
| Telemetry is opt-in Firestore upload | `ChatSharing.cs` (`ShareChats == "yes"`, `installId`, 5 min idle, 300-line batches, `firestore.googleapis.com`). |
| Updater hits GitHub Releases | `Updater.cs` (`api.github.com/repos/ministryoftruthbhaidotcom/lilagents-app/releases/latest`). |
| 786 sprite frames | `ls Assets/Sprites/* | wc -l` → 240 + 266 + 280. |
| External endpoints | `grep -rhoE "https?://..."` on `analysis/decompiled` and `spec.md` section F13. |

## Limits and non-goals

- BAML/XAML visual layouts were not decoded with `rea inspect-baml`; UI details were reconstructed from code-behind, strings and resources.
- `Taskies.r2r.dll` (ReadyToRun) was not separately decompiled; the IL in `Taskies.dll` was sufficient for all features.
- No dynamic analysis: the exe was not run, no network calls were made on its behalf, no accounts were used.
- Third-party service internals (Swiggy/Domino's MCP servers, voice relay, ElevenLabs proxy, Firestore rules, freehoroscopeapi.com) were **not** probed; only the app's client-side usage is described.
- Work products under `ref/` and `analysis/` are excluded from git (see `.gitignore`) because they contain large binary copies and decompiled third-party code/art.

## Repo hygiene

- `ref/` and `analysis/` are ignored.
- Committed: `.agents/mcp.json`, `.agents/skills/reverse-engineer-anything/**`, `skills-lock.json`, `README.md`, `spec.md`, `docs/**`, `.gitignore`.
- GitHub repo: https://github.com/emilshain/taskies-flutter-app (public).
