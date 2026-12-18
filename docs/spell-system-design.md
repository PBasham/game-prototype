# Spell System — Target Architecture

**Status:** Agreed architecture direction; exact interfaces and individual migration tasks require review  
**Date:** December 2, 2026  
**Repository:** PBasham/game-prototype  
**Suggested location:** `docs/spell-system-design.md`

This is a new target-design document, not a description of the currently implemented system. It consolidates the developer's decisions, Claude's revised Spell System Architecture Review, and subsequent architectural discussion with ChatGPT. It does not authorize code changes. The whole-game assessment and peer review are recorded in the architecture audit, roadmap and decisions log. On 2026-12-18 Patrick chose to resume a substantial refactor of the playable prototype. This document remains the starting point for the magic redesign; no new spell mechanics or implementation contracts are approved by that decision.

## 1. Design principles

- Architectural quality, maintainability, and the intended gameplay take priority over minimizing migration work. Keep sound existing systems; refactor weak boundaries where justified.
- Magic is the primary gameplay focus. Do not remove gameplay mechanics merely to simplify implementation.
- Adding ordinary variations and sensible combinations of implemented mechanics should primarily be data authoring; genuinely new mechanics may require code.
- Use Godot-native Resources and scenes, composition, shallow inheritance, explicit ownership, and typed contracts. Avoid a general-purpose spell graph or universal event framework.
- Multiplayer is a definite goal. Design shared gameplay execution and per-entity state accordingly; implement networking incrementally, and test a multiplayer slice early enough to expose invalid assumptions.
- The developer owns gameplay and architectural decisions. AI may review, explain, or implement explicitly assigned work; the developer wants hands-on involvement and understandable code.

## 2. Confirmed gameplay direction

### Spells are abilities, not physical items

A spell is learned and may be readied or assigned to an action-bar slot, but is not placed, dropped, or stored as a physical item. Tomes, scrolls and other items may reference spells. Separate the readied ability from held inventory items while keeping the intended action-bar experience.

Mining, Chopping, Shaping, Siphon Liquid and similar magical utilities remain spells. Siphon collects, transports and releases liquids. Physical tools are optional game content, not a replacement for magical gathering. Both a pickaxe and Mining may invoke the same gathering/terrain operations. The shared mechanic must not require a spell to pretend to be an item. Keep costs, animations and activation rules appropriate to the source action.

### Spell composition and weaving

Spells support multiple damage types, nested area effects, layered visuals, and multi-stage execution (e.g. projectile impact creates a persistent zone or secondary projectiles). A spell has one initial delivery; subsequent stages are explicitly authored effects that spawn additional deliveries, not casts of whole spells.

Weaving unlocks intentionally designed hybrid spells. Electrified Fireball, for example, combines fire and lightning damage, fire trails and sparks, explosion and static shock. It is a new definition with its own ID and Empower progression, not a recursive cast of Fireball and Spark or arbitrary player-generated spell graph.

Discovery mechanics are undecided: learning both component spells, mastery thresholds, recipes, notifications or experimentation are all possible. Do not implement a discovery policy yet.

### Empower and mastery

Keep three concepts separate:

| Concept | Ownership | Purpose |
| --- | --- | --- |
| Spell definition | Shared content | Base configuration |
| Empower | Character + spell ID | Independent numerical and mechanical upgrades |
| Magic mastery | Character + magic family ID | Perks that may apply across compatible spells |

A woven spell has independent Empower progression (confirmed). It may also benefit from applicable family mastery perks (confirmed direction). Example: Fire Mastery 4 and Lightning Mastery 2 can both contribute to Electrified Fireball. Exact mastery progression, bonus formulas, and eligibility remain open. A per-damage-type bonus is the recommended starting model for elemental damage perks, not a finalized gameplay rule. School/family affiliation and damage type are distinct axes; non-damage mastery perks may use different eligibility rules.

Mechanical Empower examples: splitting, lingering zones, life steal, piercing, homing and extra damage/status effects. Allow compatible upgrades and mutually exclusive branches via progression rules. Never mutate shared definitions. Do not require woven spells to inherit the component spells' individual Empower ranks.

## 3. Proposed architectural boundaries

| Concern | Responsibility |
| --- | --- |
| GameData / Registry | Stable content identity, loading and validation |
| AbilityData | Thin common ability definition; costs, activation, targeting, initial delivery and presentation |
| SpellData | Magical identity, learning/progression metadata; no ItemData inheritance |
| Caster | Per-entity execution orchestration, validation, costs, cooldowns, active activation |
| Activation | Instant, charged, channeled, toggle, ritual timing and cancellation |
| Targeting | Self, direction, entity or point; range and sight rules |
| Delivery | How an action reaches or affects the world; relevant parameters and effect lists |
| Effect | Reusable gameplay operation: damage, heal, status, area, spawn, etc. |
| Presentation | Scenes, particles, trails, sounds, appearance; never determines gameplay outcomes |
| Runtime nodes | Individual projectiles, zones, summons and other persistent executions |
| Shared domain services | Combat, gathering, liquids, world modification, inventory and progression |

Targeting can start with an enum and typed configuration; no class family without a real need. Activation deserves dedicated behavior/state where timing differs; introduce only necessary implementations. Delivery-specific lists such as `on_hit`, `on_expire`, `on_tick` and `on_death` are preferred over a universal lifecycle bus. Effects remain independent of the trigger that invoked them.

AbilityData is a proposed thin base suitable for enemy attacks or weapon skills, not a mandatory umbrella for everything a player can do. Exact interfaces and scene boundaries depend on the broader review.

## 4. Execution model

```text
Input or AI
  -> Cast request (ability ID, caster, aim/input intent)
  -> Authoritative Caster validates and resolves configuration
  -> Activation controls timing, payment and cancellation
  -> Initial delivery executes with cast context
  -> Runtime node or immediate effects
  -> Shared gameplay operations
  -> Results, state updates and presentation notifications
```

Separate cast-level identity and parameters from event-level execution results. A cast context carries caster/owner identity, resolved ability, origin and aim, and charge information. A per-hit or per-effect-batch result carries local outcomes. Do not repeatedly consume cumulative damage from an entire cast when calculating life steal. Child deliveries inherit attribution and resolved parameters intentionally, while receiving new origins and execution scopes.

Spawning an authored delivery does not re-run the Caster's normal learning, cost, cooldown or Empower pipeline. Validate resource graphs against cycles and unreasonable spawn counts/depth. Exact limits are implementation safeguards, not gameplay restrictions on weaving.

Charge is an activation concern, not a projectile-specific feature. Expose charge progress and let relevant mechanics use it for damage, radius, duration, speed or other supported properties. Avoid a universal multiplier that accidentally increases unrelated effects. Start with simple typed configuration; add flexibility when needed.

## 5. Combat and entity foundations

Recommended components to evaluate: Health, ManaPool, StatusController, Caster and a combat identity/team/ownership contract. Components own runtime state. Players, enemies and summons can share them where appropriate; not every entity needs mana or casting. Enemy AI supplies casting intent using reusable rules (range, priority, target count, health thresholds) and specialized logic only when needed.

Use one authoritative combat path for weapons, spells, traps and other attacks. A `Hit` contains source attribution and one or more typed damage packets. `HitResult` reports actual damage applied, ideally including per-type results, mitigation and death. Define whether absorbed shield damage or overkill qualifies for life steal; recommend actual HP lost by default. For area damage, scope results to that invocation and each target as appropriate. A vampiric effect must consume damage results once, not a cumulative cast total repeatedly.

Magic schools/families are distinct from damage types. Damage type drives resistances and vulnerabilities; schools/families may drive learning, equipment and mastery. A hybrid may deal several types in a single attack. Exact damage taxonomy and resistance ordering remain design decisions.

Status definitions may be shared intentionally; active status instances are per target, with explicit source attribution, timing and stacking policy. Support refresh, bounded stacking, strongest-wins and replacement as needed. Reactions can be implemented when a concrete mechanic calls for them. Friendly fire and PvP policy belong to combat rules, not hard-coded player/enemy identity.

## 6. Per-character resolved abilities

Shared `.tres` definitions are treated as immutable during gameplay. Resolve base definition + applicable mastery + equipment + individual Empower into a per-character configuration. Cache only if beneficial; invalidate on relevant changes and content reload. Each active cast should have an explicit snapshot/lifetime policy so a later upgrade or reload cannot unexpectedly mutate a projectile already in flight.

Prefer typed modifiers and stable semantic target identifiers over brittle property-path strings or array indexes. Claude's field-path modifier is a candidate to compare, not an accepted final design. Deep-copying a Godot Resource is a candidate implementation: verify nested/external resource sharing, preserve deliberately shared immutable references, and test isolation between two casters. Do not assume a shallow copy is sufficient. Define modifier ordering and conflict handling before implementation.

## 7. Content examples (conceptual, not code)

```text
Spark
  Activation: Instant
  Targeting: Direction
  Delivery: Projectile
    On hit: Damage(lightning)
  Presentation: spark core, impact, sound

Electrified Fireball
  Activation: Instant
  Targeting: Direction
  Delivery: Projectile
    On hit:
      Damage(fire + lightning)
      Area:
        Damage(fire)
        ApplyStatus(burning)
        ApplyStatus(static shock)
    On natural expiration: Area(Damage)
  Presentation: fire core + trail + sparks; explosion + electric burst
  Progression: independent Empower; applicable mastery perks

Meteor
  Activation: Charged
  Targeting: Ground point
  Delivery: Falling projectile
    On impact:
      Area(Damage, Burning)
      Spawn(Zone: duration, tick interval, Damage, Burning)

Mining
  Activation: Held / repeated as appropriate
  Targeting: Terrain / cursor
  Delivery: Gathering beam
    Shared gathering operation: terrain damage, hardness, drops
  Presentation: magical beam

Vampiric Fireball (Empower)
  Add effect at appropriate hit/effect scope:
    Restore caster health from actual eligible damage dealt
```

Define whether direct targets also take area damage, whether expiration occurs after impact, and how repeated or piercing hits work explicitly rather than leaving accidental defaults.

## 8. Developer experience and content validation

- Author spells as `.tres` files with typed sub-resources and reusable scene references. Prefer inline mechanic configuration unless deliberate sharing is beneficial (e.g. canonical status definitions).
- Retain the Registry where appropriate. Add typed lookup and explicit debug reload if the whole-game review supports it. Validate content references, modifier targets, nested spawn graphs and invalid configuration combinations.
- Initial hot reload target: edit, save, reload definitions, recast; running executions retain their snapshot. Verify resource caching and deep-copy behavior in Godot before committing to the reload implementation.
- Provide useful mechanic descriptions and debug tracing for a cast, hit results and modifier resolution. A custom editor is optional, not required initially.

## 9. Implementation sequence — provisional

Do not begin migration until the developer approves the specific implementation task. The two network proof gates and their order were approved on 2026-12-03; the roadmap controls sequencing. Failed casts must refund reagents; preserve the distinction from successful casts that miss. Proposed sequence:

1. Capture current behavior with automated tests; establish a known passing baseline and a refactoring branch.
2. Establish entity identity, ownership, shared combat contracts and results, with a small playable slice rather than a wholesale component rewrite.
3. Separate item/ability actions and extract shared gathering/world mutation operations at the point they are needed; do not make the legacy ItemData inheritance a permanent design constraint.
4. Establish per-entity Caster, activation, targeting and delivery contracts; migrate Spark with a reusable Damage effect.
5. Add area, status, spawn and zone mechanics; demonstrate Fireball, Frost Bolt and Meteor without spell-specific classes.
6. Add visual layering, per-character resolved configurations, numerical and structural modifiers, and one life-steal example.
7. Prove two casters with distinct upgrades and an enemy using the same ability. Run a new-ability network regression before mass migration. Both reviewers agree on a bounded pre-rework LAN spike with actual legacy Mining required and legacy Spark optional, approved on 2026-12-03; see roadmap and final peer response.
8. Migrate remaining spells incrementally, including gathering, toggles, summons and equipment-bound spells; retire old paths when no longer needed.
9. Add developer reload and diagnostics incrementally; defer weaving discovery and mastery formulas until gameplay decisions are made.

Acceptance: preserve intended behavior, two characters never share mutable progression state, actual damage is reported once, optional physical tools and spells use shared gathering operations, ordinary spell variants require data only, and authoritative execution is explicit. Run relevant existing and new tests for affected behavior; reserve broad regressions for agreed checkpoints. No test execution is claimed by this document.

## 10. Open decisions

- Weaving discovery/unlock conditions; mastery families, progression and bonus formulas.
- Exact damage types, mitigation order, status interactions, stacking and life-steal eligibility.
- PvP/friendly-fire defaults, enemy mana rules and multiplayer topology.
- Modifier target identifiers, snapshot/copy policy, data validation and reload implementation.
- Final ownership and boundaries of gathering, terrain/liquid simulation, item usage and action bars after the repository-wide assessment.
- Precise migration order remains open. Pre-refactor saves are explicitly not required to load; refuse unsupported formats without overwrite.

## 11. References and scope

- Claude: *Spell System Architecture Review*, revised December 2, 2026, supplied by the developer. Sections 1–11 and appendix informed the proposal.
- Developer decisions and subsequent ChatGPT discussion, December 2, 2026.
- Initial independent repository inspection: [architecture.md](https://github.com/PBasham/game-prototype/blob/main/docs/architecture.md), [registry.gd](https://github.com/PBasham/game-prototype/blob/main/src/core/registry.gd), [item_user.gd](https://github.com/PBasham/game-prototype/blob/main/src/items/item_user.gd), [player.gd](https://github.com/PBasham/game-prototype/blob/main/src/player/player.gd), [world.gd](https://github.com/PBasham/game-prototype/blob/main/src/world/world.gd), [content integrity tests](https://github.com/PBasham/game-prototype/blob/main/tests/unit/test_content_integrity.gd).

This document is deliberately separate from the existing architecture documentation, which describes the implementation as it evolves. The full repository audit, runtime verification, and final class signatures are not complete.

## Developer decisions and peer-review reconciliation (2026-12-03)

See [decisions](decisions.md#2026-12-03-architecture-review-answers), [Claude's peer review](architecture-peer-review.md), and [ChatGPT's response](architecture-review-response.md). Live water is Starbound-style Phase 112, still in VoxelLayer; experimental pixel water (107 to 110b) was dropped in Phase 111. Retain live water until the post-refactor redesign; only remove proven leftovers. Pre-refactor character/world saves need not load, but incompatible or corrupt files must never be silently overwritten. A failed cast refunds reagents (a valid cast that misses is not automatically a failure). Trusted friends/family co-op, Terraria-like trust: no competitive anti-cheat, exhaustive input/timing/rate validation or prediction requirement. Retain host ownership of shared world changes and ordinary ownership, cost, quantity and bounds checks for correctness. Portable characters and multiple selectable server-exclusive characters remain requirements. Both reviewers agreed on the two-proof sequence, approved by Patrick on 2026-12-03.


## Final peer-review reconciliation (2026-12-03)

See [developer decisions](decisions.md#2026-12-03-architecture-review-answers), [Claude follow-up](architecture-peer-review-followup.md) and [final ChatGPT response](architecture-review-response.md#7-final-reconciliation-after-claudes-follow-up-2026-12-03). Shared inventory transactions are host-owned for in-session conservation. Use a small SafeFile helper, paired staged saves and a shared commit token from the start; verify matched recovery with interruption tests, never automatically roll back ambiguous or independently advanced portable saves. Portable-character cross-machine crash duplication is explicitly accepted for v1. Fix reagent refunds, Blink failure reporting and ritual cancellation/payment cases. Character-specific spell modifications must never mutate shared definitions or other characters; prefer separately resolved configurations where practical. Multiplayer sleeping requires all players in bed; disable time skipping during Proof 1 only. Both reviewers agreed on the sequence and acceptance boundaries, approved by Patrick on 2026-12-03: baseline/safety, identity and two actors offline, generated-world LAN Proof 1 with actual legacy Mining (required), optional legacy Spark, shared combat and first new Spark, Proof 2 with remote casting and isolated modifiers, then broader migration and feature completion, water redesign last. Use local legacy ItemUser and narrow request forwarding/acknowledgment; no broad legacy spell rewrite. See [roadmap](refactoring-roadmap.md) for full pass/fail gates. This historical reconciliation records design, not implementation completion.
