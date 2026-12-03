# Architecture audit

Status: in progress; static source inspection, not runtime verification.
Baseline: [b1846a8](https://github.com/PBasham/game-prototype/tree/b1846a8e4681ced1406b4b52d425521b6e0212b4).
See [refactoring roadmap](refactoring-roadmap.md) and [spell target design](spell-system-design.md).

## Parts 1–2 — Core, entities, gameplay

| Finding | Evidence | Recommendation |
| --- | --- | --- |
| Global empowered spell lookup | [ItemData](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/items/item_data.gd#L293-L345), [CharacterData](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/items/character_data.gd#L135-L160) | Per-caster resolution, immutable shared definitions |
| Single player and global summon state | [World](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world.gd#L938-L1038), [death cleanup](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world.gd#L696-L751), [Familiar](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/combat/familiar.gd#L26-L105) | Explicit owner, actor, team and session identities |
| Input, movement, survival, casting and visuals intermixed | [Player](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/player/player.gd#L995-L1125) | Separate intent from execution; extract reusable capabilities selectively |
| Different damage pipelines | [Player](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/player/player.gd#L1327-L1376), [Enemy](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/combat/enemy.gd#L186-L241) | Shared Hit/HitResult, preserve intentional policies; scope life steal to actual results |
| Cast failure costs inconsistent | [ItemUser](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/items/item_user.gd#L1154-L1172) | Verify reagent refund policy; authoritative action transaction |
| UI coordinates gameplay transactions | [HUD](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/ui/hud/hud.gd#L2706-L2755), [CraftStock](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/items/craft_stock.gd) | Move transactions to gameplay APIs; prefer composition |
| Character names used as identity | [World](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world.gd#L755-L820) | Stable character IDs distinct from runtime and peer IDs |
| Save replacement failure window | [WorldSave](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world_save.gd#L62-L88) | Test safe replacement and recovery |
| Stats spread across sources | [Player](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/player/player.gd#L1469-L1575) | Shared stat resolution, separate spell modifiers and mastery |

Preserve Registry, resource definitions, existing tests and world data/generation separation. These findings are not claims that multiplayer or runtime defects have been reproduced.

## Part 3 — World systems

### W1. Separate simulation and presentation regions (high)

[ChunkRenderer.update](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/chunk_renderer.gd#L126-L166) loads around one center; [_apply and _unload](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/chunk_renderer.gd#L306-L355) create/remove terrain collision and art together. [ObjectLayer](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/object_layer.gd#L43-L100) similarly creates door collision on chunk-view events. [Voxel collision](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/voxel_layer.gd#L1836-L1870) chooses one wrapped copy near the player.

Preserve the existing chunk build pipeline and revision checks ([worker scheduling](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/chunk_renderer.gd#L228-L304)). Introduce a region policy for data residency, authoritative collision/simulation, local rendering and replication interest. Use canonical wrapped coordinates for state and explicit physical copies where required. Do not load all world collision. A two-player slice must exercise distant regions, overlapping regions, teleport and wrap seam collision with no local camera in a remote region. This is a future multiplayer constraint, not a reproduced failure.

### W2. Preserve liquid and voxel algorithms; change coordination (high)

[VoxelLayer](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/voxel_layer.gd#L949-L1005) mixes simulation, streaming, collision and painting. Both native steps receive a single center ([GDScript](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/voxel_layer.gd#L1062-L1120), [WaterStep](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/native/src/water_step.cpp#L367-L410), [VoxelStep](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/native/src/voxel_step.cpp#L166-L210)). Water streaming unloads pristine chunks based on one player ([stream_water](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/voxel_layer.gd#L910-L947)).

Preserve algorithms and existing budgets. Establish one authoritative state and a deduplicated union of active regions, with fair work scheduling and explicit boundary flow policy. Separate collision, persistence and painting from simulation incrementally. Keep native changes localized. Test two separated tanks, overlapping regions, wake/sleep, cross-region flow, seam behavior and headless host execution.

### W3. Liquid quantity conservation (high, suspected defect)

[Take/pour](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/voxel_layer.gd#L363-L418) mutate internal units (16 per cell) but return whole cells rounded down. A partial 12-unit transfer could report zero. Confirm with tests including mixed fresh/salt, full reservoirs and partial capacity. Prefer exact internal quantities and conversion only for display, or explicitly prohibit partial transfers without mutation. Siphon and crafting should share a consistent contract. Do not silently treat arbitrary future liquid IDs as fresh water: current code distinguishes only salt vs other, so validate supported types before extending the model.

### W4. Native dependencies and test contracts (high)

[water_step](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/voxel_layer.gd#L642-L646) does nothing without native WaterStep; this is not a complete GDScript fallback. [Native water tests](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/tests/unit/test_native_water.gd#L36-L40) have skip-like passing behavior for individual tests without the extension, although test_both_steps_exist asserts availability. Treat WaterStep as required for normal gameplay or explicitly define a supported degraded mode; verify packaging and CI on supported platforms. Sand and lighting have other code paths; do not assume parity without tests. Keep native interfaces typed/documented at their boundary, test conservation and invalidation, and profile before optimizing.

### W5. Environment tied to presentation (medium/high)

[PlantLayer](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/plant_layer.gd#L292-L334) seeds on chunk_shown and draws/removes nodes on view events; [grass spread](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/plant_layer.gd#L555-L572) selects from renderer's loaded rectangle. [Forage](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/forage_layer.gd#L183-L200) seeds and catches up from visible chunk events. Some initial bush timers use global randomness. Move authoritative initialization and growth eligibility to simulation-region activation; use stable world-seeded randomness for generated content if reproducibility is intended. Keep local render events for nodes. [Weather](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/weather.gd#L49-L77) combines weather state and visuals; rain catcher mutation is authority-gated via world request, but weather state itself needs authoritative scheduling. [Sky query](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/weather.gd#L114-L125) treats missing chunks as open; test roofs in unloaded/saved chunks before adopting wider simulation.

### W6. Terrain/object/wiring transactions (medium/high)

[World.request_set_block](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world.gd#L2019-L2041) validates authority and bounds, updates data, renderer and signals. Preserve as migration boundary; separate actor-facing validation from trusted mutation and emit changes to collision/visual consumers. [Furniture placement](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world.gd#L1552-L1574) writes footprint and anchor with unchecked individual returns; validate atomicity and notification timing. [Wiring.toggle_block](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/wiring.gd#L165-L181) changes held state before checking block mutation success; verify rollback on rejected edit. [Circuit traversal](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/wiring.gd#L137-L162) caps queue and returns hit count rather than successful toggles; clarify policy for limits, unloaded chunks and partial success. Keep current mechanics, avoid a new universal command framework until necessary.

### W7. Generation and persistence compatibility (medium)

[WorldInfo](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/world_info.gd) persists generator kind, seed and size but not a generator version/settings snapshot. [ForestGenerator](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/generation/forest_generator.gd#L95-L105) uses current settings; [default_settings](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/generation/forest_generator.gd#L201-L205) loads current resource. Since unmodified chunks regenerate, changes to defaults/algorithms may alter existing worlds or create seams. Decide compatibility policy before release: versioned generator/settings snapshots and stable content IDs or deliberate migration. Preserve deterministic per-chunk design and current worker pipeline.

### W8. Lighting and threads (medium)

[LightMap](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/light_map.gd#L119-L145) schedules recompute when dirty and applies completed jobs; [job input capture](https://github.com/PBasham/game-prototype/blob/b1846a8e4681ced1406b4b52d425521b6e0212b4/src/world/light_map.gd#L249-L325) captures packed arrays and renderer rectangle. Good visual-only candidate; retain native computation. Unlike chunk builds, completed light results are applied before checking current dirty state/rectangle; old lighting may be temporarily displayed. Verify with tests if noticeable, use generation token if needed. Audit worker resource ownership before adding reloads; no claim of proven data race.

### Acceptance and migration guidance

- Preserve procedural generation, chunk revision checks, native algorithms and current gameplay.
- Establish session/entity ownership first; define simulation-region contract before the multiplayer slice, implement minimal headless collision and two-region support before testing remote terrain interaction.
- Fix quantity conservation and save risks as focused regression-tested changes, not broad rewrites.
- Keep environment, wiring and object policies explicit; avoid premature generic frameworks.
- No runtime tests, native builds or benchmarks have been run during this review. Deeper persistence, presentation, CI and performance review remains pending.
