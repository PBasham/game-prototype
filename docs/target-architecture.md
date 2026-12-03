# Target game architecture

Status: **Proposed for developer and independent Claude review; not approved for implementation**
Date: 2026-12-03
Baseline: [b1846a8](https://github.com/PBasham/game-prototype/tree/b1846a8e4681ced1406b4b52d425521b6e0212b4)

Read alongside [architecture audit](architecture-audit.md), [spell-system design](spell-system-design.md), [roadmap](refactoring-roadmap.md), [current architecture](architecture.md), and [collaboration rules](../CLAUDE.md). This document describes the intended destination, not the current implementation. The roadmap tracks work; decisions.md records approved choices. No gameplay changes are authorized by this proposal.

## 1. Goals and confirmed requirements

- Magic-first sandbox. Spells are abilities, not physical inventory items. Mining, Chopping, Shaping and Siphon remain magical abilities; optional physical tools can coexist and invoke shared gathering operations.
- Data-authored spells combine activation, targeting, delivery, effects and visuals. Multi-stage deliveries, multi-type damage, area effects and mechanical Empower are supported. Weaving creates intentionally authored spells with independent Empower and applicable character-level mastery; discovery and formulas remain open.
- Multiplayer is definite. Host authority, explicit ownership and independent player state are architectural requirements.
- Hosts can enable or disable external characters. Players can create and select multiple characters in either mode. Portable character progression is distinct from server-exclusive progression and per-world character state.
- Current water is temporary and the developer wants a dedicated redesign after foundational work. Experimental voxel water is likely to be shelved; trace dependencies before removing it. Do not invest in multiplayer-specific native water algorithm work now.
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

Use narrow typed requests/results appropriate to each domain; do not introduce one generic command bus. Resolve actor from trusted session context, check ownership, capabilities, range/target and applicable rules. Validate and reserve costs; commit at the defined activation milestone. Failure before commitment must not consume resources unless deliberately specified. A valid projectile that misses is not an execution failure. Continuous actions pay per defined interval; cancellation and interruption have explicit policies. Multi-step inventory/crafting/world changes validate all required inputs and either commit coherently or return explicit partial outcomes when intentionally supported. Notify observers after consistent state changes.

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

WorldData, ChunkData, procedural generators, chunk revision checks and worker build pipeline are good foundations. Keep canonical wrapped coordinates for state; explicitly manage physical copies at the seam. Region policy distinguishes data residency, collision, active simulation, local rendering and replication interest. Authoritative active regions are a deduplicated union of participant needs, not camera views. Avoid loading the whole world; test remote regions and overlap. Worker jobs operate on snapshots and reject stale results. Move plant/forage initialization and environment scheduling away from view events; choose catch-up policy deliberately. Retain native sand/lighting where useful and test interfaces.

Water: expose a narrow interim liquid interaction contract without locking in the current representation. Preserve necessary gameplay and saves while the old water remains; retire experimental voxel water only after dependency tracing. Defer multi-region native water implementation and full liquid simulation acceptance to dedicated Goal 9. Early network tests may use dry controlled terrain; do not claim that proves water works online.

## 9. Multiplayer

Recommended first topology: listen-server host with a local player and remote clients; keep authoritative simulation independent of rendering so a dedicated server is possible later. Godot multiplayer transport is the natural candidate, not yet a final protocol decision. Do not build deterministic lockstep or rollback networking without demonstrated need.

- Admission maps authenticated or otherwise established player identity to allowed character records. Host controls Allow external characters; multiple selectable characters are supported in either mode.
- Server-exclusive progression is stored on host/server, names are display only, records keyed by player/server/character identity. External character import is a different trust model; host can validate schema and plausibility but cannot guarantee a player never edited a local save.
- Host owns live gameplay and validates peer ownership, input bounds, target, range, timing, costs, permissions and rate limits. Clients do not submit authoritative damage, loot or inventory changes.
- Replicate entity state and world changes using stable runtime identities, sequence/revision information and relevant regions. Baseline snapshot plus deltas is a candidate. Reliable ordering for durable transactions; movement update policy and prediction/interpolation decided by prototype.
- Local HUD, camera, notifications and audio bind to the local actor. No global pause in a normal multiplayer menu. Debug builds are not trusted clients.
- Handle join/leave, reconnect, cleanup, disconnect during transaction, version/content compatibility and save handoff explicitly. Do not promise atomic durability across separate machines without a protocol.

First prove two actors with separate state in one process, then a host/client pair on a dry test course with movement and one ability, then independent terrain edits in two regions including the wrap seam. Do this before migrating all spells or building full replication. Portable-character handoff and server-exclusive admission get dedicated integration tests.

## 10. Persistence

Preserve independent character and world save capability, ID palettes, compressed modified chunks and binary format initially. Use explicit versioned schema migration, bounds/type checks and unknown-content handling. Distinguish missing, corrupt, unsupported and inaccessible data. Never automatically overwrite a failed load.

Save coordinator captures consistent snapshots at authoritative boundaries, serializers own format/migrations, storage owns validated writes, safe replacement, backup and recovery. Check every error and surface Save & Quit failure before teardown. Prefer a simple recoverable checkpoint/manifest or journal for local cross-file consistency; evaluate actual platform rename and durability guarantees. Host/server records can share a local checkpoint; portable character transfer across machines requires a separate recovery/acknowledgment policy. No database or event sourcing by default. Keep original saves until successful migration; define compatibility expectations before refactoring. Generator version/settings and exploration-sharing policy remain open.

## 11. Presentation and engineering

Keep existing visual style, HudWindow, UiSkin, useful individual windows, PaperDoll and audio pooling. Separate window presentation from gameplay transactions, bind to local actor and read models. Activation owns authoritative impact timing and origin; animation follows progress, visual sockets may align effects but must not silently change gameplay range. If pose-derived gameplay is required, use a deterministic simulation representation that works headlessly. Profile redraws before changing them.

Preserve GUT, existing integration regressions, DevCli, debug overlay and native build tooling. Add isolated fixtures, deterministic seeds, failure injection, multi-actor and two-peer tests. CI needs explicit exit propagation, retained logs, forest smoke, native build verification and Windows export smoke. Review existing intermittent fish test; latest observed baseline 607/607 passing, not independently rerun. Bound telemetry samples and benchmark representative workloads. Developer commands must respect host authorization; debug and public release exports have separate policies.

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

Each phase is reviewable, playable, regression-tested, and follows the existing phase branch convention. A phase may be split into several branches; roadmap goal numbers are not existing phase numbers.

| Phase | Scope | Exit evidence |
| --- | --- | --- |
| A | Baseline and critical save safety | Import/GUT/menu+forest smoke on branch; known failures; corrupt load cannot overwrite, failed save cannot silently quit |
| B | Session and identity | Explicit actor/owner identity; two local actor records; no shared Empower or summon cleanup |
| C | Combat vertical slice | Player and enemy use shared Hit/HitResult; preserve outcomes; scoped lifesteal test; health/status/stat contracts as required |
| D | Intent and ability vertical slice | Local controller and AI can request Spark; cost and cooldown policy; ability not inventory item; headless execution |
| E | Early network proof | Host/client movement and Spark on dry course; independent actor state; rejected unauthorized requests |
| F | Expand mechanics | Fireball, area, spawn, charge, status, visual layering, structural Empower and hybrid mastery; two-caster isolation |
| G | Inventory/world interaction and regions | Carried item integrity, crafting/gathering APIs; remote terrain collision and edits in two regions; checkpoint tests |
| H | Incremental content migration | Remaining spells/items/UI moved in working slices, obsolete paths removed after regressions |
| I | Persistence/network expansion and presentation cleanup | Character modes/selection, reconnect/save policies, environment and replication scope; performance measured |
| J | Water redesign | Separate gameplay brief, prototypes/benchmarks, algorithm and multiplayer design, migration and tests |

Dependencies are more important than strict phase order. Focused safety/CI fixes may happen earlier. Minimal item/ability separation and region support are required when first slices need them, not postponed until all content migrates. Do not require full network, water or stat systems before the first Spark slice. Defer mass migration until early multiplayer evidence. Existing roadmap should be reordered after review, not silently treated as final.

## 14. Decisions to resolve and independent challenge

Before implementation: review save compatibility policy, first vertical slice, identity boundaries, transaction semantics and multiplayer proof scope. Before later affected phases: damage taxonomy and mitigation, status stacking, charge/payment policy, mastery eligibility/formulas, weaving discovery, PvP, enemy resource rules, portable character trust and recovery, account/server identity, exploration sharing, environment catch-up, generator versioning and target platforms. Water gameplay and algorithm selection are deferred. Do not force every future gameplay decision now.

Claude should independently review actual code against this proposal and the audit: challenge proposed abstractions, missing dependencies, overly broad phases, Godot-specific feasibility, data migration and transport assumptions. Provide source-backed counterexamples, alternatives, severity and recommended changes. Identify systems that should remain as-is. Distinguish confirmed defects from hypotheses and decisions from implementation. Do not modify gameplay code or approve the proposal on the developer's behalf. The developer and both reviewers reconcile disagreements before marking target architecture approved.

## 15. Completion criteria

- Ordinary variations of implemented spells can be authored as data; genuinely new mechanics have clear extension points.
- Two actors never share mutable character state; source attribution and cleanup are correct.
- Gameplay executes without HUD, local keyboard or renderer; single-player and host use shared validated APIs.
- Inventory and resource transactions conserve quantities and metadata according to explicit rules; saves fail safely and recover consistently within defined guarantees.
- A remote player can interact with terrain outside the host camera, including world seams; water is a separate deferred requirement.
- Existing behavior is preserved where intended, tests pass on supported configurations, measured regressions are understood, documentation and playtest handoffs remain current.

Scope: consolidated proposal based on scoped static source review and existing CI logs. No independent execution, native compilation, benchmark, exhaustive line review or final approval is claimed.
