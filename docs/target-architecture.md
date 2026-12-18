# Target game architecture

Status: **Approved direction (2026-12-03); scope/workflow under renewed review (2026-12-18)**
Date: 2026-12-03
Baseline: [b1846a8](https://github.com/PBasham/game-prototype/tree/b1846a8e4681ced1406b4b52d425521b6e0212b4)

Read alongside [architecture audit](architecture-audit.md), [spell-system design](spell-system-design.md), [roadmap](refactoring-roadmap.md), [current architecture](architecture.md), and [collaboration rules](../CLAUDE.md). This document describes the intended destination, not the current implementation. The roadmap tracks work; decisions.md records approved choices. Individual implementation tasks still require approval.

## Resumption note (2026-12-18)

The playable prototype is the active base. Preserve the current player movement behavior while improving boundaries as necessary. Substantial replacements are in scope where approved, particularly magic, combat and entity responsibilities. The candidate source tree below is not an approved move plan; discuss exact folders, scene placement and class boundaries before implementation. Future articulated 2D character animation and dynamic clothing/creatures are exploratory, separate from current physics and movement.

## 1. Goals and confirmed requirements

- Magic-first sandbox. Spells are abilities, not physical inventory items. Mining, Chopping, Shaping and Siphon remain magical abilities; optional physical tools can coexist and invoke shared gathering operations.
- Data-authored spells combine activation, targeting, delivery, effects and visuals. Multi-stage deliveries, multi-type damage, area effects and mechanical Empower are supported. Weaving creates intentionally authored spells with independent Empower and applicable character-level mastery; discovery and formulas remain open.
- Multiplayer is definite. Trusted co-op, host ownership of shared state, client-owned movement and independent player state are architectural requirements.
- Hosts can enable or disable external characters. Players can create and select multiple characters in either mode. Portable character progression is distinct from server-exclusive progression and per-world character state.
- Live Starbound-style water (Phase 112) remains until a dedicated post-refactor redesign. Experimental pixel water (107 to 110b) was dropped in Phase 111; remove only proven leftovers, never the live water or unrelated voxel sand.
- Preserve sound existing systems, improve weak boundaries even if significant refactoring is required, keep gameplay playable and protect player data. The developer decides gameplay and implementation ownership.

## 2. Logical system boundaries

| Domain | Owns | Must not own |
| --- | --- | --- |
| Application | Settings, menus, session creation/teardown, shared content catalog | Active character combat or world simulation |
| GameSession | Session lifecycle, participants, authority, world and system wiring | All gameplay implementations |
| Entities | Runtime identity, capabilities, movement, controller binding | Global input, UI or unrelated entity state |
| Combat | Hit resolution, mitigation, damage/healing outcomes, combat policy | Rendering, input, inventory UI |
| Abilities | Activation, targeting, costs, cooldowns, deliveries/effects | Inventory storage or terrain algorithms |
| Character progression | Spellbook, mastery, Empower, unlock rules | Shared definition mutation |
| Items and inventory | Physical item definitions, item instances/stacks, transfers, equipment and carried state | Spell definitions or GUI ownership |
| Crafting and interactions | Validated resource transactions and interaction policy | Window drawing |
| World | Chunk data, terrain, world objects, environment and simulation scheduling | Local player singleton or UI |
| Networking | Peer mapping, command transport, replication, connection lifecycle | Duplicated gameplay validation |
| Persistence | Snapshots, schemas, migrations, commit/recovery and storage | Live gameplay rules |
| Presentation | HUD, cameras, rendering, animation, audio, local input routing | Authoritative state mutations |
| Dev tools | Commands, diagnostics, test fixtures, content scaffolds | Unrestricted access by remote debug clients |

Use Godot Nodes for scene lifecycle, physics and processing when appropriate; Resources for authored data; RefCounted or typed value objects for transient data and pure logic. Components may be children or owned objects depending on lifetime and processing needs. Avoid a universal ECS, service locator, dependency injection framework or event graph. An ordinary method call with explicit dependencies is preferred over infrastructure.

## 3. Dependencies and composition

Composition root: Game creates/ends GameSession. Session creates World, entity collection and scoped gameplay systems. The local presentation binds to a selected participant. Networking attaches to the same session; offline play invokes the same validated action APIs directly.

Allowed dependency direction (conceptual, not import graph):

```text
Application / composition root
    -> GameSession
        -> Entity collection + World
        -> Gameplay systems (combat, abilities, inventory, progression, gathering)
        -> Network adapter + persistence coordinator
    -> Local presentation (bind to local participant and read models)

Input / AI / remote requests -> validated gameplay APIs
Gameplay APIs -> owned state / reusable domain operations
Committed results -> presentation / replication / persistence snapshots
Content definitions and small shared value contracts -> available to relevant domains
```

Gameplay systems may call other domain APIs when a mechanic requires it (e.g. an ability calls combat or gathering), but no circular ownership or dependency on concrete HUD/camera/transport. Pass actor, context and narrow dependencies rather than making everything globally accessible through Game or World. Use direct signals for known observers; scoped domain events for cross-system notifications. Signals are not a substitute for a synchronous result when validation or a transaction needs an answer. Avoid premature abstract interfaces around every concrete class.

## 4. Identity and state ownership

| State | Authoritative owner | Persistence |
| --- | --- | --- |
| Content IDs and base definitions | Registry | Authored .tres |
| Player/account identity | Session admission/identity policy | Persistent identity mechanism TBD |
| Character ID and profile | Character record | Portable file or server storage |
| Peer ID | Network session | Connection only |
| Entity ID | Session entity collection | Runtime; persistent world objects use separate IDs if needed |
| Actor/team/owner attribution | Runtime entity or delivery context | As needed |
| Learned spells, mastery, Empower | Character progression | Character |
| Item stacks and carried stack | Inventory/interaction state | Character or world container |
| Equipment and action bar | Character state | Character |
| Health, mana, active statuses | Entity capabilities | Snapshot according to policy |
| Cooldowns, charge and active casts | Caster | Runtime unless policy specifies otherwise |
| Projectiles, zones, summons | Session/world runtime, explicit owner/source | Normally transient; define exceptions |
| Terrain and world objects | World data and domain systems | World |
| Positions, beds, exploration policy | Character-world record | World keyed by stable character identity |
| Hover, selected recipe, window position | Local presentation | Optional local settings |

IDs must not be names or network connection IDs. Keep persistent character ownership distinct from runtime entity identity and peer identity. Define ID collision/import handling; never infer ownership solely from client-supplied identifiers. Save snapshots are data transfer representations, not a second independent runtime authority. Migration must preserve stable content IDs or explicitly map them.

## 5. Entities and controls

Keep Player and Enemy meaningful scene roots; compose reusable health, mana, status, caster and stat capabilities where justified. Movement remains specialized where creature behavior differs. Summons use explicit summoner/owner and team; ward/summon limits and death cleanup are scoped by owner. Track source attribution independently from controller and owner (a summon can deal damage credited to its summoner under explicit rules).

Local input router determines focus, button capture and allowed actions; controller creates intent for a specific actor. AI produces equivalent gameplay intent where appropriate. Remote requests enter through network validation. Entity physics and authoritative action timing do not poll local keyboard or depend on camera or paper doll. Preserve single-player pause, but local multiplayer menus must not pause authoritative simulation unless an explicit host policy allows it.

## 6. Actions and combat

Use narrow typed requests/results appropriate to each domain; do not introduce one generic command bus. Resolve actor from trusted session context, check ownership, capabilities, range/target and applicable rules. Validate and reserve costs; commit at the defined activation milestone. Failed casts refund consumed reagents; distinguish failure from a valid miss. Define charge/channel/ritual payment and refund timing explicitly. A valid projectile that misses is not an execution failure. Continuous actions pay per defined interval; cancellation and interruption have explicit policies. Multi-step inventory/crafting/world changes validate all required inputs and either commit coherently or return explicit partial outcomes when intentionally supported. Notify observers after consistent state changes.

Combat accepts a Hit with source, target and typed damage packets. Resolve rules, defense/resistance, shields and health through shared operations. Return HitResult with actual HP loss, absorbed/blocked damage, per-type attribution and death outcome as needed. Preserve intentional differences between players, enemies and destructible targets. Define ordering, rounding, immunity, friendly fire, overkill and lifesteal rules before migration; recommend actual eligible HP loss for lifesteal. Status definitions are shared; instances own source, duration, stacks and policy. Effects consume scoped results once; never reapply cumulative cast damage on every hit.

Stat resolution combines base stats, equipment, statuses, survival and relevant mastery/Empower modifiers. Separate persistent actor stats from resolved ability configuration and target-time combat mitigation. Define stable stat keys and stacking order only as mechanics require. UI reads the same resolved values, labels conditional modifiers, and does not independently reproduce formulas.

## 7. Abilities and content

See [spell-system-design.md](spell-system-design.md) for detailed design. The following is the shared boundary:

```text
Caster -> resolve immutable definition for actor -> Activation
       -> Targeting -> one initial Delivery -> effects at relevant trigger
       -> Combat / Gathering / Status / other domain operations
       -> scoped results + presentation events
```

Targeting validation and aim sampling can occur at more than one activation stage; the diagram is not a strict single-pass order. Spawn effects create authored deliveries, not new fully costed casts. Charge/toggle/channel timing belongs to activation; charge scaling can affect relevant mechanics separately. Prefer explicit typed modifiers and stable semantic targets rather than array-index property paths. Validate resource graph cycles, bounds, content references and incompatible modifiers. Active execution snapshots do not change when another character upgrades or content reloads. Test Godot nested Resource copy semantics; share only intentionally immutable references. Keep spell definitions separate from ItemData, while scrolls/tomes may reference them. Action bar entries are typed item/ability references; they do not turn learned spells into physical inventory.

Registry remains the content catalog, with typed access and validation. Author .tres directly; scaffolding tools may create templates without overwriting edits. Debug reload validates candidate content before publishing it, retains last valid definition on error, invalidates dependent resolution caches and leaves active casts stable. No custom editor required initially.

## 8. Inventory, gathering and world

Inventory owns stack IDs, counts and metadata as a coherent unit; a typed stack is a candidate, not a mandate to replace compact arrays without measurement. All transfer paths preserve metadata and quantity. Carried cursor stack belongs to actor interaction state or a reservation with explicit save/death/disconnect behavior. CraftStock represents accessible stores and resources via composition; it should not pretend to be a single slot inventory. Crafting/learning/Empower/equipment/upgrade operations return results and own costs; UI only requests and displays.

Gathering accepts actor, target, strength and applicable area; terrain/plant/liquid operations own material rules, hardness, drops and actual changes. Physical tools and spells share these operations. Preserve existing terrain mutation methods as temporary adapters; separate trusted internal edits from actor-facing validation. Multi-tile objects, containers and wiring require coherent mutation and event timing.

WorldData, ChunkData, procedural generators, chunk revision checks and worker build pipeline are good foundations. Keep canonical wrapped coordinates for state; explicitly manage physical copies at the seam. Region policy distinguishes data residency, collision, active simulation, local rendering and replication interest. Start with a deduplicated union of participant rectangles for host data, collision and active simulation; rendering stays local. Separate additional residency/simulation/replication policies only if evidence warrants it. Avoid loading the whole world; test remote regions and overlap. Worker jobs operate on snapshots and reject stale results. Move plant/forage initialization and environment scheduling away from view events; choose catch-up policy deliberately. Retain native sand/lighting where useful and test interfaces.

Water: retain Phase 112 Starbound-style tile-level/pressure water in VoxelLayer as the interim implementation. Fix confirmed transfer rounding and expose a narrow liquid interaction contract. Old pixel water was dropped in Phase 111. Preserve sand separately. Defer algorithm redesign and full multi-region liquid simulation to Goal 9; measure existing water/sand replication separately, with explicit limitations in the spike.

## 9. Multiplayer

Recommended first topology: listen-server host with local player and remote client; dedicated server later if useful. Use Godot high-level multiplayer (ENet, RPCs, MultiplayerSpawner and MultiplayerSynchronizer where suitable) as the default, subject to spike evidence. No custom transport, competitive anti-cheat or prediction/reconciliation requirement for v1.

- Admission maps authenticated or otherwise established player identity to allowed character records. Host controls Allow external characters; multiple selectable characters are supported in either mode.
- Server-exclusive progression is stored on host/server, names are display only, records keyed by player/server/character identity. External character import is a different trust model; host can validate schema and plausibility but cannot guarantee a player never edited a local save.
- Trusted co-op: host owns shared terrain, world objects, enemies, drops and shared outcomes. Recommend client-owned movement for v1, with host handling spawn/teleport/death and sensible validity checks; exact boundary to prove in spike. Trust portable character data; retain basic ownership, bounds, cost and transaction consistency checks, not adversarial anti-cheat, rate limits or exhaustive timing validation. Host-coordinated shared inventory transfers are required for conservation, not competitive security.
- Start with Godot synchronizers for entity state and explicit modified-chunk transfer plus subsequent edits. Seed, dimensions, generator version/settings and content compatibility must match on join. Use a simple initial build/content fingerprint; reject incompatible peers. Measure before adding interest protocols, compression or custom delta machinery.
- Local HUD, camera, notifications and audio bind to the local actor. No global pause in a normal multiplayer menu. Mutating developer commands are host-only in multiplayer; ordinary trusted clients may use non-mutating diagnostics.
- Handle join/leave, reconnect, cleanup, disconnect during transaction, version/content compatibility and save handoff explicitly. Do not promise atomic durability across separate machines without a protocol.

First prove two actors offline. Approved sequence (2026-12-03): then a time-boxed pre-spell-rework LAN spike on a generated world, with movement, distant collision, mine/place, shared drop/pickup, one enemy, reconnect and actual legacy Mining required via local ItemUser and forwarded terrain requests, legacy Spark optional. Follow with a new-ability network regression after Spark. Do not migrate all ItemUser merely for a spike. See peer response for gates and exclusions.

## 10. Persistence

Preserve independent character and world saves, ID palettes and compressed modified chunks where useful. Pre-refactor saves do not need to load after the refactor; explicitly refuse incompatible versions and preserve originals. No one-time legacy conversion required. Validate schema and bounds for supported saves.

Start with a small SafeFile helper for checked writes, staged temp files, backup and recovery, and explicit save results before teardown. Stage both character/world files before replacing either, retain matched backups and test interrupted replacement; this is not atomic across files. Include a lightweight shared commit token and matching recovery protocol from the start; defer journal or complex layering. No promise of atomicity across machines. Keep generator settings compatibility for network join; decide exploration policy later.

## 11. Presentation and engineering

Keep existing visual style, HudWindow, UiSkin, useful individual windows, PaperDoll and audio pooling. Separate window presentation from gameplay transactions, bind to local actor and read models. Activation owns authoritative impact timing and origin; animation follows progress, visual sockets may align effects but must not silently change gameplay range. If pose-derived gameplay is required, use a deterministic simulation representation that works headlessly. Profile redraws before changing them.

Preserve GUT, existing integration regressions, DevCli, debug overlay and native build tooling. Add isolated fixtures, deterministic seeds, failure injection, multi-actor and two-peer tests. CI needs explicit exit propagation, retained logs, forest smoke, native build verification and Windows export smoke. Review existing intermittent fish test; latest observed baseline 607/607 passing, not independently rerun. Bound telemetry samples and benchmark representative workloads. Mutating developer commands are host-only in multiplayer; debug and public release exports have separate policies.

## 12. Candidate source organization

This is a logical destination, not a bulk file-move plan. Retain existing paths while migrating and update scenes/resources/docs when a move is justified.

```text
src/
  core/              application, settings, shared contracts, registry
  session/           lifecycle, participants, authority, entity identity
  entities/          shared capabilities; player/enemy/summon coordination
  combat/            hit resolution, damage, statuses, stats
  abilities/         caster, activation, targeting, deliveries, effects
  progression/       spellbook, mastery, Empower, learning
  items/             physical items, stacks, inventory, equipment
  crafting/          resource access and transactions
  world/             data, generation, regions, terrain, objects, environment
  networking/        transport, admission, replication
  persistence/       schemas, migrations, snapshots, storage
  presentation/      local input, HUD, animation, rendering, audio
  dev/               command handlers, diagnostics
data/                authored definitions and reusable mechanic resources
scenes/              Godot scenes and presentation/runtime prefabs
native/              native algorithms and build configuration
tests/               unit, integration, multiplayer, fixtures
tools/               authoring and development scripts
```

Avoid moving working files solely to match the tree. Prefer feature ownership, shallow folders and names that reflect responsibilities. Exact class boundaries are decided through first working slices.

## 13. Dependency-ordered migration proposal

This table is historical planning context; the approved roadmap controls sequencing and gates. Work in small coherent tasks, maintaining playability at integration checkpoints. Exact branch names and folder moves are pending the renewed workflow decision.

| Phase | Scope | Exit evidence |
| --- | --- | --- |
| A | Baseline and critical save safety | Import/GUT/menu+forest smoke on branch; known failures; corrupt load cannot overwrite, failed save cannot silently quit |
| B | Session and identity | Explicit actor/owner identity; two local actor records; no shared Empower or summon cleanup |
| B2 (approved as Proof 1 in roadmap) | Pre-rework LAN spike | Generated world, two actors, distant collision, edits, drop/pickup, enemy, reconnect, actual legacy Mining required, optional legacy Spark; measure water/sand separately |
| C | Combat vertical slice | Player and enemy use shared Hit/HitResult; preserve outcomes; scoped lifesteal test; health/status/stat contracts as required |
| D | Intent and ability vertical slice | Local controller and AI can request Spark; cost and cooldown policy; ability not inventory item; headless execution |
| E | New-ability network proof | Host/client Spark after ability slice; independent state, correct shared outcomes |
| F | Expand mechanics | Fireball, area, spawn, charge, status, visual layering, structural Empower and hybrid mastery; two-caster isolation |
| G | Inventory/world interaction and regions | Carried item integrity, crafting/gathering APIs; remote terrain collision and edits in two regions; checkpoint tests |
| H | Incremental content migration | Remaining spells/items/UI moved in working slices, obsolete paths removed after regressions |
| I | Persistence/network expansion and presentation cleanup | Character modes/selection, reconnect/save policies, environment and replication scope; performance measured |
| J | Water redesign | Separate gameplay brief, prototypes/benchmarks, algorithm and multiplayer design, migration and tests |

Dependencies are more important than strict phase order. Focused safety/CI fixes may happen earlier. Minimal item/ability separation and region support are required when first slices need them, not postponed until all content migrates. Do not require full network, water or stat systems before the first Spark slice. Defer mass migration until early multiplayer evidence. The roadmap records the approved order and acceptance criteria.

## 14. Decisions to resolve and independent challenge

Before implementation: confirm the next task's scope, identity boundaries and transaction semantics as needed. The network proof order was approved on 2026-12-03. Save compatibility, trust and reagent refund are decided. Before later affected phases: damage taxonomy and mitigation, status stacking, charge/payment policy, mastery eligibility/formulas, weaving discovery, PvP, enemy resource rules, portable character trust and recovery, account/server identity, exploration sharing, environment catch-up, generator versioning and target platforms. Water gameplay and algorithm selection are deferred. Do not force every future gameplay decision now.

Claude should independently review actual code against this proposal and the audit: challenge proposed abstractions, missing dependencies, overly broad phases, Godot-specific feasibility, data migration and transport assumptions. Provide source-backed counterexamples, alternatives, severity and recommended changes. Identify systems that should remain as-is. Distinguish confirmed defects from hypotheses and decisions from implementation. Do not modify gameplay code or approve the proposal on the developer's behalf. The developer and both reviewers reconcile disagreements before marking target architecture approved.

## 15. Completion criteria

- Ordinary variations of implemented spells can be authored as data; genuinely new mechanics have clear extension points.
- Two actors never share mutable character state; source attribution and cleanup are correct.
- Gameplay executes without HUD, local keyboard or renderer; single-player and host use shared validated APIs.
- Inventory and resource transactions conserve quantities and metadata according to explicit rules; saves fail safely and recover consistently within defined guarantees.
- A remote player can interact with terrain outside the host camera, including world seams; water is a separate deferred requirement.
- Existing behavior is preserved where intended, tests pass on supported configurations, measured regressions are understood, documentation and playtest handoffs remain current.

Scope: consolidated proposal based on scoped static source review and existing CI logs. No independent execution, native compilation, benchmark, exhaustive line review or final approval is claimed.

## Developer decisions and peer-review reconciliation (2026-12-03)

See [decisions](decisions.md#2026-12-03-architecture-review-answers), [Claude's peer review](architecture-peer-review.md), and [ChatGPT's response](architecture-review-response.md). Live water is Starbound-style Phase 112, still in VoxelLayer; experimental pixel water (107 to 110b) was dropped in Phase 111. Retain live water until the post-refactor redesign; only remove proven leftovers. Pre-refactor character/world saves need not load, but incompatible or corrupt files must never be silently overwritten. A failed cast refunds reagents (a valid cast that misses is not automatically a failure). Trusted friends/family co-op, Terraria-like trust: no competitive anti-cheat, exhaustive input/timing/rate validation or prediction requirement. Retain host ownership of shared world changes and ordinary ownership, cost, quantity and bounds checks for correctness. Portable characters and multiple selectable server-exclusive characters remain requirements. Both reviewers agreed on the two-proof sequence, approved by Patrick on 2026-12-03.


## Final peer-review reconciliation (2026-12-03)

See [developer decisions](decisions.md#2026-12-03-architecture-review-answers), [Claude follow-up](architecture-peer-review-followup.md) and [final ChatGPT response](architecture-review-response.md#7-final-reconciliation-after-claudes-follow-up-2026-12-03). Shared inventory transactions are host-owned for in-session conservation. Use a small SafeFile helper, paired staged saves and a shared commit token from the start; verify matched recovery with interruption tests, never automatically roll back ambiguous or independently advanced portable saves. Portable-character cross-machine crash duplication is explicitly accepted for v1. Fix reagent refunds, Blink failure reporting and ritual cancellation/payment cases. Character-specific spell modifications must never mutate shared definitions or other characters; prefer separately resolved configurations where practical. Multiplayer sleeping requires all players in bed; disable time skipping during Proof 1 only. Both reviewers agreed on the sequence and acceptance boundaries, approved by Patrick on 2026-12-03: baseline/safety, identity and two actors offline, generated-world LAN Proof 1 with actual legacy Mining (required), optional legacy Spark, shared combat and first new Spark, Proof 2 with remote casting and isolated modifiers, then broader migration and feature completion, water redesign last. Use local legacy ItemUser and narrow request forwarding/acknowledgment; no broad legacy spell rewrite. See [roadmap](refactoring-roadmap.md) for full pass/fail gates. This historical reconciliation records design, not implementation completion.
