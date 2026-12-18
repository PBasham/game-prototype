# Architecture refactoring roadmap

Status: **Approved on 2026-12-03; implementation paused for scope/workflow reconciliation on 2026-12-18**  
Last updated: 2026-12-18  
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
- [x] Obtain Claude's independent challenge and follow-up; reconcile substantive disagreements ([review](architecture-peer-review.md), [follow-up](architecture-peer-review-followup.md), [response](architecture-review-response.md)).
- [x] Record developer decisions (including shared transactions, paired recovery, accepted portable crash duplication, failed casts, spell isolation, all-player sleeping).
- [x] Both reviewers agree on two-proof sequence and acceptance boundaries (design agreement only).
- [x] Developer approves target architecture and dependency-ordered roadmap (2026-12-03, [decision](decisions.md#2026-12-03-architecture-approved-development-modes-and-code-style)).

**Next action:** confirm the new working conventions and decide how to retain the unfinished `phase-120-test-baseline` work. Review folder organization and A1 scope before further implementation. Existing milestones are dependency/checkpoint labels, not prescribed branch names or atomic commits; split work into focused tasks after approval.

## Resumption note (2026-12-18)

Return to the playable prototype rather than recreating it. Preserve the current movement feel and functioning systems while making meaningful architectural replacements where approved. The existing `phase-120-test-baseline` branch is seven commits ahead of main at the time of this note and includes unfinished test isolation, save-manager, scene and documentation changes. Do not merge or discard it without deciding which changes to retain. Its actual completion and local working state have not been verified.

Keep the two network gates and their acceptance criteria as the approved starting point. Confirm specific tasks and the folder layout before moving files. Distinguish moves, decomposition, refactors and replacements; keep each change small enough to understand and test. Notion is the design/task reference; this roadmap records technical dependencies and gates.

## Agreed implementation sequence (approved 2026-12-03)

- [ ] **A. Baseline and safety (Goal 1):** branch, baseline tests, safe load/save and joint token recovery, failed cast fixes, retained liquid rounding.
- [ ] **B. Identity and offline two actors (Goal 2):** explicit actor/owner/peer/character identity, local presentation binding, independent Empower/cooldowns/summons. No full legacy migration.
- [ ] **C. Network Proof 1 (early subset of Goals 4, 6, 7, 8):** meet gate below on a bounded LAN spike. Review results and retain clean reusable request forwarding; discard throwaway glue.
- [ ] **D. Shared combat and first new Spark (Goals 3, 4, 5 subset):** Hit/HitResult, attribution, minimal capabilities, new caster and independent spell resolution. Use Proof 1 findings.
- [ ] **E. Network Proof 2 (Goal 7 gate):** meet gate below before broad content migration.
- [ ] **F. Expand mechanics and migrate (Goals 3-6):** area, spawn, charge, status, mechanical Empower, mastery, gathering, inventory and UI; migrate incrementally.
- [ ] **G. Complete multiplayer and architecture (Goals 7-8):** character selection and admission, persistence, all-player sleep, environment, region and performance work.
- [ ] **H. Water redesign (Goal 9):** last, separate gameplay brief and experiments.

### Proof 1: generated-world LAN spike (approved gate; all tests pending)

Required:
- [ ] Host + client on LAN using Godot ENet/high-level multiplayer.
- [ ] Reject mismatched build/content/generator settings fingerprint clearly.
- [ ] Generate from same seed/settings; compare sample chunk hashes and synchronize edits made before join.
- [ ] Client-owned movement visible both ways; cross wrap seam with shortest-distance interpolation, no whole-world slide.
- [ ] Both stand, walk and mine in separated regions; host maintains collision without rendering remote region.
- [ ] Actual legacy Mining spell (block and wall) and block placement visible on both peers, including seam. Local ItemUser forwards requests; host applies terrain edits. No dev-command substitute. Placement uses acknowledged/reserved costs once, not synchronous fake success.
- [ ] One player mines a drop, other picks it up; host allows exactly one pickup, including simultaneous attempts; preserve count/metadata.
- [ ] Host-owned enemy visible to both and can hurt either player; one health owner, no double damage.
- [ ] Host-driven teleport and respawn reach client correctly; stale pre-move updates cannot undo relocation.
- [ ] Disconnect/rejoin restores position by stable character ID, using temporary test data.
- [ ] Mutating dev commands and prologue editor host-only; local menus do not pause shared simulation.
- [ ] Sleep-to-morning disabled during spike (final policy: all players in bed).
- [ ] Measure water/sand changed-state volume in fixed scenarios (sand pile collapse, draining pond); no requirement to complete online fluid simulation.
- [ ] Record results, known gaps, scope limitations and reusable code; review before proceeding.

Expected, not required: one legacy Spark projectile and a player hitting the enemy. If blocked, document why; no broad ItemUser rewrite. Excluded: other legacy spells, full crafting/chest UI, external character admission, character-selection polish, PvP, public-server security, water redesign, polished reconnect/save handoff. If a required gate demands unexpectedly broad work, stop and seek revised scope approval; do not silently mark passed.

### Proof 2: new ability network regression (approved gate; all tests pending)

Required:
- [ ] Repeat relevant Proof 1 regressions on same host/client route.
- [ ] Remote client (not just host) casts new Spark through new Caster, without host HUD, local mouse or legacy ItemUser determining execution.
- [ ] Two independently configured casters with different Empower on same spell produce expected distinct results; shared .tres and other caster remain unchanged.
- [ ] Independent costs/cooldowns; rejected/failed cast refunds under agreed policy, valid miss remains valid; no duplicate cost or damage.
- [ ] Host-owned enemy receives correct Hit/HitResult; client's kill credited to client; correct source/owner attribution and replicated outcomes/visuals.
- [ ] Test active-cast configuration isolation; record ownership/replication and regression results before mass migration.

As area, child deliveries and mechanical Empower arrive, add network regression cases before migrating affected content. Full multiplayer character admission and water are not prerequisites for this gate.

## Goal 1 — Establish a safe engineering baseline

Phase A milestones (historical approved sequence and original branch names; review scope and branch disposition before resuming):

| Milestone | Branch | Covers |
| --- | --- | --- |
| A1 Test baseline | `phase-120-test-baseline` | Baseline run, fish test flake, tests use a temporary save root, CI exit handling and forest smoke |
| A2 Safe loading | `phase-121-safe-loading` | Absent, corrupt, incompatible and inaccessible saves told apart; a failed load never leads to an overwrite; the menu shows unreadable saves |
| A3 Paired saves | `phase-122-paired-saves` | SafeFile, shared commit token, matched backup recovery, interruption tests, save failures reported, Save & Quit blocked on failure |
| A4 Failed casts | `phase-123-failed-casts` | Reagent refund, Blink no-room, ritual cancel and payment, regression tests |
| A5 Liquid transfers | `phase-124-liquid-transfers` | Phase 112 take/pour rounding, conservation tests both ways |

A4 and A5 do not depend on A2 or A3 and may be done in any order after A1.

- [x] Branch per milestone from main; `phase-120-test-baseline` created for A1 (2026-12-03).
- [x] Record observed CI baseline: [607/607 passed](https://github.com/PBasham/game-prototype/actions/runs/47046623550); [intermittent fish test failure](https://github.com/PBasham/game-prototype/actions/runs/47044337186) on a documentation-only commit.
- [x] Re-run GUT, import and menu/forest smoke locally at main 2026-12-03: import clean, 607/607 passed (522 s, 3 GUT float/int warnings), menu and forest smoke clean.
- [ ] Investigate fish test flake (CI run 47044337186: `test_fish_swim_in_water_and_stay_there`, "still in the water").
- [ ] Introduce isolated test fixtures and temporary save directories; preserve existing integration tests.
- [ ] Harden CI exit handling and diagnostics; retain test logs/reports and add a forest smoke check. Automated export and native verification are deferred; manually verify exports at major milestones and rebuild when native code changes.
- [ ] Fix failed-cast reagent refunds, Blink false-success, ritual cancellation/payment; add regression tests for costs, charge timing, death, summons, gathering and inventory transfers.
- [ ] Fix retained Phase 112 liquid transfer rounding and test both directions.
- [ ] Implement small SafeFile helper, shared joint-save token and matched backup recovery; inject failures at each staging/replacement step; preserve ambiguous and independently advanced saves.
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
- [x] Confirm trusted co-op, host shared inventory transactions and accepted portable cross-machine crash duplication (design only).
- [ ] Implement client-owned movement and host shared-state boundaries; basic correctness checks, no competitive anti-cheat.
- [x] Confirm all players must be in bed to sleep until morning (design only).
- [ ] Implement host-coordinated all-player sleeping after Proof 1; test one player cannot skip time alone and all players can skip once.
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

The 2026-12-03 sequence and proof gates were approved; individual revised tasks need approval before implementation. No implementation result is implied by a design decision.

## Developer decisions and peer-review reconciliation (2026-12-03)

See [decisions](decisions.md#2026-12-03-architecture-review-answers), [Claude's peer review](architecture-peer-review.md), and [ChatGPT's response](architecture-review-response.md). Live water is Starbound-style Phase 112, still in VoxelLayer; experimental pixel water (107 to 110b) was dropped in Phase 111. Retain live water until the post-refactor redesign; only remove proven leftovers. Pre-refactor character/world saves need not load, but incompatible or corrupt files must never be silently overwritten. A failed cast refunds reagents (a valid cast that misses is not automatically a failure). Trusted friends/family co-op, Terraria-like trust: no competitive anti-cheat, exhaustive input/timing/rate validation or prediction requirement. Retain host ownership of shared world changes and ordinary ownership, cost, quantity and bounds checks for correctness. Portable characters and multiple selectable server-exclusive characters remain requirements. Both reviewers agreed on the two-proof sequence, approved by Patrick on 2026-12-03.


## Final peer-review reconciliation (2026-12-03)

See [developer decisions](decisions.md#2026-12-03-architecture-review-answers), [Claude follow-up](architecture-peer-review-followup.md) and [final ChatGPT response](architecture-review-response.md#7-final-reconciliation-after-claudes-follow-up-2026-12-03). Shared inventory transactions are host-owned for in-session conservation. Use a small SafeFile helper, paired staged saves and a shared commit token from the start; verify matched recovery with interruption tests, never automatically roll back ambiguous or independently advanced portable saves. Portable-character cross-machine crash duplication is explicitly accepted for v1. Fix reagent refunds, Blink failure reporting and ritual cancellation/payment cases. Character-specific spell modifications must never mutate shared definitions or other characters; prefer separately resolved configurations where practical. Multiplayer sleeping requires all players in bed; disable time skipping during Proof 1 only. Both reviewers agreed on the sequence and acceptance boundaries, approved by Patrick on 2026-12-03: baseline/safety, identity and two actors offline, generated-world LAN Proof 1 with actual legacy Mining (required), optional legacy Spark, shared combat and first new Spark, Proof 2 with remote casting and isolated modifiers, then broader migration and feature completion, water redesign last. Use local legacy ItemUser and narrow request forwarding/acknowledgment; no broad legacy spell rewrite. See [roadmap](refactoring-roadmap.md) for full pass/fail gates. This historical reconciliation records design, not implementation completion.
