# Architecture peer review (Claude)

Status: independent review of ChatGPT's proposal, for Patrick and ChatGPT to reconcile. Not approved; no gameplay code changed.
Date: 2026-12-03
Reviewed: [architecture-audit.md](architecture-audit.md), [target-architecture.md](target-architecture.md), [spell-system-design.md](spell-system-design.md), [refactoring-roadmap.md](refactoring-roadmap.md).
Code baseline: main at 3777b53. The audit cites b1846a8; every commit since is docs only, so its line numbers still hold.

Method: I read the four docs, then opened the cited code and grepped for the patterns the claims depend on. I did not run the game or the test suite for this review. "Confirmed" below means I read the code and the claim follows from it; "plausible" means the code shape supports it but I did not trace every caller; "not reproduced" means nobody has seen it happen at runtime.

Verdict up front: the audit is accurate and careful, and I agree with most of its findings. My disagreements are about **order and weight**, not direction: (1) the docs' water wording is ambiguous enough that someone could delete the live Starbound water, (2) the first network proof is placed too late and tests too little, (3) several proposals are sized for a public, competitive game rather than co-op with friends and family, and (4) a handful of multiplayer dependencies are missing.

---

## 1. Accuracy of the findings

### Confirmed, agree

| Finding | Evidence I checked | Notes |
| --- | --- | --- |
| Global Empower lookup | `src/items/item_data.gd:293-300` (`find` returns `_empowered` first), `:338` (`static var _empowered`) | Two characters in one process would share each other's Empower. Blocks multiplayer. |
| Summon state is world-wide, not per owner | `src/world/world.gd:938-965` (`summons_of(spell)`, zone limits by spell only) | Two players' summons would count against one limit and dismiss together. |
| Two damage paths | `src/player/player.gd:1327` `take_damage(amount, cause, knock_from, knock)` vs `src/combat/enemy.gd:186` `take_damage(amount, from)` and `src/combat/dev_dummy.gd:30` | Different signatures, no shared result. |
| Reagents not refunded on fizzle | `src/items/item_user.gd:1152-1172`: `take_reagents` then on `cast()` failure only mana and cooldown are restored | Real behavior. Whether it is a bug is Patrick's call (see section 10). |
| Character names as identity | `src/world/world.gd:755-820`: `player_spots[character.name]`, `spawn_points[character.name]` | Renaming or two same-named characters collide. |
| Failed character load becomes a new save | `src/items/character_data.gd:720-727` `load_or_create`: `load_file` returns null for "missing" and for "unreadable", then `create(...).save()` writes over the path. Callers: `src/ui/menu/main_menu.gd:298`, `src/core/game.gd:31` | **Critical and cheap to fix.** A corrupt save is overwritten the next time that name is used. |
| Failed world load regenerates | `src/world/world_save.gd:109-125` returns `{}` on open or header failure; `src/world/world.gd:208` treats that as "no edits" | The next autosave then writes a fresh world over the unreadable one. Critical. |
| Remove before rename on world save | `src/world/world_save.gd:86-88` | Window where only `.tmp` exists. Note: character save (`character_data.gd:824-836`) renames over the old file directly and works on Patrick's Windows machine, which suggests the remove is unnecessary. Fix: keep a `.bak`, and on load fall back to `.tmp`/`.bak` when the main file is missing. |
| Liquid transfer rounding | `src/world/voxel_layer.gd:372-418`: `take_liquid` mutates units, returns `count - ceili(want / UNIT)`. Taking 1 cell from a tile holding 12 units removes 12 and reports 0 | **Confirmed by reading**, not just suspected. The audit rates it "suspected"; it is a real defect in retained code. |
| Native water has no fallback | `src/world/voxel_layer.gd:641-645` | Confirmed. Without the library, water does not move. |
| Wiring toggles held state first | `src/world/wiring.gd:165-181`: `_set_held` before `request_set_block`; no rollback on false | Confirmed. Low impact today (authority is always true offline). |
| PerfStats unbounded | `src/core/perf_stats.gd:10-17` | Confirmed. Dev tooling; low priority. |
| CI omits forest smoke | `.github/workflows/tests.yml` | Confirmed. The `tee` steps run under the default `bash -e` (no pipefail), but both grep the log for errors, so the masked exit code is a minor gap, not a hole. |

### Partially agree

- **LightMap applies stale jobs** (`src/world/light_map.gd:128-132`). True, but `_dirty` is set again the same frame when the loaded rect changed (`:138-139`), so at worst one stale frame shows during a fast move. Severity: low. Not worth a generation token until someone sees it.
- **UI coordinates transactions** (`src/ui/hud/hud.gd:2704` `craft`, plus learn, empower, equip). Confirmed that the HUD does the mutation. I agree it must move for multiplayer, but I rate it below identity and world sync: in a host-authoritative co-op, the first fix is simply "the HUD calls one gameplay method that the host runs", which is a small change per action, not a framework.
- **Plant, forage, weather tied to view events.** Plausible from the cited lines. Agree it matters once two players are far apart; it does not matter for the first network slice if both players start together.
- **W1 region policy (five region kinds).** The need is real (the host must have collision around a remote player it cannot see). The five-way split (residency, collision, simulation, rendering, replication) is more than the first version needs. Start with "union of loaded rects around every player for data and collision; rendering stays local". Split further only when profiling or a bug demands it.

### Clarify: which water is "voxel water"

Corrected after Patrick's reply (2026-12-03). My first draft said "voxel water is all the water in the game". That conflated a class name with a water system:

- The experimental pixel/cell water (Phases 107 to 110b) was dropped in Phase 111.
- The current water is **Starbound-style** (Phase 112, `docs/decisions.md` 2026-12-01): a level and pressure per tile, stepped by native `WaterStep`, host simulates and players receive tile amounts. It still lives inside the `VoxelLayer` class (`VoxelLayer.water`, `src/world/voxel_layer.gd:104`), whose name predates it.

That Starbound water is what every water feature uses today:

- The ocean, beaches, ponds and lakes are generated into it (`src/world/generation/forest_generator.gd:72-79`, `chunk_data.gd:20-22`).
- Swimming and breath: `src/player/player.gd:1138-1143` (`world.voxels.liquid_at`).
- Fish and crab floating, swimming and pathing: `src/combat/enemy.gd:258-263, 425-506, 836`.
- Bottles, thirst, salt water, rain catchers, the Clay Bucket, Siphon Liquid: `take_liquid`/`pour_liquid` via `item_user.gd` and `world.gd:1865`.
- Saves: `world.gd:636` writes `META_VOXELS`, `META_CHUNK_WATER`, `META_LIQUIDS`; the prologue saver writes a Water layer.

So the point for ChatGPT is narrower than my first draft: the audit's wording ("experimental voxel water is not actively used ... trace dependencies before removing it") is right if it means leftover pixel-water code, but a reader could take it to mean `VoxelLayer.water`, which is live. Recommendation: name it "the Starbound water (Phase 112)" in all four docs; keep it as the interim water until the redesign; fix the rounding defect in `take_liquid`/`pour_liquid`; remove only code that is provably pixel-water leftovers. Good news for multiplayer: Phase 112 was already designed as "host simulates, clients get tile amounts", which answers most of the water replication question in section 4.

The same layer also runs **voxel sand** (Phase 94 native step, Sand Bricks, the Bomb). Nothing in the proposal says what happens to sand in multiplayer; see section 4.

---

## 2. Boundaries and state ownership

**Agree** with the ownership table in target-architecture section 4, especially: stable character IDs separate from names, peer IDs and runtime entity IDs; Empower and mastery on the character; cooldowns and active casts on the caster; position and respawn per character per world.

**Partially agree** with the 13-domain table (section 2). As a map of responsibilities it is fine. As a plan to create `session/`, `entities/`, `abilities/`, `progression/`, `persistence/`, `presentation/` and `networking/` folders it is too much at once. The repo has about 6 source folders and 142 test files; CLAUDE.md requires `docs/code-map.md` to track every move. Create a folder only when a slice puts real code in it.

Ownership facts the proposal should add:

- **`world.player` is used 208 times** across `src/`. That single number is the real cost of "bind to a participant". The migration needs a mechanical first step (`world.local_player` for presentation code, an explicit `actor` parameter for gameplay code) before any other session work, or every later phase fights it.
- **Input is polled in gameplay code**: `Input.is_*`/`Input.get_*` appear 18 times in `item_user.gd`, 7 in `player.gd`, 15 in `hud.gd`. ItemUser is both "read the mouse" and "run the action". Splitting that is the real Goal 4 work; it is also what makes a remote player possible at all.
- **Player vs CharacterData split.** Health and mana live on the Player node; inventory, spells and Empower on CharacterData. That split is actually close to right (runtime body vs persistent record); keep it rather than inventing a third owner.

---

## 3. Unnecessary abstractions (for this game's actual scope)

The proposal is careful to say "avoid ECS, service locators, DI, event graphs", and I agree with that. But some pieces are still heavier than a co-op sandbox needs:

| Proposal | My view |
| --- | --- |
| Host validates "input bounds, target, range, timing, costs, permissions and rate limits"; "debug builds are not trusted clients" | **Disagree on weight.** Players are Patrick, his wife, friends. Portable external characters are already an accepted trust hole. Recommend: host-authoritative for **shared state** (tiles, items, enemies, loot, damage to enemies), client-authoritative for the client's **own movement** (Godot `MultiplayerSynchronizer` with the client as authority of its own body). Validate costs and ownership because it is cheap and catches bugs, but skip rate limiting and anti-cheat until there is a public server. This is a decision for Patrick. |
| Cross-file checkpoint manifest or journal (P4) | **Disagree for now.** A simple order (write both temp files, then rename both, keep `.bak` of both) closes almost all of the real window for local play. A journal is worth it only for server-exclusive characters. |
| Save coordinator + serializers + storage layers (P6) | Partially agree. One small `SafeFile` helper (temp, rename, backup, recover) used by both saves gets 90% of the value. |
| Baseline snapshot plus deltas | Premature. Godot's `MultiplayerSynchronizer` and a "modified chunk" RPC are enough for v1; measure first. |
| AbilityData as a base under SpellData | Neutral. Fine if enemy attacks actually use it in the same phase; otherwise wait. |
| Five-way region split (W1) | See section 1: start with one union. |
| Generic typed-results everywhere | Agree with typed results for actions that can fail for the player to see (craft, cast, place). Do not wrap internal calls. |

---

## 4. Overlooked dependencies and risks

These are not in the four docs (or are mentioned only in passing) and each affects the multiplayer plan:

1. **There is no networking code at all.** No `@rpc`, no `ENetMultiplayerPeer`, no spawners (`grep` finds none). The only seam is `Game.is_authority()` (`src/core/game.gd:55`, used 49 times), which returns true offline. That is a good seam, but it means *every* assumption about replication is untested, which argues for a network spike early (section 6).
2. **Deterministic generation is the biggest multiplayer asset.** Unmodified chunks regenerate from seed (audit W7). A joining client can generate the world locally and receive only modified chunks, voxel state and objects. That makes world sync cheap, **but only if host and client have identical generator code, settings and content**. So generator versioning (W7) is not a "before release" item: it is a join requirement. The join handshake needs a version plus content and settings hash, and the client must refuse on mismatch.
3. **Voxel sand and water replication.** Both simulate at 16 cells per tile in native code. Clients cannot run their own sim (it would diverge). Options: host simulates and sends changed tiles; or clients get settled state only. Bandwidth for a sand avalanche or a draining lake is unknown. Needs a measurement in the spike, not a design up front.
4. **Sleeping and the clock.** `World.sleep_until_morning` (`world.gd:830`) skips the night for the world. With two players it needs a rule (all players in bed, or host only).
5. **Pause.** `pause_menu.gd:122` sets `get_tree().paused`; `hud.gd:515-534` treats the map, console and spell search as paused. The audit covers the pause menu; the map and console are the same problem.
6. **Enemy spawning centers on one player** (`src/combat/enemy_spawner.gd:44-47`). Needs to iterate players.
7. **The prologue.** It is a scripted single-player scene with a static `Prologue.editing` flag and its own checkpoint (`world.gd:792`). Decide that the prologue is single-player only; otherwise it pulls in a lot.
8. **Dev console and the prologue editor** mutate everything. Host-only in multiplayer, which is one check, not a subsystem.
9. **Per-character world state** beyond position: the world map exploration (`world_map.gd`), the journal (Phase 113), the Catalog. Each needs "shared or per character".
10. **Test suite speed.** About 410 s per full run (CI log). A refactor of this size, with "full suite once per phase", is fine; but the new isolated unit tests should be fast and runnable on their own (GUT `-gselect`/`-gdir`), or iteration slows down a lot.
11. **Docs cost.** CLAUDE.md requires updating several docs per phase. A refactor that renames and moves systems multiplies that. Budget it into each phase rather than a final "update docs" step.
12. **Saves during the refactor.** Patrick has worlds and characters he playtests on. A compatibility policy (section 10) is needed before Phase B, because identity changes the save format (names become IDs).

---

## 5. Godot fit

Agree with: Nodes for lifecycle and physics, Resources for authored data, RefCounted for transient logic, no ECS, direct signals for known observers, `.tres` as source of truth.

Specific notes:

- **Use Godot's high-level multiplayer as the default**, not "a candidate". `MultiplayerSpawner` for players, enemies, projectiles and drops; `MultiplayerSynchronizer` for positions and a few state fields; RPCs for requests (`request_set_block`, `request_craft`, `request_cast`). It already matches the `request_*` + `is_authority()` shape in `world.gd`. Writing a custom transport would be a mistake here.
- **Deep-copying Resources for per-caster spells.** `duplicate_deep` with `DEEP_DUPLICATE_ALL` (4.5+) copies sub-resources; external `.tres` references (shared `StatusData`, textures) need `DEEP_DUPLICATE_INTERNAL` so they stay shared. `HeldItemLook` already uses `CACHE_MODE_REPLACE_DEEP` for reload, so there is precedent. Agree with the proposal that this needs a test with two casters before it is relied on.
- **Pose-derived cast origin** (`player.gd:2290-2296`, audit U4). Agree it must not decide gameplay on the host for a remote player; the host does not animate remote dolls in a headless run. A fixed per-item-type origin offset (already curves in `data/item_types/`) is a deterministic replacement.
- **Headless host.** Native extensions load headless (CI proves import); collision bodies for chunks come from `ChunkRenderer`, which is presentation-coupled (audit W1). This is the concrete reason the "union of rects" change is needed before a remote player can stand on terrain far from the host.

---

## 6. Migration sequence

ChatGPT's order: A save safety, B identity, C combat slice, D intent and ability slice (Spark), E network proof, F expand mechanics, G inventory and regions, H mass migration, I persistence and network expansion, J water.

**Partially agree.** A and B first is right. I disagree with putting the combat and spell rework (C, D) **before** the first network proof (E):

- The spell design's open questions (where projectiles simulate, what replicates, who owns timing) are answered by the network spike, not the other way round. Building Hit/HitResult and Caster first risks shaping them around assumptions the spike breaks.
- Patrick's concrete goal is playing with his wife. The proposal reaches that at phase I, which is many CLAUDE.md phases away (each letter is several branches).
- The spike is cheap to start because `request_*` and `is_authority()` already exist.

My proposed order (each line is one or a few `phase-NN` branches):

1. **Save safety.** `load_or_create` distinguishes missing from unreadable; world load failure stops instead of regenerating; `.bak` and recovery for both saves; liquid rounding fix. Small, high value, no design questions except the compatibility policy.
2. **Identity and two actors offline.** Stable character IDs (names become display only), save format bump with a one-time migration; `world.player` split into `local_player` (presentation) and explicit actor parameters (gameplay); Empower and summons keyed per character. Test: two Player nodes in one world with different Empower.
3. **Network spike, real world, no spell rework.** Host and one client on LAN. Join handshake with version and content hash; client generates from seed and receives modified chunks; both players move (client-owned movement); mine and place through existing `request_*` APIs as RPCs; collision loaded around both players on the host; one item drop and pickup; one enemy replicated. Water and sand: measure, then pick "replicate tile changes" or "static for clients". Spells cast through the **current** ItemUser, host-run. This is the slice Patrick and his wife can actually try.
4. **Combat contract.** Hit/HitResult, one damage path, owner and team, life steal from actual damage.
5. **Ability slice.** Spells separate from ItemData, Caster per entity, Spark then Fireball, built on what step 3 showed about replication.
6. **Then** the rest as ChatGPT lists: mechanics, inventory and HUD transactions, regions, mass migration, character modes, water redesign.

Things that can happen any time, small: CI forest smoke, PerfStats bound, wiring rollback, fish test investigation.

---

## 7. Is the early multiplayer slice sufficient?

**No.** "Host/client movement and Spark on a dry course" (target-architecture phase E) avoids the parts most likely to break:

- joining an existing generated world (chunk sync, generator match);
- terrain edits seen by both players;
- collision around a remote player away from the host's camera;
- an item moving between players (drop and pickup) and inventory staying correct;
- an enemy both players can see and hit;
- disconnect and rejoin (position saved per character ID).

Spark on a dry course mostly proves that an RPC can carry a cast, which is the least risky part. I recommend the slice in section 6 step 3 as the exit evidence instead. It should still exclude: water flow, external character admission, server-exclusive characters, reconnect polish, PvP.

---

## 8. Better alternatives

- **Spike before contract** for networking (section 6). Keep the spike's code if it is clean; throw it away if not. Either way it informs Hit and Caster.
- **Client-owned movement** instead of host-simulated players with prediction (section 3). It removes the need for prediction and reconciliation entirely in v1.
- **Regenerate from seed plus modified-chunk sync** instead of streaming the world (section 4.2).
- **One `SafeFile` helper** instead of a persistence layer stack (section 3).
- **Fix gathering by adding an actor parameter**, not by new services. `World.request_damage_block` (`world.gd:2047`) is already the shared operation; the spells drive it through `PhantomTool` (`src/items/phantom_tool.gd`). A future pickaxe calls the same method. The proposal's "shared gathering operation" mostly exists.
- **A save compatibility rule instead of migrations everywhere**: during the prototype, one migration per format bump, tested on a fixture, and old saves older than N bumps are refused with a clear message (not overwritten).

---

## 9. Systems to keep unchanged

Agree with the audit's keep list and add to it:

- `Registry`, `GameData` `.tres` content, the content integrity tests.
- `WorldData`, `ChunkData`, generators, `ChunkBuildJob` and revision checks, the worker pipeline (`chunk_renderer.gd:228-304`).
- Native `LightStep` and `VoxelStep` (sand), the GDScript reference steps and `test_both_steps_agree`.
- `World.request_*` + `Game.is_authority()` as the mutation boundary (extend with an actor parameter; don't replace).
- `ObjectLayer`/`ObjectDef` (multi-tile objects, beams, overdraw), `Wiring` (fix rollback only).
- `UiSkin`, `HudWindow`, the individual windows, `PaperDoll`, item type curves in `data/item_types/`.
- `Sounds` pooling, `EventBus` (add actor fields where events are per player).
- `DevCli` scripted runs, the dev console, the prologue editor and saver (host-only gating later).
- `CharacterData.quick` (already holds spell ids or `item:` entries, so the action bar is already typed enough).
- The phase, changelog, playtest and decisions workflow in CLAUDE.md.

---

## 10. Decisions to resolve before implementation

Patrick's answers (2026-12-03) are marked **Decided**.

Before step 1:

1. **Water:** **Decided** in effect: the current water is the Starbound water (Phase 112); it stays as the interim water until the redesign. Open: whether any leftover pixel-water code remains to delete, and what voxel sand does in multiplayer.
2. **Save compatibility:** **Decided:** the refactor may break existing worlds and characters. (Still: a save that fails to load must never be overwritten silently; that is about not destroying files, not about compatibility.)
3. **Fizzle refund:** **Decided:** a failed cast returns its reagents too.

Before step 2 and 3:

4. **Trust level:** **Decided:** testers would be friends and family. Why it matters: it sets how much the host must check. With trusted players, each client can own its own movement and the host only checks cheap things (ownership, costs). With strangers, the host must simulate every player's movement itself, add prediction so it doesn't feel laggy, and reject impossible requests, which is several times the network work. So the multiplayer plan should be client-owned movement, host-owned world, items, enemies and damage.
5. **Order:** network spike before the combat and spell rework (Claude) or after (ChatGPT). **Open:** Patrick asked Claude and ChatGPT to debate it.
6. **Shared or per character:** map exploration, journal, Catalog, sleeping (all in bed vs host). Open.
7. **Prologue:** single-player only? Open.
8. **Topology:** listen server first (host plays too) is my default; dedicated server later. Open.

Later, as the proposal already lists: damage types and mitigation order, status stacking, mastery formulas, weaving discovery, PvP and friendly fire, external character trust, account identity.

---

## Summary of agreement

| ChatGPT position | Claude |
| --- | --- |
| Per-character Empower, explicit owners, stable IDs | Agree |
| Save failures must never overwrite | Agree; confirmed defects; do first |
| Shared Hit/HitResult, one damage path | Agree; after the network spike |
| Spells as abilities, gathering spells stay spells, shared gathering op | Agree; the op largely exists already |
| Preserve chunk pipeline, native light and sand, Registry, UI skin | Agree |
| Experimental voxel water unused, likely removed | Agree if it means pixel-water leftovers; the Starbound water in `VoxelLayer.water` is live and stays until the redesign |
| Liquid rounding "suspected" | Confirmed defect |
| Network proof after combat and ability slices, on a dry course | Disagree: earlier, on a real world, with edits, items and an enemy |
| Full input, rate and timing validation; debug clients untrusted | Partially: Patrick decided testers are friends and family, so client-owned movement and light checks |
| Five region kinds, cross-file journal, persistence layers | Partially: start with one union of rects, `.bak` files, one helper |
| Avoid ECS, DI, event buses, bulk file moves | Agree |
