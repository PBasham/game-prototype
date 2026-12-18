# Architecture

How the game is put together and the rules every system follows. Updated as systems land.
For a feature-by-feature tour with everything you can tweak, see [guide.md](guide.md);
for world generation, [world-generation.md](world-generation.md).

## Autoloads (src/core)

| Autoload | Job |
| --- | --- |
| `EventBus` | Global signals for events that cross system boundaries. |
| `Settings` | Player settings in `user://settings.cfg`, with defaults. |
| `Registry` | Loads every content definition under `res://data` and looks them up by id. |
| `SaveManager` | Save folders, file naming, versioned save headers. |
| `Game` | Top-level state (menu, loading, playing, paused), network role, and the world being played (`world_info`, `start_world`, `quit_to_menu`). |
| `DebugOverlay` | F3 stats panel; `DebugOverlay.watch(key, value)` from anywhere. |
| `DevCli` | Scripted runs from the command line (screenshots, smoke tests). |

## Scenes and session flow

```
main_menu.tscn --(WorldInfo)--> Game.start_world() --> world.tscn
      ^                                                    |
      +---------------- Game.quit_to_menu() <--------------+  (World saves on exit)
```

- `scenes/menu/main_menu.tscn` is the main scene. Scripted runs (DevCli arguments) skip
  it and start a temporary world.
- `WorldInfo` (`src/world/world_info.gd`) describes a world: name, generator kind,
  seed, size, save path, and whether it's temporary (never saved).
- `World` (`src/world/world.gd`) builds everything from `Game.world_info`. Run directly
  from the editor, it falls back to its own exports.

## World saves

`WorldSave` (`src/world/world_save.gd`) writes `user://worlds/<name>.gpworld`:
`SaveHeader`, the world's info plus block and wall **id palettes**, then every chunk
the player changed (zstd-compressed tile arrays). Unchanged chunks are regenerated from
the seed. On load the palette maps saved tile numbers to the current ones, so content
changes don't corrupt worlds. Saved chunks go into `WorldData.saved` and are used
instead of generating. Writes go to a temp file and are swapped in.

Characters will be saved separately (`user://characters/`) when the character system
lands.

## Content is data

Every piece of content (item, tile, recipe, spell, enemy, biome, boss) is a `.tres`
resource extending `GameData`, in `data/<category>/`. The Registry loads them by id.

- **Definitions are read-only and shared.** `ItemData` describes "Copper Dagger".
- **Instances hold per-object state.** An `ItemStack` holds count, enchantments, etc.
  and references its definition by id.
- **Saves store ids, never resource paths.** Ids must never be renamed after release.
- `GameData.validate()` checks each definition; a test runs it on all content in CI.

## Host-authoritative (multiplayer-ready)

Multiplayer is planned for later, so the game is built as if it were already networked:

- Single-player runs as a local host. `Game.is_authority()` is true.
- **Input never mutates shared state directly.** The player's mining tool calls
  something like `World.request_break_tile(pos)`; the World system checks
  `Game.is_authority()`, validates, applies, and announces the change. When
  networking arrives, clients send the same requests to the host as RPCs.
- **Simulation is separate from presentation.** World data (tiles in packed arrays)
  is not stored in TileMap nodes; the TileMap layers only draw it. Same for entities:
  state lives in plain data, nodes display and simulate it.
- Shared state: tiles, walls, liquids, dropped items, chests, entities, bosses,
  time of day. Per-player state: inventory, equipment, buffs, hunger, mana.

## World

- **Tiles:** 8 px. The Scholar is about 3 tiles wide and 8 tall.
- **Chunks:** 32x32 tiles, generated on demand. Only chunks near the camera are loaded.
- **Horizontal wrap:** chunk x coordinates wrap modulo the world width; the renderer
  uses unwrapped coordinates near the camera, so the seam is invisible.
- **Seeded:** the same seed always generates the same world (tested).
- **Generators** extend `WorldGenerator` and are pure functions of (seed, x, y), safe on
  worker threads. `WorldGenerator.create(kind, ...)` picks one: `forest`
  (`ForestGenerator`, tuned by `data/worldgen/forest.tres`) or `course` (the dev test
  course). Details in world-generation.md.
- **Floor:** the bottom row can't be changed (`World.request_set_block` refuses it).

## Rendering a chunk

Each loaded chunk has four parts (`src/world/chunk_renderer.gd`):

1. **Terrain sprite** drawn by `terrain.gdshader`. It gets a 36x36 tile texture (the
   chunk plus a 2-tile border; R = block terrain slot, G = wall slot) and draws per
   pixel: a smoothed outline of the solid tiles plus noise (slopes and corners come out
   diagonal and rounded), material boundaries shifted by noise, lit rims, soft
   undersides, grass, and walls. Textures come from `assets/terrain`. Blocks and walls
   marked `built` on their TileDef (planks) skip the smoothing: crisp square edges with
   a dark edge line and a lit top row.
2. **Collision layer:** a hidden TileMapLayer with full-tile and platform shapes.
   Collision stays exactly on the tile grid even though the art is smoothed.
3. **Props layer:** a visible TileMapLayer for thin tiles (platforms, ropes).
4. **Decorations:** trees and flowers on grassy surfaces (from the generator's rules).

**Lighting** (`light_map.gd`): a tile-level light map over the loaded area. Open sky
(no block, no wall) is lit; light fades per tile through air and more through blocks.
Drawn as a smoothed multiply overlay with an ambient floor. Recomputed (C++ LightStep)
when chunks load or a block changes; the sky's color and moving lights are added by its
shader every frame (Phase 99).

## Background work (threads)

Nothing heavy runs per tile on the main thread while playing. Three jobs run on
`WorkerThreadPool`, and the main thread only applies their results:

| Job | Worker does | Main thread does |
| --- | --- | --- |
| Generate (`WorldData.request_chunk`) | fills a new `ChunkData` | inserts it (`collect_generated`) |
| Build (`ChunkBuildJob`) | terrain texture bytes, collision/prop cells, decor spots | creates nodes, `set_cell`s (max `chunks_per_frame`) |
| Light (`LightJob`, C++ `LightStep`) | the sky and torch light spread | uploads the map and its block mask |

Rules that keep this safe and host-authoritative:

- **Jobs own their inputs.** The main thread captures references to chunk tile arrays
  before starting a job. Packed arrays are copy-on-write, so an edit made meanwhile
  copies the chunk's array and never touches the job's copy.
- **Jobs never write shared state.** Results land in the job object; the main thread
  stores them. Generators must be pure functions of the chunk coordinate.
- **Stale results are dropped.** `ChunkData.revision` bumps on every edit; a build
  whose 3x3 neighborhood changed is redone.
- At spawn (and if the camera's own chunk is ever missing, e.g. after a teleport) the
  same jobs run inline so the player never stands on missing collision.

`PerfStats` records timings (`(main)` / `(worker)` keys); F3 shows them and DevCli
`--perf` prints them on quit.

## Player drawing (paper doll)

`Player` owns a `PaperDoll` (`src/player/doll/`). `DollRig` reads the importer's parts
sheet once per character (cached, read-only) and measures joints; the doll has one
sprite per body layer plus item sprites, and each frame `Player._animate()` sets its
state (legs animation, arm mode, aim point, held item, facing). The doll never changes
game state. Items describe how they're held with a `HeldItemLook` resource. The doll
sets its parts every frame, so it has physics interpolation off (the Player body around
it is still interpolated); otherwise parts were drawn blended between stale positions. Colors are a
palette swap (`palette_swap.gdshader`) driven by `CharacterLook`. Details in
character-art.md.

## Physics interpolation

On (`physics/common/physics_interpolation`). Physics runs at 60 Hz and the renderer
draws moving bodies between ticks, so motion is smooth at any refresh rate. Rules:

- Move bodies in `_physics_process` only. The Camera2D runs in physics mode.
- **Teleports go through `World.teleport_player()`**, which resets interpolation and
  camera smoothing. Setting `position` directly would draw a one-tick smear.
- Nodes that are placed rather than moved (chunks, the light overlay) have
  interpolation off, so they snap to new positions.

**Backdrop** (`backdrop.gd`): screen-space parallax layers that repeat horizontally and
darken underground.

## Physics layers

| # | Name |
| --- | --- |
| 1 | world |
| 2 | platforms |
| 3 | player |
| 4 | enemies |
| 5 | player_attacks |
| 6 | enemy_attacks |
| 7 | dropped_items |
| 8 | npcs |
| 9 | triggers |

## Rendering

Base resolution 640x360, window 1920x1080 (3x), `canvas_items` stretch with integer
scaling, nearest filtering, 2D transforms snapped to pixels. Pixel art stays crisp.
