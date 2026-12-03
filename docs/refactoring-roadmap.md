# Architecture refactoring roadmap

Status: **Target architecture drafted; developer and Claude review pending**  
Last updated: 2026-12-03  
Audit baseline: [b1846a8](https://github.com/PBasham/game-prototype/tree/b1846a8e4681ced1406b4b52d425521b6e0212b4)

## Purpose and working agreements

Build a robust, maintainable, magic-first sandbox game with multiplayer in mind. Choose architecture based on intended gameplay, not convenience of the existing implementation. Preserve good systems; refactor weak boundaries as necessary. Avoid speculative abstractions. The developer owns design decisions and may implement changes personally or delegate them.

- `[x]` means the stated task is completed with evidence; `[ ]` means pending, in progress, or blocked (annotate when useful).
- A design decision is not an implemented feature. Audit completion does not imply runtime verification.
- Update this file when a milestone changes; link relevant commits, tests, and decision records.
- Keep the game playable at each migration checkpoint. No broad implementation begins until the target and dependencies have been reviewed.
- See [current architecture](architecture.md), [spell target design](spell-system-design.md), and [decision history](decisions.md).

## Goal 0 — Establish design direction and audit the game

### 0.1 — Gameplay and spell architecture
- [x] Confirm magic-first gameplay; gathering and liquid manipulation remain spells; optional physical tools may coexist.
- [x] Confirm authored hybrid spells, independent Empower progression and applicable shared mastery.
- [x] Agree on separate activation, delivery, effects and presentation; multi-stage delivery spawning, shared combat results and per-caster resolved abilities.
- [x] Record provisional spell target architecture in [spell-system-design.md](spell-system-design.md).
- [ ] Resolve outstanding gameplay rules only when needed (mastery formulas, discovery, status stacking, friendly fire, charge and payment policies).

### 0.2 — Independent architecture audit
- [x] Map repository structure and inspect core architecture documentation.
- [x] Complete initial static review of session, player and enemy lifecycle, ownership, combat, abilities, stats and character state.
- [x] Complete initial static review of inventory, crafting, gathering and world orchestration.
- [x] Deep-review terrain edits, chunk streaming, simulation regions and collision. (static review; see [world audit](architecture-audit.md#part-3--world-systems)).
- [x] Deep-review liquids, voxel simulation, wiring, objects, plants and environment. (static review; see [world audit](architecture-audit.md#part-3--world-systems)).
- [x] Review world generation, rendering, lighting, native C++ extensions and thread boundaries. (static review; see [world audit](architecture-audit.md#part-3--world-systems)).
- [x] Review persistence, migrations, save failure recovery and character/world consistency (static review; see [audit Part 4](architecture-audit.md#part-4--persistence-and-save-architecture)).
- [x] Review UI, input, animation, audio and presentation boundaries (static review; see [audit Part 5](architecture-audit.md#part-5--ui-input-and-presentation)).
- [x] Review test coverage, CI, development tooling and performance evidence (static review and retrieved CI logs; see [audit Part 6](architecture-audit.md#part-6-testing-ci-tooling-and-performance)).
- [x] Consolidate findings with severity, source references, trade-offs and keep/refactor recommendations in [architecture audit](architecture-audit.md).
- [x] Draft cohesive [target architecture](target-architecture.md), including ownership, dependencies, multiplayer, persistence and proposed migration phases.
- [ ] Discuss findings with developer; obtain Claude's independent challenge (Claude's review: [architecture-peer-review.md](architecture-peer-review.md); reconciliation pending).
- [ ] Agree on target architecture and dependency-ordered roadmap; update design and decision docs.

**Next action:** Review peer response and agree on bounded pre-rework network spike versus later spell-first proof; finalize ordering. No implementation yet.

## Goal 1 — Establish a safe engineering baseline

- [ ] Create a dedicated refactoring branch when implementation begins.
- [x] Record observed CI baseline: [607/607 passed](https://github.com/PBasham/game-prototype/actions/runs/47046623550); [intermittent fish test failure](https://github.com/PBasham/game-prototype/actions/runs/47044337186) on a documentation-only commit.
- [ ] Re-run GUT, import and menu/forest smoke on implementation branch; investigate fish test timing/seed/isolation.
- [ ] Introduce isolated test fixtures and temporary save directories; preserve existing integration tests.
- [ ] Harden CI exit handling and diagnostics; retain test logs/reports, add export smoke and native build verification.
- [ ] Add regression tests for spell costs/refunds, ritual and charge timing, death, summons, gathering and inventory transfers.
- [ ] Verify world save replacement failure window; design/test recovery and backup behavior.
- [ ] Distinguish absent, corrupt, incompatible and inaccessible saves; prevent automatic overwrite on failed load.
- [ ] Propagate character/world save failures and block save-and-quit on failure unless user explicitly chooses to discard.
- [ ] Add corrupt/truncated payload, incompatible-version refusal and interrupted paired-save recovery tests.
- [x] Confirm compatibility policy: pre-refactor saves need not load; refuse incompatible files without overwrite. Preserve stable content IDs as appropriate.
- [ ] Establish incremental migration and review conventions.

## Goal 2 — Session and explicit ownership

- [ ] Agree on session/world/local presentation boundaries.
- [ ] Define stable character identity, runtime entity identity and peer identity.
- [ ] Introduce explicit actor/source/owner attribution and team rules.
- [ ] Move per-character Empower lookup and other mutable state out of global definition lookup.
- [ ] Scope summons, ward limits, command targets, death and cleanup by owner.
- [ ] Bind HUD and local controls to the correct participant, not an implicit world singleton player.
- [ ] Verify two characters can coexist with independent state in tests.

## Goal 3 — Shared entity and combat foundations

- [ ] Define typed Hit / HitResult, damage types and source attribution.
- [ ] Centralize damage, defense, shields, healing and death outcomes while preserving intentional differences.
- [ ] Extract reusable health, resource and status capabilities where justified.
- [ ] Define common stat/modifier vocabulary and calculation order; separate mastery from spell Empower.
- [ ] Ensure tooltips and gameplay use the same resolved values.
- [ ] Prove player/enemy/summon reuse through tests; keep presentation outside combat rules.

## Goal 4 — Gameplay intent and action transactions

- [ ] Separate local input and AI decisions from gameplay execution.
- [ ] Route local focus, text entry and button capture explicitly; keep offline pause separate from multiplayer menu behavior.
- [ ] Separate authoritative activation timing/origin from cosmetic animation, preserving synchronized visuals.
- [ ] Define authoritative action request and validation boundaries usable offline and online.
- [ ] Centralize casting costs, reservations/refunds, cooldowns and activation payment timing.
- [ ] Distinguish failed delivery from intentional misses; test reagent and mana outcomes.
- [ ] Establish actor-scoped targeting, action results and event notifications.

## Goal 5 — Ability and spell rework

- [ ] Implement thin ability/spell definitions, separate from items.
- [ ] Implement activation, targeting, delivery, effect and presentation contracts.
- [ ] Migrate Spark as first vertical slice; verify current behavior.
- [ ] Prove Fireball, area effects, multi-stage spawn, statuses and layered visuals.
- [ ] Implement per-caster resolved definitions and numeric/mechanical modifiers with stable targeting.
- [ ] Prove life steal using scoped actual damage results; test piercing and area effects.
- [ ] Prove independent Empower and applicable mastery on authored hybrid spells.
- [ ] Implement safe debug content reload and validation.
- [ ] Migrate remaining spells incrementally, including gathering and liquid utility spells.
- [ ] Remove obsolete spell-as-item paths and generation duplication only when replacements work.

## Goal 6 — Items, gathering, crafting and world interaction

- [ ] Establish independent action bar entries and inventory item semantics.
- [ ] Extract reusable gathering actions over existing terrain/plant/liquid operations.
- [ ] Move inventory, equipment, learning and crafting transactions behind gameplay APIs.
- [ ] Replace inappropriate CraftStock inheritance if validated by deeper review.
- [ ] Verify metadata, overflow, transfers, failures and supported post-refactor save integrity.
- [ ] Decompose ItemUser and HUD selectively; preserve gameplay and UI behavior.
- [ ] Move actual cursor-held items into actor-owned state or reservations; test save, death, disconnect and metadata conservation.
- [ ] Test failed station upgrades and move authoritative UI-driven transactions into gameplay APIs.

## Goal 7 — Multiplayer vertical slice

- [x] Confirm host option to allow external characters; multiple selectable characters per player in both portable and server-exclusive modes (design agreement only).
- [ ] Define trusted co-op authority boundaries and replication; no competitive anti-cheat. Basic correctness checks, client-owned movement candidate, host shared state.
- [ ] Implement character selection and storage policy for portable and server-exclusive characters; test rejection of external characters when disabled.
- [ ] Support two participants with independent input, movement, inventory and progression.
- [ ] Prove shared spellcasting, damage attribution and summon ownership.
- [ ] Prove terrain edits and interactions in separate active regions.
- [ ] Test disconnect, death, reconnect, invalid requests and conflicting mutations.
- [ ] Review performance and synchronization before expanding multiplayer scope.

## Goal 8 — Remaining architecture improvements

- [ ] Refine world/session orchestration based on audit findings.
- [ ] Separate simulation, loaded data, collision, rendering and replication regions where needed; prove two-region and wrap-seam behavior.
- [ ] Establish narrow liquid interaction API; fix confirmed Phase 112 transfer rounding and test quantity conservation. Defer final water simulation work to Goal 9.
- [ ] Verify wiring and furniture mutation failure behavior; define partial success policies.
- [ ] Move environment initialization and simulation eligibility away from view events.
- [ ] Define generator version/settings compatibility and verify required native extensions, packaging and headless operation.
- [ ] Harden persistence and migrations; verify recovery and consistency.
- [ ] Refine UI/presentation, testing, tooling and performance based on measured needs; scope presentation events by actor/session.
- [ ] Bound performance samples and define reproducible benchmark scenarios.
- [ ] Simplify content scaffolding, validate resource references and debug reloads, check generator writes.
- [ ] Separate developer command execution from UI; enforce debug and host permissions.
- [ ] Retire compatibility paths, update architecture docs and perform final regression review.

## Goal 9 — Future water redesign (deferred)

Developer direction: retain live Starbound-style water (Phase 112) until redesign. Experimental pixel water (107 to 110b) was dropped in Phase 111. Remove only proven leftovers; preserve unrelated voxel sand and necessary interim gameplay. No full native multiplayer water redesign now.

- [ ] After foundational refactoring, define desired water gameplay and multiplayer simulation constraints.
- [ ] Trace dependencies and remove only proven pixel-water leftovers; preserve live Phase 112 water and voxel sand until replacement.
- [ ] Evaluate alternative algorithms and representations with small prototypes and measured performance.
- [ ] Choose authoritative simulation, region/replication and liquid quantity contracts.
- [ ] Implement and test water redesign, including Siphon and other liquid interactions.

## Evidence and risks from the initial audit

- [Global empowered spell lookup](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/items/item_data.gd#L293-L345) and [character publication](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/items/character_data.gd#L135-L160).
- [World-wide summon limits and target](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world.gd#L938-L1038); [death cleanup](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world.gd#L696-L751).
- [Player damage](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/player/player.gd#L1327-L1376) and [enemy damage](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/combat/enemy.gd#L186-L241) have different paths.
- [Cast failure](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/items/item_user.gd#L1154-L1172) refunds mana and cooldown but not consumed reagents; developer confirmed reagent refund; fix and regression test.
- [World save replacement](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world_save.gd#L62-L88) deletes prior save before rename; test failure recovery.
- Preserve Registry, resource definitions, existing tests, chunk data/generation separation, and existing useful world mutation boundaries unless deeper evidence warrants change.

Implementation goals and ordering are provisional until Goal 0 is complete. Recommended revision: a bounded LAN spike after identity and before combat/spell refactor, followed by new Spark network regression before mass migration. Pending developer approval; see peer response. No gameplay code has been changed as part of this audit.

## Developer decisions and peer-review reconciliation (2026-12-03)

See [decisions](decisions.md#2026-12-03-architecture-review-answers), [Claude's peer review](architecture-peer-review.md), and [ChatGPT's response](architecture-review-response.md). Live water is Starbound-style Phase 112, still in VoxelLayer; experimental pixel water (107 to 110b) was dropped in Phase 111. Retain live water until the post-refactor redesign; only remove proven leftovers. Pre-refactor character/world saves need not load, but incompatible or corrupt files must never be silently overwritten. A failed cast refunds reagents (a valid cast that misses is not automatically a failure). Trusted friends/family co-op, Terraria-like trust: no competitive anti-cheat, exhaustive input/timing/rate validation or prediction requirement. Retain host ownership of shared world changes and ordinary ownership, cost, quantity and bounds checks for correctness. Portable characters and multiple selectable server-exclusive characters remain requirements. First network-test order is open; ChatGPT now recommends a bounded pre-spell-rework spike followed by a post-rework ability proof; developer approval pending.
