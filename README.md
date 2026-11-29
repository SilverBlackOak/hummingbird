# Hummingbird and Fox Desktop Companions

A Windows desktop companion app with a hummingbird and a fox. It uses PowerShell, WPF, Windows Forms, and the .NET Framework compiler included with Windows.

## Build

Run this command from a Windows PowerShell prompt in the repository:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\build\Build.ps1
```

The build writes `release/DesktopCompanions.exe`. The release folder is ignored by Git. The executable packages the app files into one Windows application.

## Run regression checks

Build the app, then run:

```powershell
.\release\DesktopCompanions.exe -SwitchTest
.\release\DesktopCompanions.exe -InteractionTest
```

These checks create real desktop windows and test mouse capture. The switch check validates fox to hummingbird to fox switching. The interaction check exercises hummingbird interactions.

## Source layout

- `app/Start.ps1` loads shared services, chooser code, animal modules, and dispatch.
- `app/desktop` contains startup interop, screen setup, shared settings, and runtime services.
- `app/session` contains companion selection, settings updates, and switching.
- `app/bird` contains hummingbird behavior policy, runtime state, and interactions.
- `app/fox` contains fox behavior policy, art, movement, physics, dragging, and roar behavior.
- `app/ui` contains the chooser and shared presentation code.
- `app/assets` contains the images and sounds used by the app.
- `build` contains the standalone launcher and build script.
- `docs` records the v48 behavior contract, current validation results, and visual comparisons.

## Codex agent workflow

The primary Codex agent acts as the project orchestrator. Its scope and handoff rules are in `AGENTS.md`. The project-scoped `developer`, `styler`, and `verifier` agents are in `.codex/agents/`. Edit their role instructions in the `.md` files. The matching `.toml` files register the agents with Codex. Project settings enable sub-agents, allow up to three concurrent agents, and use Luna at medium reasoning effort by default.

Codex loads project-scoped settings when the repository is trusted. Start a new Codex session from this repository to load these agent definitions.

## Baseline and scope

The starting behavior reference is `DesktopCompanions_v48.exe`, SHA-256 `1A74E518CB257BF56D61B675E988ED9976CF57C00A06255BFF7C45D3B3B96A76`. The reference executable and historical recovery archives were removed from the original prototype folder during cleanup. The app source and assets in this repository are the working baseline. The release notes and test logs record source-to-release validation performed before cleanup.

The rebuild aims to preserve both animals, their behavior, movement patterns, and visual style. Changes to those features need explicit approval. Mixed-DPI display validation and persistent settings remain open work.
