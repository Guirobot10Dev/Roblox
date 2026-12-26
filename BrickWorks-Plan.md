# BrickWorks
## A Roblox engineering sandbox | Design and implementation plan · v1.0

**Owner's vision** — Start with a box of interlocking parts. Build whatever you can imagine, press Run and watch the machine behave. Browse another builder's helicopter, try it safely, take apart the gearbox and make your own version with credit back to them.

**Working title** — BrickWorks is a placeholder pending a name and rights check. This is an independent game with original art and terminology. It has no assumed brand affiliation. The end goal is a deep, continually expanding library spanning structural, mechanical, pneumatic, electrical and cosmetic pieces.

**Current state** — Planning handoff. No Roblox implementation or measurements are assumed. The owner previously experimented in Kinebrick with a 12-cylinder radial engine and a 127-piece upright engine. The latter averaged about 28 RPM with a motor in that simulator. Air-only trials stalled. Its reference dial was decorative. Those are design references, not Roblox results. Do not copy their file format or reproduce the assisted result by forcing a speed.

### Send this to Claude with this document

> Act as my lead Roblox gameplay engineer and game designer. Read this entire plan, including the project rules at the end, and inspect the actual project. Start implementing M0 and M1 now, or resume the earliest unfinished milestone if work already exists. Give me a playable builder with a real test, not another design pitch. Use the existing workflow, preserve my work and don't publish. If you have no Studio access, provide the complete first increment as files with exact installation and test steps. Record evidence and the next step in STATUS.md. Keep the full dream alive, especially air-powered machines, cars, helicopters and downloadable community builds.

**How to use this file** — One upload is enough for Claude chat. For Claude Code, put the plan and the companion CLAUDE.md at the project root, merging existing project rules carefully. The last section reproduces those rules for single-file transfers. All numbers below are initial design choices to test, not Roblox limits or owner commitments.

## 1 · What players actually do

The loop is **choose a part → snap → connect → run → diagnose → revise → save → share or remix**. A good session ends with a working invention or a clear idea about the next change. The strongest feature is being able to inspect *why* another player's machine works.

| Player | First win | Reason to return |
|---|---|---|
| New builder | Fit one missing wheel and roll a cart | Finish another short repair |
| Inventor | Build a new mechanism on an empty bench | Tune a design and compare results |
| Explorer | Drive a featured build without risking their own | Trace power through it and remix |
| Team | Two friends assemble different sections | Join the sections and run together |
| Competitor | Finish a course with a limited kit | Improve time or efficiency under equal rules |

### First five minutes of the eventual release

1. **0–30 seconds.** Open directly on a bright bench. A three-wheel cart is missing a fourth wheel. Offer **Fix the cart**, **Blank bench** and **My builds**. Returning players see Resume. The tutorial is optional.
2. **30–90 seconds.** Select the suggested wheel. Highlight the matching hub using an outline, connector icon and audible click. Allow a generous snap region and explicit touch confirmation. Run it down a short slope. One button restores the original arrangement.
3. **90–180 seconds.** Add a motor and a battery, connect the switch, run on level ground. Pulse a path from battery to wheel. Disconnect a cable and explain why it stops.
4. **180–300 seconds.** Save a first machine. Offer a gear challenge, free build or a curated engine to inspect. Eligible players can open the community workshop once its launch checks pass.

**Release cuts.** M0–M3 are an internal mechanical prototype. M4–M5 form a private alpha with reusable builds and a drivable vehicle. M6 is the signature pneumatic demo. M7 unlocks the eligible workshop beta. M8 brings aircraft, M9 live collaboration and M10 public release readiness. The public creative beta needs both usable building and safe reuse. A gallery filled with untestable props fails the vision.

## 2 · Workspace and controls

**Visual direction.** A compact industrial workbench with matte charcoal tool panels, warm white labels, an amber Run control, teal connector highlights and red striped conflict markers. Use original beveled parts with readable silhouettes, contrasting axle faces and distinct hose ends. Set the horizon low, use a soft shadow under the build and keep the background quiet. Keep blank space around the active work. A cinematic hangar can come later.

| Surface | Contents |
|---|---|
| Top bar | Project name, save state, undo, redo, Build / Run, help |
| Parts drawer | Search, category, favorites, recent, size and color variants with connector icons |
| Viewport | Orbit pivot, grid, ghost part, legal targets, axis arrows, distance and angle readouts |
| Inspector | Selection count, type, compatible connections, limits, reversible settings, locate problem |
| Bottom strip | Current tool, contextual controls, piece and simulation budgets, one actionable error |
| Run dashboard | Stop & edit, restart, drive controls, isolate system, RPM, pressure and fault list as applicable |
| Workshop | Paged cards, part count, complexity, creator, lineage, Test, Save copy, Report, Hide |

Use separate input contexts for menus, edit, driving and flight. Keep a single action layer for all devices. Respect reserved controls, text entry, camera handling and accessibility preferences. Support undo, device changes mid-session and cancellation without losing the selection. See [Roblox Input Action System](https://create.roblox.com/docs/input/input-action-system).

| Action | Mouse and keyboard | Touch | Controller |
|---|---|---|---|
| Select / place | Left click | Tap target, confirm ghost | Aim with reticle, A confirms |
| Orbit / zoom | Right drag / wheel | Two fingers orbit / pinch | Right stick / zoom buttons |
| Pan / focus | Middle drag / F | Two-finger pan / focus icon | Pan modifier / focus action |
| Rotate active part | R, Shift+R reverse, T cycles axis | Axis and rotate buttons | Bumpers turn, Y cycles axis |
| Cancel / delete | Escape if available or cancel tool / Delete | Cancel / trash | B / tool menu |
| Undo / redo | Ctrl+Z / Ctrl+Y | Always visible arrows | Tool menu |
| Run / return | Visible button or P | Persistent button | Run action in menu |
| Drive / steer | W,S / A,D | Pedals / steer pad | Triggers / left stick |

Preserve normal platform menu behavior. Ship only supported controls in the current UI. Never require hover, right-click or color alone. On a phone, make the drawer a retractable bottom sheet and show a small offset preview above the finger. Test safe areas, large text, narrow landscape, portrait, gamepad focus and input switching.

## 3 · Player-facing building rules

- Every piece has a real footprint and named sockets. Put the first piece on the bench or an approved fixture. Later pieces can connect or start a separate subassembly. A bench placement sets an edit pose. Only an explicit clamp fixes a machine during Run.
- Green check means legal, amber triangle means valid with a warning and red cross means blocked. Show the exact reason and a fix. For example, “Axle is already occupied. Choose the next free slot.” Never silently charge or consume parts.
- Support move, rotate, duplicate, delete, paint, select linked, box select, mirror compatible parts, hide/isolate, lock, group, save subassembly and explode view in stages. Grouping for editing never welds a moving joint.
- Reject solid interpenetration, illegal port pairs, double use, stretch beyond hose range, foreign plots, invalid parameters and budget overflow. Permit designed fits such as a shaft inside a bearing. Allow harmless disconnected parts with a warning.
- Moving an attached part previews the affected connections. Confirm detaching before breaking links. Deleting a piece atomically removes its incident links. Undo recreates their IDs, settings and connections in one transaction. Duplicate a selection with new IDs and only its internal links.
- A machine may be mechanically wrong. Allow an unpowered motor, a loose wheel or an open exhaust and explain the result. Block dangerous numerical states or impossible geometry before Run. Never spontaneously repair a player's design.
- Build mode is stationary. Run compiles a temporary machine. Stop & edit restores the exact blueprint, including when a machine crashes or leaves the test area. Restart uses the same initial conditions. Freeze-frame and slow motion are later features, subject to safe isolation.
- Players may use the full released mechanical kit in sandbox up to measured performance limits. Competition kits may have visible per-event restrictions. No item purchase should be necessary to reproduce a featured machine.

## 4 · Catalog and connection model

**Starter inventory.** M1 only needs a 1×1 brick, 1×2 brick, 2×4 brick, 2×4 plate and 1×4 beam with top and bottom connectors. All five must rotate, snap and survive undo. Generate the initial visuals from original primitive geometry. Expand using part families, not a bespoke script per size.

| Family | First usable variants | Later expansion |
|---|---|---|
| Structure | Bricks, plates, straight beams, frame, clamp | Wedges, arches, panels, fairings, trusses |
| Joints | Round pin, locking pin, axle, collar, bearing, hub | Universal joint, ball socket, turntable, clutch |
| Transmission | 8, 16 and 24 tooth spur gears, crank, flywheel | Rack, bevel, belt, chain, differential, selectable gearbox |
| Motion | Small motor, wheel, tire, steering knuckle, seat | Springs, dampers, tracks, winches, hydraulic actuators |
| Electrical | Battery, on/off switch, wire, throttle | Relays, generator, lights, sensors, block logic |
| Air | Supply, reservoir, hose, tee, valve, double-acting cylinder, gauge | Compressor, regulator, relief valve, rotary distributor |
| Flight | Propeller, main rotor, tail rotor, fin, light frame | Wing, control surfaces, variable pitch, instruments |
| Appearance | Safe palette, material choices, trim | Original themed bodywork and approved decorations |

**Catalog entry contract.** Stable type ID and version, family, localized label, preview geometry, origin and bounds, narrow collision proxies, mass and inertia assumptions, sockets with local frames and capacities, allowed settings with units and bounds, simulation handler, complexity costs, asset source and license. Never silently recycle a discontinued ID. Test every generated variant in a catalog fixture.

| Pair | Result in Run | Failure to explain |
|---|---|---|
| Stud ↔ receiver, keyed lock ↔ matching hole | Rigid join | Misaligned grid or occupied seat |
| Free pin ↔ pivot, shaft ↔ bearing | One rotational freedom on the shared axis | Offset or skewed axes |
| Keyed shaft ↔ geared hub or wheel | Locked to shaft | Wrong profile or no axial space |
| Slider ↔ guide | Travel limited to one axis | Stroke shorter than requested movement |
| Gear pitch circles | Calculated mesh, no weld | Nonmatching pitch, distance or axial overlap |
| Air ↔ air, terminal ↔ matching terminal | Typed network edge without structural support | Wrong domain, polarity or length |

**Catalog growth rule.** Include search synonyms, a thumbnail, attachment tests, collision tests, mass, budget and a working example before release. Generate tables of valid sizes and colors. Accept player part requests by family and missing use case. Prioritize a small set that unlocks new machines over hundreds of near-identical meshes. Keep a migration and visual fallback for old designs.

## 5 · Engineering blueprint

### Project structure

Adapt to the existing hierarchy. Keep services authoritative and views replaceable. These are responsibilities, not a requirement to create empty modules up front.

```text
ReplicatedStorage/BrickWorks
  Shared/      Types, Units, Catalog, Ports, SnapMath, Bounds, Graph, Codec, Budgets
  Network/     RequestEdit, EditResult, SyncBuild, RequestRun, RunState, ControlInput
  Visuals/     Approved lightweight previews and UI assets
ServerScriptService/BrickWorks
  Bootstrap, PlotService, BuildService, HistoryService, PermissionService
  Simulation/  Compiler, AssemblyBuilder, Drivetrain, Electrical, Air, Aero, Diagnostics
  Storage/     Repository, Migrations, Recovery, Workshop, Moderation
ServerStorage/BrickWorks
  Templates, ServerCatalog, Fixtures, Tests
StarterPlayer/StarterPlayerScripts/BrickWorks
  InputRouter, Camera, PlacementPreview, Selection, EditorUI, RunHUD, WorkshopUI
Workspace/BrickWorks
  AllocatedPlots, ActiveTestRigs
```

Replicate only permitted data. ServerStorage templates remain server-side. Private builds need actual isolation. A hidden panel or local transparency cannot make a model already replicated to another client private. Start private sessions in isolated test places or single-player servers. Make a separate design decision for authorized shared sessions before enabling them.

### Units, coordinates and snapping

- Use local plot coordinates and one explicit conversion module. Start with one connector pitch equal to one Roblox stud, a plate height of 1/3 pitch, three plates per brick and +Y up. Encode positions as integer ticks at 12 ticks per pitch. Use 24 indexed right-handed axis-aligned orientations with identity at index 0. No repeated angle rounding. Store hinge rest angles separately. Later angled subassemblies use their own parent frame and constrained joint angle.
- In the starter kit use a corner datum on the lower face and locate stud centers half a pitch in from cell edges. A top socket points outward along +Y and an underside socket along −Y. Twist around the normal in legal increments. Require a consistent secondary axis for keyed profiles.
- Raycast from camera to a permitted work surface, ignoring the ghost. Query a spatial hash of nearby ports. For each compatible pair compute the candidate pivot as target world frame × mating rotation including twist × inverse source local frame. Specify whether the target normal must face or align with the source in the pair table.
- Rank valid candidates by pointer distance, rotation effort, depth and stable ID. Keep the current match until a new one clearly wins. Let players cycle ambiguous targets. Preview every connector consumed by the proposed placement. Multiple overlapping studs can constitute one rigid connection between bodies while all seats remain occupied.
- Broad phase uses grid cells and oriented bounds. Refine possible collisions with simplified solids and allowed fit regions. Shared faces are legal. A hollow bearing needs a bore proxy to permit a real axle. Use the same math for server validation and previews. Only the server commits the final transform.

### Saved design example

A small example of **two stacked 1×1 bricks**. Here identity is 0, the upper brick starts one pitch higher, port suffixes name local cells and palette IDs are game-defined. Validate this as a fixture once the catalog exists.

```json
{
  "schema": 1,
  "catalog": 1,
  "buildId": "demo_stack",
  "revision": 2,
  "parts": [
    {"id":"p1","type":"brick_1x1","pos":[0,0,0],"rot":0,"color":3,"settings":{}},
    {"id":"p2","type":"brick_1x1","pos":[0,12,0],"rot":0,"color":6,"settings":{}}
  ],
  "links": [
    {"id":"l1","kind":"rigid","a":["p1","top_0_0"],"b":["p2","bottom_0_0"]}
  ],
  "fixtures": [],
  "controls": []
}
```

Persist only validated data. Give links their own IDs for undo, wires, hoses and future articulated links. Keep ownership, visibility, author attribution, permissions, approved editions and review status in trusted server records. Never take them from an uploaded blueprint. Sort stable IDs for canonical comparisons. Runtime world positions, velocities, heat and pressure are discarded unless a future separate snapshot format explicitly supports them.

### Edit protocol

1. **Intent.** A client requests a Place with request ID, build ID, expected revision, type, color, allowed settings, source socket, target part and socket, and twist. For a first bench placement use the bounded grid cell and orientation. Subsequent verbs include MoveSelection, Remove, Paint, Connect, Disconnect, Configure, Undo and Redo.
2. **Admission.** Derive actor from the connection. Validate type and count limits before traversing payloads. Validate permission, mode, rate, expected revision, catalog membership, numeric finiteness, occupancy, geometry and cost. Scope idempotency to actor, session, build and request ID. Reject a reused ID with different content.
3. **Commit.** Serialize edits per build. Recompute the transform, allocate stable IDs on the server, update graph and history atomically, increment revision once and return the canonical delta. Cache the outcome briefly for retries. No yielding or storage calls inside the edit transaction.
4. **Reconcile.** Clients remove the ghost and apply the accepted delta. Ignore duplicate acknowledgments. On a gap or stale revision, request a permitted snapshot or missing deltas, preserve the tool and show what changed. A denied operation has no side effects.
5. **Run.** Freeze a revision, compile in isolation, report specific errors, then enable physics. Ignore late control packets from previous runs. Server accepts normalized driver controls with a session token and sequence, never a requested velocity, transform or race result. Expire input to neutral on disconnect.

Start with a per-player burst budget and separate heavier-operation quotas for Run, save and workshop requests. Reject excessive nesting and oversized selections before expensive work. Use Roblox's [client–server security guidance](https://create.roblox.com/docs/scripting/security/client-server-boundary) and [network ownership guidance](https://create.roblox.com/docs/physics/network-ownership). Ownership of simulated bodies alone does not establish a trusted result.

## 6 · Making machines work

### Compile the graph

1. Validate finite geometry, links, power sources, budgets, permissions and disconnected groups. Find rigid connected components using union-find. Rebuild affected components after deletions.
2. Compile each rigid island into an [assembly](https://create.roblox.com/docs/physics/assemblies) with simplified colliders and correctly distributed mass. Keep decorative shells massless where appropriate. Avoid counting mass twice. A welded structure can still be expensive to render or collide.
3. Create attachments in matched local frames. Use [hinges](https://create.roblox.com/docs/physics/constraints/hinge) for shafts and [prismatic joints](https://create.roblox.com/docs/physics/constraints/prismatic) for piston travel. A cylinder needs separate barrel and rod bodies, limits and pivoting ends. Suppress only designed mate collisions. Diagnose duplicate constraints and joints whose ends are already the same rigid body.
4. Build typed graphs for shafts, electricity, hoses and control signals. A hose carries air and never welds two moving parts. Display the path when selected. Keep visible and mechanical states synchronized.
5. Use [mechanical constraints](https://create.roblox.com/docs/physics/mechanical-constraints) and [forces or torques](https://create.roblox.com/docs/physics/mover-constraints) for world motion. Integrate custom networks with bounded steps, initially 1/60 s, at most four catch-up steps per update. Sample actual travel and angular velocity. Apply outputs over the physics interval once. Record overload and pause a failing rig rather than accumulating runaway work.
6. Keep simulation controls and scoring authoritative. Evaluate the current supported authority options in the target place and profile latency. Use separate test areas, speed and extent guards, a hard stop, and cleanup when the owner leaves. Offscreen UI updates can slow down without changing the mechanical result.

### Power and gear rules

- For the first switch circuit, a battery, closed switch and valid return path enable the motor. Show available torque, load and RPM. Open the circuit and let inertia and friction determine coast-down. Bound current, stall torque and energy draw. Make an unlimited bench supply an explicit sandbox option, excluded from efficiency trials.
- Use pitch-circle math instead of colliding individual tooth meshes. For first spur gears choose module 1/4 pitch per tooth. Radius = module × teeth ÷ 2. An 8T and 24T pair have radii 1 and 3 pitches and require center distance 4 pitches. Require parallel axes, matching module, proper face overlap and a valid tooth phase.
- For an external mesh with the same axis convention, output speed = −input speed × input teeth ÷ output teeth. At 120 RPM on 8T, a free 24T turns at approximately −40 RPM. Output torque magnitude is bounded by the inverse ratio times efficiency. Gear stages cannot create energy.
- Begin with one gear pair on supported shafts. Prototype bounded contact torques from phase and speed error, scaled by the pitch radii, with damping and a slip threshold. Feed load back to the driver. Never apply two independent speed controllers that fight each other. Detect contradictory ratio loops and flag a jam. Test under braking, stall, reverse and removal of the input.
- Distinguish a free hub from a keyed one. Players should be able to reproduce a wheel that slides on without driving, inspect it and fix it with the correct coupling. Expand to clutches, gearboxes, suspension and differentials after this passes.

### Pneumatics and the engine benchmark

Model a simplified air network in consistent game units, clearly labeled as educational. Supply → reservoir → directional valve → cylinder A/B. Route the inactive chamber to exhaust. A tee branches flow. Each hose has bounded conductance. A gauge samples the actual connected node. Display disconnected, venting and pressurized states using icons plus colors.

Use absolute pressure internally. Start with a constant-temperature approximation, pressure proportional to air amount divided by volume. Derive each chamber volume from measured rod position plus nonzero clearance. Compute all flows from the same prior state. Limit total outgoing flow by available air and capacity, then commit equal transfers. Track supply and exhaust separately. A shut reservoir cannot refill itself. Handle zero volume, empty networks and pressure ceilings explicitly.

For a double-acting cylinder, net extension force = (cap pressure − ambient) × cap area − (rod pressure − ambient) × annular area − friction. Convert into configured game force units and apply equal and opposite axial forces to rod and barrel. Stop at stroke limits, account for losses and show pressure, extension, flow, crank angle and measured RPM. Do not prescribe piston position from a clock.

**Build this first engine with ordinary player tools.** Clamp a gray beam tower to a base. Add two shaft bearings, a crank with one-pitch throw, a connecting rod, a guided crosshead, a yellow cylinder with at least two pitches of usable travel and a large dark flywheel. Align the piston with the crank centerline and verify clearance by hand over a full revolution. Drive a two-position valve via a red eccentric link with adjustable phase. Add blue and red chamber hoses, a supply gauge and a separately switchable starter. Use a simple test stand before decorating the tower.

| Test | Pass condition |
|---|---|
| Hand rotation | Complete 360° without binding. Valve states reverse near the ends of stroke and each chamber vents in turn. |
| Assisted | With assistance visibly enabled, log at least 10 turns, valve transitions and changing chamber pressure. Gauge follows the node. |
| Air-only | Start away from dead center with one recorded starting impulse or briefly engage the starter. Physically disengage it and log zero starter work. Require 20 further turns and 30 seconds under a small known load, with stable final speed and positive net air work. |
| Negative control | Repeat with identical initial speed and supply isolated and vented. The machine loses energy and stops. A disconnected hose, reversed timing or seized shaft gives a meaningful different trace. |
| Follow-up | Repeat at several starting angles and loads. Record failures. A single cylinder can stick at dead center. Never promise universal self-start. |

Measure work from force × displacement and torque × angular displacement over each step. Compare energy gain to admitted air and starter work. If the flywheel only coasts, report that. Inspect leaks, valve phase, flywheel inertia, overconstraint, solver stability and friction before changing the design. Keep a working assisted demo labeled as such if air-only remains experimental. A later radial twelve uses twelve real cylinder modules spaced 30° apart, an engineered hub and valve timing derived from crank position. Prototype two opposed cylinders first, then three, six and twelve. Check interference, air draw and torque ripple at each scale.

### Vehicles, flight and programmable creations

**Car.** Frame, front steering pivots, four wheel bearings, rear drivetrain, driver control and brake. Start with a powered rear axle. Test on a slope, flat track and bump strip. Tune grip, steering return and center of mass. Removing the drivetrain must remove propulsion. Use a differential or independent drive later to reduce tire scrub.

**Helicopter.** Start on a tethered test stand. Main rotor thrust acts along the actual shaft at the hub. Approximate magnitude from air density, rotor area, squared tip speed and a calibrated pitch coefficient. Include rotor drag torque and an opposing body reaction without double counting motor reaction. Apply tail thrust at its lever arm. Collective controls lift, cyclic tilts the thrust vector and pedals adjust yaw. Hover requires thrust near weight. Test added mass, tail failure, off-center loads and power cut. Optional stabilization is a visible bounded controller that consumes available control authority. Free flight follows stable tether tests. Fixed-wing lift, drag and stall come later.

**Controls.** Support switches, seats, throttle levers, indicators, pressure sensors and RPM sensors first. Later add bounded logic blocks with typed input and output pins, fixed update rates, a node cap, per-step work budget and explicit delays in feedback loops. No text scripting or imported code. Demonstrate a pressure-controlled compressor and an automatic gearbox.


## 7 · Saves, downloads and the workshop

### Reliable private saves

- Start with a repository interface and an in-memory test double. Use server-side [DataStoreService](https://create.roblox.com/docs/cloud-services/data-stores) for persistence after local round-trip tests. Use a separate test experience and keys for Studio testing. Never experiment against production saves.
- Define a per-owner index, private build records and immutable publication editions. Include the owner's numeric user ID in user-scoped keys. Support retention, deletion requests and removal of identifying data in derivative metadata. Keep indexes repairable and bounded. Avoid one universal list that every player rewrites.
- Show **Unsaved**, **Saving**, **Saved** or **Retrying**. Start with a dirty autosave about every 60 seconds with jitter, explicit save, and best effort on leave and shutdown. Coalesce changes, check budgets and retry transient failures with bounded backoff. Never depend solely on shutdown.
- Serialize a compact canonical snapshot and bound encoded bytes before writing. Start with one bounded record per private build, including a prior recoverable revision if it fits. Use expected versions with UpdateAsync and a pure, non-yielding transform. Check the last persisted version separately from the live edit revision. A late save acknowledgment cannot clear newer edits.
- If two servers edit the same slot, reject the stale write, keep the local copy, and offer reload or save as a separate build. A failed read enters recovery mode. Do not initialize the slot as empty. Migrate copies one schema step at a time, validate the result and retain the last good revision. See [data store best practices](https://create.roblox.com/docs/cloud-services/data-stores/best-practices).
- If an old part disappears, preserve the original record and display a read-only placeholder with a replacement option. Disable running until the player resolves it. Never silently delete the part or its links.

### Share, test and remix

“Download” means **save an editable copy inside the game**. No external files or copied scripts are needed. Testing is temporary and should never cost a save slot.

1. Save privately. Choose **Publish edition**, an approved title template, category, control hints and a sharing mode. Preview exactly what others will receive. Display the consequences of allowing copies.
2. Choose **Test only** or **Allow remixes**. Test only suppresses copy and republication tools. It cannot guarantee that visible geometry is impossible to imitate. Allow remixes grants in-game copy and credited republication under the displayed terms. Both retain original ownership records.
3. Server validates ownership, player eligibility, catalog and schema, complexity, title, allowed usage and moderation status. Store a frozen candidate edition before indexing. Begin with manually reviewed, curated entries. Store pending, approved, hidden and removed states. Any new edition goes through review.
4. Browse Featured, New, Most tested, Saved and categories with explicit Next Page. Show an approved, simplified 3D preview, supported controls, total parts, estimated load, creator and parent. A page of cards must never start a page of live physics rigs.
5. On **Test**, recheck eligibility and visibility, preserve unsaved edits, validate the stored edition again, and compile it in an isolated bay. Show Restart and Return. Test permissions cannot edit the author's record.
6. On **Save copy**, check remix permission again. Create a fresh private build ID with its own owner and history. Keep server-written root ID, immediate parent edition and author credit. Make copying idempotent on retry. Updating a parent never silently rewrites a fork.
7. For unpublishing, hide new discovery, tests and copies, revoke stale links and remove cached cards. Explain up front how existing authorized copies are treated. Safety takedowns can quarantine affected descendants pending review. Honor required erasure and moderation even if a public credit must become “Former creator.”

Treat the published record as authoritative. Index updates can fail after a record commits. Retry idempotently and reconcile orphan records. Resolve each listing and direct share code through the same status, eligibility, block and access checks. Keep likes and favorites unique per user and edition, and deduplicate tests. Add follows, ranked discovery and creator dashboards after abuse review. Defer comments until safe communication handling exists.

### Roblox release gate

The current [Roblox content ratings guide](https://create.roblox.com/docs/production/promotion/content-ratings) distinguishes assembling predefined 3D assets from free-form drawing. It separately covers gameplay media sharing, explicitly including 3D models, and currently lists a 16+ audience for games offering media sharing. Treat the proposed public gallery as potentially within that rule even when the data is a parts list. Do not assume converting it to IDs or hiding one button removes experience-level restrictions.

Before enabling public sharing, the owner must check the actual design against the current questionnaire, intended audience, [PolicyService](https://create.roblox.com/docs/reference/engine/classes/PolicyService) and applicable Roblox guidance. Confirm the current availability and behavior of IsContentSharingAllowed in the target environment. Gate viewing, previewing, posting, testing and copying on the server. Missing or unsuccessful policy results disable affected features. Do not infer eligibility from user-entered ages. Test allowed, denied and unavailable states. If necessary, ship the private builder with developer-authored examples first and keep public sharing off. Decide explicitly whether the audience tradeoff is acceptable. Revisit the ratings after feature changes.

### Player rules to display in the workshop

1. **Build safely.** Keep creations and names appropriate for Roblox. No hateful, sexual, harassing or deliberately disturbing builds, including symbols made from parts.
2. **Respect creators.** Share work you made or are allowed to remix. Keep the original credit. Do not impersonate a creator or reupload another person's work as your own.
3. **Protect privacy.** Keep names, contact details, off-platform links and personal information out of builds and descriptions.
4. **Respect the bay.** Ask before editing a friend's build. Do not delete, trap, fling or disrupt other players or try to crash their game.
5. **Play fair.** No cheating, engagement farming, moderation evasion, misleading controls, spam or deliberate performance abuse.
6. **Report problems.** Use Report on a build or creator, then Hide if you want it gone immediately. Use Roblox reporting tools for platform violations.

Use the [Roblox Community Standards](https://about.roblox.com/community-standards) as the baseline. Initial titles can be curated combinations such as “Amber Rally Car 07.” If open titles arrive, bound edits, apply [server-side text filtering](https://create.roblox.com/docs/ui/text-filtering) for the correct audience and fail closed. Filtering text cannot detect inappropriate 3D shapes. Review the assembled model from several angles, including moving states, and retain version-specific reporting.

**Moderation operations.** Report by category and edition ID without requiring free text. Hide immediately for the reporter. Queue review with restricted staff permissions and an audit log. Support action on a specific edition, removal from discovery, temporary loss of publishing, appeal and restoration. Rate-limit reports. No automatic permanent bans from report counts alone. Include an emergency switch that disables gallery access without breaking private saves. Assign a real reviewer before opening submissions.

## 8 · Multiplayer, activities and economy

**Private by default.** Choose Solo, Invite to view, Invite to edit or Invite to drive. Friends are not automatically editors. Use platform-supported invitation and privacy checks. Start with an owner and one guest. Grant one driver per control seat. Editing and running never happen concurrently on the same revision.

| Capability | Owner | Editor | Driver | Viewer |
|---|---|---|---|---|
| Inspect permitted model | Yes | Yes | Yes | Yes |
| Edit geometry in Build | Yes | Yes | No | No |
| Start or end a shared run | Yes | If granted | If granted | No |
| Operate assigned controls | If assigned | If assigned | If assigned | No |
| Publish, overwrite owner slots, change access | Yes | No | No | No |

Use short selection leases with expiry, per-build sequencing and atomic graph transactions. If another player changes the selected area, refresh and explain the conflict. Undo only the actor's still-compatible operation. Revoke edit, drive and run permissions immediately on removal or departure. Recheck on every request. On owner departure save the latest committed private revision, end the session and release all leases. Later allow team projects only after defining ownership and consent.

**Activities.** Sandbox has unlimited inventory within the active complexity budget. Add a test track, incline, towing sled, obstacle course, flight hoops and stress bench. Give each challenge a frozen ruleset, permitted catalog, assembly budget, starting conditions, completion metric and versioned results. Examples include hauling a load up a hill, sustaining an air engine for 30 seconds, crossing a gap using 40 parts and hovering within a marked volume for ten seconds. Compare only like versions. Validate scores server-side. Keep destruction isolated and reversible.

**Progression.** Teach by repairing machines. Earn optional workshop badges, visual themes and showcase slots through challenges. Retain the full mechanical toolset for free play. Keep paid products out of the prototype. If desired later, offer transparent cosmetic themes or hangar decorations after policy review. No paid torque, speed, ranking, random packs or paid access to core connectors. Keep public browsing independent of spend.

**Measure success.** Track anonymous aggregate counts where permitted for first placement, first run, first moving machine, first save and successful return, gallery test, remix and repeat visit. Track errors by stage, device class and complexity band. Never collect raw user text or designs in analytics. If players give up before the first movement, fix snapping and feedback before adding another gear family.

## 9 · Performance and reliability

These are **starting experiments**, not guaranteed capacities. Tune from measurements on named devices and record changes. Each prototype decision should answer whether a realistic player machine can run smoothly.

| Dimension | Initial test target | When exceeded |
|---|---|---|
| Blueprint | 300 pieces, 600 links, 256 KiB serialized per current snapshot | Show remaining budget before commit, retain older larger builds read-only |
| Active rig | 32 dynamic rigid bodies, 48 mechanical joints, 64 air nodes | Identify the largest contributors and offer isolate or simplify |
| Spatial extent | 96 × 64 × 96 pitches per bay | Highlight offending geometry or return escaped test rig safely |
| Concurrency | One running rig per private session, then test 2 and 4 in shared trials | Queue runs or provision isolated bays |
| Frame time | p95 below 33.3 ms on a selected lower-end mobile device and 16.7 ms on the reference desktop | Profile rendering, contacts, scripts and UI separately |
| Response | Local preview within one rendered frame, small rig compile target below 1 s | Profile candidate search and compilation, show progress |
| Cleanup | 50 Run / Stop cycles, zero orphan rigs, tasks, event handlers or leases | Stop feature expansion and reproduce the leak |

Make an instance budget and a contact budget from the first profiling pass. A single welded sculpture and a network of many free wheels must have different cost estimates. Sleep inactive rigs, pool previews only where measured, simplify hidden decorations, cache port queries and avoid one update loop per brick. Never remove structural or collision information silently on weaker devices.

**Test matrix.** Empty plot, 300-piece static sculpture, many separate bodies, loaded gear train, pneumatic tower, full allowed rig and deliberately excessive request. Record device, resolution, build version, part and joint counts, server and client frame percentiles, memory, network traffic, compile time, cleanup and input latency. Warm up before 60-second captures. Repeat under simulated latency, packet loss, disconnect and rejoin. Use [MicroProfiler](https://create.roblox.com/docs/performance-optimization/microprofiler) and [Studio testing modes](https://create.roblox.com/docs/studio/testing-modes), followed by real phone and controller tests. Simulated screen sizes alone are insufficient.


## 10 · Delivery order and acceptance tests

Each milestone ends with a player demonstration and recorded evidence. These are dependency gates, not calendar promises. The scope is large. Finish a working route before horizontal expansion. M6 air-only research may continue separately after a transparent assisted demo, provided the actual result remains labeled. Never use an open research item to claim a completed air-only engine.

### M0 · Boot and protect the workspace

Inspect tools and project, identify the edit target, preserve existing work, establish the script hierarchy, create a private test bench, camera, plot ownership, unit definitions and test runner. No production services required.

- [ ] T01 — Launch twice. One client gets one empty plot and a usable camera. No duplicated UI, runtime errors or stray rigs remain.
- [ ] T02 — Load the catalog fixture, enumerate 24 unique proper rotations and verify four quarter-turns restore the original pose.

### M1 · A playable editor

Implement the five starter pieces, snap preview, rotation, select, place, delete, undo, redo, visible budget and exact failure feedback. Build a tower and bridge from the player UI. No external assets, power systems or remote saves needed.

- [ ] T03 — Place the two-brick example and a 20-piece bridge. Shared faces work. Overlap, occupied sockets and off-plot placement are refused with reasons.
- [ ] T04 — Delete a middle brick. Undo restores every link and ID. Redo removes it again. A new edit clears redo. Compare canonical graphs excluding revision counters.
- [ ] T05 — Repeat a request, submit a stale revision and try a foreign plot in a two-client test. Only the single legal edit commits. Touch and controller can place and cancel without a mouse.

### M2 · Moving assemblies

Add clamps, axle, bearings, pins, hubs, wheel, simulation compiler, Run, Restart, Stop & edit and error recovery. Use an inclined plane and gravity first.

- [ ] T06 — A wheeled cart rolls down a slope. A fixed wheel demonstrates the difference. Its shaft rotates relative to its frame and the chassis stays rigid.
- [ ] T07 — Run a loose build off the bench and reset it. Compare the design before and after. Repeat 50 times and inspect resources.

### M3 · Powered transmission

Add a battery, switch, motor, wires, 8T and 24T gears, load brake and a live speed inspector. Offer one repair puzzle with a missing wire.

- [ ] T08 — At steady light load, measure opposite directions and a 3:1 ratio within 5% over ten input turns. An invalid center distance gives no drive.
- [ ] T09 — Brake the output and observe the input load. Open the switch and observe coast-down. The disconnected machine never generates work.

### M4 · Save and recover

Implement private slots, save as, duplicate, delete with confirmation, autosave, recovery, schema migration and a developer-authored example drawer.

- [ ] T10 — Save a gear rig, leave, rejoin and reload. The same geometry, settings, connections and measured ratio return.
- [ ] T11 — Simulate a failed read, a throttled write, a stale server and a missing part. No good save is overwritten. Recovery is visible and retry is safe.

### M5 · The first drivable car

Build steering, driven wheels, seat input, brake and a track. The example must use the same public catalog as the player. Add a challenge with a start and finish.

- [ ] T12 — From a blank bench assemble a working vehicle, drive 50 pitches on level ground, steer around a marker, brake, reverse and reset.
- [ ] T13 — Remove the drive link and repeat. No propulsion remains. A spectator cannot steer or report a finish. Disconnecting the driver releases control.

### M6 · Air laboratory

Add the instrumented network, cylinder test bed, crank, flywheel and mechanically timed valve. Record traces for the engine tests in section 6.

- [ ] T14 — Verify a sealed network conserves air within recorded numerical tolerance. A vent loses pressure. A valve reversal swaps the pressurized chamber, force direction and gauge response.
- [ ] T15 — Complete the hand and assisted tests without binding. Record RPM, crank travel, valve phase, starter work and pressure.
- [ ] T16 — Run the disengaged starter and vented negative control tests. Mark the air-only goal passed only if the independent criteria in section 6 pass. Preserve the actual trace either way.

### M7 · Community workshop beta

Enable only after section 7's eligibility and audience decision. Implement approved publication, paging, isolated test, safe copy, attributed remix, reporting, hide, unpublish and removal. Start with a closed test audience.

- [ ] T17 — Account A publishes a remixable car. Eligible B tests, changes a private copy and publishes with parent credit. A's original remains byte-equivalent at the blueprint level.
- [ ] T18 — Test-only editions cannot be copied. Denied and unknown policy states cannot retrieve gallery content through browsing, cached cards, raw IDs or direct codes. Private builds still load.
- [ ] T19 — Report and hide an edition, quarantine it as staff and test stale links. Retry a publication after an index failure. No duplicated publication or blocked copy appears.

### M8 · Flight and advanced systems

Add tethered rotor bench, thrust and drag diagnostics, main rotor, tail rotor, cockpit controls and a free flight zone. Follow with wings, tracked vehicles, advanced air systems and bounded logic.

- [ ] T20 — Hover ten seconds in the target volume. Adding payload increases required thrust. Losing the tail rotor changes yaw. Cutting power causes descent after stored energy dissipates.
- [ ] T21 — Validate a pressure controller with a delayed feedback loop. Disallow unbounded cycles and over-budget circuits. Confirm one bad controller does not stop another machine.

### M9 · Collaboration and competitive modes

Implement invitations, roles, leases, conflict reconciliation, shared testing, private races, constrained kits and authorized results.

- [ ] T22 — Two editors target the same connector under latency. Exactly one wins, both views converge and actor-specific undo preserves unrelated work.
- [ ] T23 — Revoke a driver during a run, remove an editor and disconnect the owner. Inputs stop, late edits fail, leases expire and the committed owner revision is recoverable.

### M10 · Release and expansion

Review real device profiles, accessibility, onboarding, rights, ratings, moderation staffing, rollback, migrations, incident response and analytics. Prepare starter machines, discovery art and clear control hints. Publish only with owner approval.

- [ ] T24 — Run the performance matrix on named devices and a multiplayer server. Record percentile measurements, errors, memory and cleanup. Reduce caps if necessary and retest.
- [ ] T25 — A new tester completes the cart tutorial unaided, saves a creation and returns to it. An eligible tester tries an approved machine, remixes it and can report it.
- [ ] T26 — In staging disable the gallery, restore a previous compatible build and recover a migrated save. Verify private play survives the rollback. Document any irreversible schema boundary.

### Post-release priorities

1. **More machines.** Expand the catalog against real missing-use reports. Build a forklift, functioning crane, tracked excavator and a twelve-cylinder radial demonstrator using player parts.
2. **Better diagnostics.** Add a cross-section view, torque arrows, flow animation, power loss chart, fault replay and side-by-side runs of two saved revisions.
3. **Better reuse.** Share verified subassemblies such as gearboxes, suspension and pneumatic valves. Pin imported versions so upstream edits cannot break an existing vehicle.
4. **More reasons to build together.** Cooperative factory challenges, time trials, aircraft courses, team workshops and a moderated featured collection. Add advanced discovery and communication only after safety review.

## 11 · What Claude should hand back after the first session

- A runnable M0–M1 project or complete installation-ready files, with exact paths and a brief explanation of the existing workflow.
- Steps to place a 2×4 plate, rotate a 1×2 brick, snap it on top, attempt an overlap, undo and redo. Provide a real screenshot if available.
- Actual results for T01–T05, including skipped device or multiplayer checks. Record any errors and how to reproduce them. No invented measurements or artificial “pass” labels.
- A STATUS.md entry with date, milestone, changed files, current limitations, next test and the smallest next task. If the first editor is genuinely complete, continue with the cart in M2.

**Decisions reserved for the owner before launch.** Final title and visual identity, audience tradeoff for community publishing, rights to uploaded assets, production publishing and any monetization. These choices do not block the private prototype.

---

## 12 · Standing instructions for Claude

The following rules travel with this document. The optional CLAUDE.md contains the same instructions for use in a code repository.

## BrickWorks | Project rules for Claude

Read the companion BrickWorks-Plan.md and the current project state before editing. This is a working title for an original Roblox engineering sandbox. These instructions also work as a standalone prompt when paired with the plan. Follow the user's latest explicit direction if it changes a design default.

### Start here

Build the first playable part of the plan. Inspect the existing place or repo, identify the active workflow, read any project instructions and report what you actually found. If starting from nothing, begin at M0 and carry through M1 in the first work session if possible. Implement, run available tests, fix failures and show how to play. Don't spend the session restating this document. Resume from the earliest unfinished acceptance test in later sessions. Preserve completed work. Work in milestone order unless the owner changes priorities.

### Non-negotiable development rules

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

### Definition of done

A milestone needs a working route through the actual game, its acceptance checks, state cleanup, error recovery, and a short player-facing demonstration. A partial implementation is useful. Label it partial. Advance automatically through authorized, reversible work. Ask only when a consequential choice, missing access or irreversible action genuinely blocks progress.
