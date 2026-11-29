# Project agent instructions

## Project goal

Maintain the Windows desktop companion app with one hummingbird or one fox. Preserve the v48 behavior, movement patterns, artwork, and visual style unless the user approves a change. Read `docs/BASELINE-AND-CONTRACT.md` before changing behavior.

## Orchestrator role

The primary Codex agent is the orchestrator. It owns scope, architecture, task order, conflict resolution, and the final acceptance decision. It may use the `developer`, `styler`, and `verifier` agents defined in `.codex/agents/`.

Treat the roles as focused reviewers of the same goal and artifact. Do not ask agents to pursue separate, unapproved goals. Use a sub-agent only when it has a clear, bounded task that can improve the result.

## Work cycle

Before editing, write a compact goal contract:

```text
GOAL: One user-visible outcome.
IN SCOPE: The behavior and files that may change.
OUT OF SCOPE: Nearby work that must stay unchanged.
DONE WHEN: Observable acceptance criteria.
CONSTRAINTS: Behavior, visual, accessibility, performance, and process limits.
EVIDENCE: Checks or runtime observations needed to accept the work.
```

Then review the goal through four lenses:

- **Architect:** Define boundaries, data flow, lifecycle, risks, and failure cases.
- **Designer:** Define the intended experience, visual and interaction states, accessibility needs, and proof.
- **Developer:** Select the smallest coherent implementation slice and relevant files.
- **Manager:** Set acceptance criteria and decide `ACCEPT`, `REVISE`, or `DEFER` from evidence.

The primary agent covers the Architect and Manager roles. Delegate focused implementation to `developer`, visual review to `styler`, and independent checks to `verifier` when useful. Each agent must return findings against the same goal contract.

The editable role instructions live in `.codex/agents/developer.md`, `.codex/agents/styler.md`, and `.codex/agents/verifier.md`. The matching TOML files register those roles with Codex.

Work in small vertical slices. Before each edit, name the acceptance criterion that the edit advances. Run only the checks that the user requested or that the current task requires. Inspect the running desktop app when a requested change affects visible or interactive behavior and the task permits that check.

Do not start another slice until the current slice passes review. Fix all in-scope blockers and quality defects before acceptance. Record valid out-of-scope issues as deferred.

## Hummingbird and fox constraints

- Preserve both animals and their existing chooser flow.
- Treat `docs/BASELINE-AND-CONTRACT.md` as the behavior reference.
- Do not restore behavior that the v48 baseline removed.
- Keep baseline changes separate from implementation changes.
- Preserve unrelated user changes and files.
- Do not delete historical material or change release behavior unless the user approves it.

## Agent handoff format

Give each sub-agent:

1. The fixed goal contract.
2. Its role and allowed files or actions.
3. The relevant baseline and repository instructions.
4. The expected output and any required evidence.

Ask each agent to report concise findings, file and symbol references, checks run, and unresolved risks. The primary agent reconciles disagreements and owns the final decision.
