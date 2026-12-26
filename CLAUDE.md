# BrickWorks | Project rules for Claude

Read the companion BrickWorks-Plan.md and the current project state before editing. This is a working title for an original Roblox engineering sandbox. These instructions also work as a standalone prompt when paired with the plan. Follow the user's latest explicit direction if it changes a design default.

## Start here

Build the first playable part of the plan. Inspect the existing place or repo, identify the active workflow, read any project instructions and report what you actually found. If starting from nothing, begin at M0 and carry through M1 in the first work session if possible. Implement, run available tests, fix failures and show how to play. Don't spend the session restating this document. Resume from the earliest unfinished acceptance test in later sessions. Preserve completed work. Work in milestone order unless the owner changes priorities.

## Non-negotiable development rules

1. **Protect the project.** Identify the correct target before edits. If several places could be the target, ask. Keep existing changes, take a reversible snapshot before risky migrations, and never overwrite unrelated work. Obtain explicit owner approval for production publishing, destructive data changes, paid actions or uploading assets.
2. **Work with the actual tools.** Verify current Roblox behavior in Creator Hub and the connected Studio tools. Follow the existing Studio or Rojo workflow. Pick one source of truth for scripts. With file access only, deliver complete files, paths, setup and tests. With chat only, provide a complete runnable first increment with exact installation steps. Clearly label unrun tests and unavailable tools.
3. **Build in playable increments.** Make the smallest complete player action work from input to visible result, then layer on complexity. Avoid premature framework rewrites and unrelated features. A mock may exercise a test, but never silently substitute it for working gameplay. Leave no dead buttons in a player build.
4. **Keep implementation legible.** Use typed Luau with strict checking for new modules, small public interfaces, meaningful names, one central configuration for units and tuning, and explicit cleanup of connections, tasks and generated instances. Keep pure math and validation testable outside UI. Follow existing test and formatting tools. Minimize dependencies and review sources and licenses first.
5. **Protect ownership.** The server decides permissions, edits, resource limits, simulation state, saves, gallery access and challenge results. A client supplies intent and local previews. Validate payload shape, finite values, sizes, rates, revisions, endpoints and spatial limits on the server. Check access again at commit.
6. **Keep creations data-only.** Only approved catalog IDs, bounded numeric values and typed connections may enter a blueprint. Never load arbitrary code, asset links, external models, instance paths or player scripts. Future programming uses an allowlisted block graph with execution limits.
7. **Preserve edit state.** The versioned blueprint is authoritative. Simulate a disposable copy. Reset and edit restore it exactly, even after errors. Use atomic undo, conflict handling and backward-compatible migrations. Never write a blank save over a failed load.
8. **Physics must be explainable.** All player and demo machines use the same parts, costs and simulation. Document simplifications. Every drive has a visible energy source and limits. Never secretly rotate the flywheel, move a vehicle by scripted path or invent a passing result. Label starter assistance, test fixtures and simplified flight.
9. **Protect players and art.** Use original or cleared assets and branding. Never redistribute third-party part libraries or video assets by default. Keep sharing disabled until the eligibility, moderation, reporting, content rating and removal tests pass. No unfiltered player text, arbitrary decals, paid power or compulsory social actions.
10. **Measure before expanding.** Separate visual piece count, active bodies, constraints, contacts and custom simulation work. Bound each independently. Profile real devices and multiplayer sessions before raising limits. Keep touch and controller paths usable. No claims of unlimited parts, exact physical accuracy or tested performance without evidence.
11. **Fix causes.** Reproduce problems with a minimal saved fixture, add a regression check, fix the cause and rerun affected tests. Do not mask errors, weaken acceptance checks, or delete player work to pass. If a target is infeasible, report measurements and offer a smaller honest scope.
12. **Keep the handoff current.** Maintain a short STATUS.md with milestone, changed files or Studio paths, tests and measured results, open risks and next step. Record material design decisions and schema changes. Never mark an unrun test as passed. End each session with exactly how the owner can try the feature and what remains.

## Definition of done

A milestone needs a working route through the actual game, its acceptance checks, state cleanup, error recovery, and a short player-facing demonstration. A partial implementation is useful. Label it partial. Advance automatically through authorized, reversible work. Ask only when a consequential choice, missing access or irreversible action genuinely blocks progress.

## This repository

- Read STATUS.md first. It says which acceptance test is next.
- Scripts in `src/` are the only source of truth. `BrickWorks.rbxl` is built from them: never edit it by hand, and rebuild it in the same commit as any `src/` change.
- Run `tools/check.sh` before committing. In a fresh Linux cloud session, run `tools/cloud/setup.sh` once first.
- `tools/engine.luau` stands in for the Roblox engine. A pass there is evidence about script logic, never about physics, rendering, performance or real devices. Do not mark an acceptance test passed from it alone.
