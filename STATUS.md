# Status

## 2026-12-26 · M0 and M1 built, waiting on Studio checks

The first editor is written and works in automated play. **Nobody has run it in Roblox Studio yet**, because no computer with Studio was connected to the session. No acceptance test is marked passed until that happens.

### Acceptance tests

| Test | Automated result | Still to do in Studio |
|---|---|---|
| T01 | One bench, one interface, centred camera, no rigs. Leaving frees the bench. | Press Play twice, watch Output for errors |
| T02 | 24 unique rotations, quarter turns restore every pose, all 5 parts valid in all 24 | Covered by the self-test line in Output |
| T03 | Example stack and 20-piece bridge build. Overlap, occupied and off-bench refused with reasons. | Build a bridge by hand |
| T04 | Middle brick delete, undo and redo restore exact ids and links. New edit clears redo. | Repeat by hand |
| T05 | Retry, stale revision and foreign build all refused correctly with two simulated clients. Touch-only and controller-only sessions place and cancel. | Two-client test, device emulator, then a real phone and controller |

Automated means 25 self-tests plus 14 scripted play sessions, run against the built `BrickWorks.rbxl` in a stand-in for the engine (`tools/engine.luau`). It runs the real scripts but has no rendering, physics, real input or network delay.

### Studio checks to run next

1. Follow "Play it in Studio" and "Try the editor" in README.md.
2. Test menu → 2 players, Start. Each window should show only its own build.
3. In one client's command bar, aim an edit at a build that is not yours. The other player's build must not change:
   ```lua
   game.ReplicatedStorage.BrickWorks.Network.RequestEdit:FireServer({requestId="x1", buildId="not-mine", revision=0, verb="Remove", args={parts={"p1"}}})
   ```
4. Device emulator, any phone: open Parts, pick one, tap the bench, press Place, press Cancel.

### Decisions made

- **Builds stay private by construction.** The server keeps each build as data and sends it only to its owner, whose client draws it. Other players see an empty bench.
- **One rule set.** The ghost and the server both use `Placement.evaluate`, so a green ghost and an accepted edit mean the same thing.
- **Rotation is sent as an index from 0 to 23** instead of a twist. The server still checks that connectors face each other.
- **One link per pair of touching parts**, named by its first stud. Occupied sockets are worked out from geometry and never saved.
- **No avatar, default camera, chat or player list.** They would cover or fight the workbench. Revisit chat before M9.
- **Input uses UserInputService** behind one action table. Moving to the Input Action System later touches only `InputRouter.luau`.
- **Two-finger drag orbits and three fingers pan.** The plan gave two-finger drag both jobs.
- **Escape is left to Roblox's menu**, so Q cancels.

### Limits and open risks

- Builds are lost on leaving. Saving is M4, and the interface says so.
- Run is absent until M2 rather than shown as a dead button.
- Each stud is its own part, so 300 large bricks means roughly 3,000 local parts. Frame rate is unmeasured. If phones struggle, merge stud geometry first.
- Snapping took 1.5 ms per aim update with 300 pieces on the cloud machine. That is not a device measurement.
- Lighting, fonts and panel layout were checked only in an approximate render.
- Bricks have plain edges. Bevels need original meshes, which need an owner-approved upload.

### Next

1. Run the Studio checks above and fix what they find.
2. Then M2, smallest first step: a Clamp, and a Run button that drops an unclamped build under gravity and restores it exactly on Stop.
