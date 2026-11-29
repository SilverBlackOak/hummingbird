# v48 baseline and rebuild contract

## Goal
Rebuild the desktop companion architecture while preserving v48 behavior, movement patterns, artwork and visual style. Keep the chooser for one hummingbird or one fox. Treat an observable difference as a regression until approved.

## Baseline
- Release: DesktopCompanions_v48.exe, 58,012,672 bytes.
- SHA-256: 1A74E518CB257BF56D61B675E988ED9976CF57C00A06255BFF7C45D3B3B96A76. Verified against the v48 release note.
- baseline/source is a snapshot of root scripts, C# files, launcher, JSON and assets. baseline/release contains the original executable and v48 evidence. The manifest records copied file hashes.
- The executable contains 131 payload files. Every embedded file matches the corresponding source snapshot by SHA-256. The original v48 packaging script was not found, so a reproducible build is not yet established.
- Historical documentation is not authoritative where it conflicts with v48 source or evidence.

## Current flow contract
- Startup chooser: animal, name, palette, size, mode and style. Confirm applies selections. Close or Escape cancels.
- One animal is active. Appearance can be changed during use. Switching animals uses the launcher restart and a JSON handoff in the current implementation.
- Both animals: click affection, drag, rest and wake, appearance and exit controls. The tray and context menu expose commands.
- Bird: flight, cursor curiosity, food and flowers, draggable objects, garden and bees, waterfalls and bathing, nesting and sleep, spiders and counterattack. Active and Not-disturb affect movement.
- Fox: idle, running, short hops, sleep, cursor visits, dragging with scruff animation, roar and note particles, then return to the default pose. Walking and tail chasing are absent from active v48 frames. Older README descriptions of those activities are historical.
- Preserve visual timing and priority rules as established by v48 tests and runtime comparison. Preserve all five colors, three sizes and two styles for each animal.

## Architecture migration
1. Prove source-to-release correspondence and document the build. Resolve or record any mismatch.
2. Record detailed states, commands and interruption priorities against source and runtime.
3. Create a working tree separate from the baseline. Separate startup and lifecycle, desktop services, companion controllers, rendering and assets, and tests.
4. Migrate in small slices. For each slice, compare existing and rebuilt behavior and preserve the old implementation until the slice passes.
5. Add persistent settings, improve switch recovery, verify mixed-DPI support and produce a repeatable package. Document user-visible changes separately.
6. Compare all approved flows and visuals against v48 before release.

## Acceptance and outstanding evidence
- Both companions and every approved flow pass their regression checks.
- Actual runtime comparison covers animation, behavior, menus and interruptions. Screenshots alone cannot verify motion.
- Verify single and multiple monitors, mixed scaling, display changes and window avoidance on available hardware. Record unavailable configurations.
- The original executable and snapshot remain unchanged. The build is reproducible and its output is clearly identified.
- No new orchestrator or sub-agent configuration is included in this baseline.

## Checks on this machine
- Fox source suite: exit 0. It passed native interaction, physics, animation, menu and appearance checks. See v48-fox-test.log.
- Bird source suite: exit 1 after many checks passed. The live butterfly drag check reported expected position 330,290 and actual position 330,289. Cause and repeatability are unknown. See v48-bird-test.log.
- These checks do not replace visual review or a packaged build test.


## Current rebuild and file audit
The new working application lives under `app`. The release can be built with the Windows PowerShell script under `build`. The launcher and build recipe are new. The reference executable remains the original v48 release. The build procedure does not promise byte-identical executable output.

The startup code now separates desktop initialization, selection and animal dispatch. Fox modules have one top-level definition per function name. The archived baseline retains the original override chain for comparison. Both companions still use shared PowerShell script state. The user-visible behavior target is v48. Cross-launch preference changes and hardware validation on mixed-DPI displays remain open.

The inventory recorded 684 files in the original folder. The cleanup archived 45 numbered executables and 112 earlier packaging or scratch files. All 157 archive entries passed SHA-256 verification against the inventory. All 527 retained files also passed a final hash check. Recover the retired numbered builds with the restore script described in the project README.

The rebuilt package passed the fox-to-bird-to-fox test, including both handoffs and the final normal exit. The protected baseline's focused drag rerun passed all seven live checks. The earlier butterfly failure remains in the historical test log. Its cause is unknown.

The render comparison includes seven identical PNGs covering the chooser, appearance, compact and pixel selections, fox scruff pose and return to idle. The sleep captures changed in the side regions containing animated sleep letters. The comparison does not cover every frame or physical monitor configuration.
