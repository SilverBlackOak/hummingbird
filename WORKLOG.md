# Work log

## 2026-11-29

- Moved fox autonomous activity selection into `app/fox/FoxBehaviorPolicy.ps1`. Kept the original selection bands, timing, cooldown handling, and random draw order. Added checks for all 100 roll values and invalid bounds. Preserved the chooser, art, and behavior output.
- Built the packaged app and ran the packaged fox-to-bird-to-fox switch check and hummingbird interaction check. All commands exited with code 0.
- Moved hummingbird autonomous schedule checks into `app/bird/BirdBehaviorPolicy.ps1`. Kept their order, eligibility conditions, timer resets, and random calls. Added an interaction test for the locked-state priority gate.
- Rebuilt the package and reran the PowerShell parse check, fox-to-bird-to-fox switch check, and hummingbird interaction check. All checks passed.
- Replaced the six loose selection globals with the shared `companionSettings` object. Migrated bird, fox, menu, appearance, handoff and regression-test readers and writers. The chooser and design stayed unchanged.
- The PowerShell parse check, packaged build, `-MenuTest`, `-InteractionTest`, and `-SwitchTest` passed. A repository search found no remaining legacy configuration globals.
- Removed module-level style and mode defaults so `Initialize-Desktop.ps1` is the only settings initializer. The full menu, interaction, and three-stage animal-switch checks passed again.
- Grouped eleven Bird state, movement, drag, timing, and food-count fields in `$script:birdRuntime`. Removed their Desktop initializers and migrated bird handlers and regression checks. Preserved the 15 ms tick, target update order, and mouse-capture sequence.
- The PowerShell parse check and packaged build passed. The full `-InteractionTest` (including runtime-state and locked-policy probes) and `-SwitchTest` passed.
- Grouped the shared random generator and Stopwatch under `desktopContext`. Kept the random creation and first draw order, plus the clock start point immediately before the chooser. Migrated bird, fox, and test references.
- The PowerShell parse check, packaged build, full `-InteractionTest`, and full `-SwitchTest` passed. Search found no remaining random or animation-clock globals.
- Added `Start-BirdRuntime` as the explicit Bird lifecycle entry point. Kept setup, callbacks, the 15 ms timer, blocking window lifetime, and cleanup in their original order.
- The PowerShell parse check, packaged build, `-MenuTest`, `-ItemDragTest`, full `-InteractionTest`, `-SwitchTest`, and `-SmokeTest` passed. Architect, Designer, Coder, and Manager reviews accepted the slice.
- In progress: centralizing Fox runtime fields in one state factory and removing field creation from layered initializers. Added a 63-field schema/default/type check and a deterministic check for the initializer's random draw order.
- The Fox suite and both animal-switch handoffs passed. `-MenuTest` and the resumed full Bird `-InteractionTest` passed. An earlier interaction run hit the intermittent butterfly drag assertion; the retry passed all seven live drags. Architect, Designer, Coder, and Manager reviews accepted the Fox state slice.
- Split Fox behavior command creation from action execution. Preserved the order of the weighted random roll, behavior choice, clock sample, conditional duration draws, and synchronous action dispatch.
- PowerShell parse, packaged build, `-FoxTest`, and `-SwitchTest` passed. New checks cover all 100 behavior rolls, command durations, random draw count, and roar cooldown boundaries. Architect, Designer, Coder, and Manager reviews accepted the slice.
- Grouped Fox roar frame caches, mouth anchors, note sprites, and active note particles under `foxRoarRuntime`. Kept module-scope cache lifetime, lazy sprite loading, particle order, and cleanup behavior.
- PowerShell parse, packaged build, `-FoxTest`, and `-SwitchTest` passed. Added checks for subsystem defaults and types, lazy note sprites, note clearing, and canvas cleanup. Architect, Designer, Coder, and Manager reviews accepted the slice.
- Grouped Fox carry frame caches, Retro cache, held image, and animation start time under `foxCarryRuntime`. Kept module-scope cache lifetime, lazy image reuse, 110 ms frame timing, and release cleanup.
- Moved Fox carry and roar runtime-default checks to the Fox test bootstrap so they run before runtime ticks can populate their caches. PowerShell parse, packaged build, `-FoxTest`, and `-SwitchTest` passed. Architect, Designer, Coder, and Manager reviews accepted the slice.
- Added project-level Codex orchestration instructions and custom `developer`, `styler`, and `verifier` agents. Set Luna at medium reasoning effort and a three-agent concurrency limit.
- Added README guidance for loading the project-scoped workflow in a trusted Codex session.
- Moved the detailed sub-agent instructions into editable Markdown files. Kept TOML files as Codex agent registrations.
- Reviewed the original prototype and selected v48 behavior as the reference.
- Confirmed the v48 executable payload matched the corresponding 131 source files and that its SHA-256 matched the release note.
- Reorganized the source into desktop, session, bird, fox, UI, asset, and test areas.
- Replaced overlapping fox function definitions with distinct implementation names. A static scan found no duplicate fox function names.
- Added a Windows launcher and build script.
- The packaged fox-to-hummingbird-to-fox switch check passed. The packaged hummingbird interaction suite passed, including seven live draggable item types, bee encounters, and garden growth.
- Checked seven visual captures. The chooser, settings views, fox held pose, and roar return matched the reference captures byte for byte. Sleep captures changed in the animated sleep-letter region.
- Organized the original prototype files by type. Moved historical fox versions under `HistoricalVersions` and categorized each version's artifacts.
- Removed loose old executables and temporary recovery archives from the original prototype folder.

- Grouped Fox support snapshots and the optional surface-test fixture under `foxWorldRuntime`. Preserved initialization resets, the difference between live surface discovery and an injected empty fixture, support ordering, and physics behavior. PowerShell parse, packaged build, `-FoxTest`, and `-SwitchTest` passed; searches found no remaining loose support globals. Architect, Designer, Coder, and Manager reviews accepted the slice.
- Moved Fox window discovery, support caching, and foot-height geometry into `app/fox/FoxWorld.ps1`. Kept display updates and movement rules in their existing files.
- PowerShell parse, packaged build, `-FoxTest`, and `-SwitchTest` passed. Architect, Designer, Coder, and Manager accepted this slice.

- Moved Fox display enumeration, screen bounds, and monitor-change handling into `app/fox/FoxWorld.ps1`. Kept coordinate calculations and resize behavior unchanged.
- PowerShell parse, packaged build, `-FoxTest`, and `-SwitchTest` passed. The four-role review accepted this slice.

## Open work

- Continue separating controller lifecycles and feature state from shared script scope; preserve fox actions and rendering during migration.
- Expand bird autonomous-policy tests to cover unlocked choices and cursor-coordinate conversion.
- Investigate the intermittent one-pixel butterfly drag assertion from an earlier baseline run. A later focused run passed.
- Validate mixed-DPI and multi-monitor behavior on physical displays.
- Decide and implement preference persistence.
- Make clean, reproducible build output and record its checksum.
