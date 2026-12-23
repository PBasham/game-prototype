# Working on game-prototype

Godot 4.7.2 (GDScript) 2D sandbox. Read docs/architecture.md before changing core systems.
docs/code-map.md says where everything is and how to change it (keep it current when files
or fields move); docs/guide.md explains every feature; docs/world-generation.md covers generation;
docs/character-art.md covers the paper doll; docs/3d-character.md covers the 3D body (Blender model rules); docs/items-and-mining.md covers items,
the inventory, layers, mining, placing, magic and plants; docs/crafting.md covers
crafting, stations, furniture, chests, doors, pickups and mana; docs/survival.md covers
day and night, health, hunger, food, berry bushes, dying and the magic bag; docs/combat.md covers
enemies, spawning, melee, armor, equipment stats and beds; docs/prologue.md covers the prologue scene; the Catalog (J) is in docs/crafting.md. Keep them up to date when behavior or
tunables change: Patrick tweaks things by hand from these docs.

## Development

Patrick owns design and architecture; ChatGPT helps plan and Claude implements approved work. The [Game Project Dashboard](https://app.notion.com/p/4361ad22d10b809ab0eeda60315620b1) is Claude's read-only reference for game design and tasks. Significant technical decisions belong in docs/decisions.md. The game-prototype repository is active; unnamed-magic-game is a paused experiment, not a source of code to import by default.

Delegated work is the default. Guided work means Patrick implements with concrete editor/code instructions; collaborative work means Claude prepares the agreed foundation and Patrick implements selected parts.

- Agree on the task and scope before implementation. Ask about consequential undefined requirements, behavior, dependencies and architecture. Use established practices and independent judgment for routine implementation details.
- Prefer small, coherent changes. Keep reorganizations, behavior-preserving refactors and behavioral changes separate when practical. Don't rewrite working systems solely for style, and don't preserve a poor boundary merely to minimize work.
- Preserve the current player movement behavior for now. The rebuild may involve substantial replacement of magic, combat, entity and other systems after their designs are discussed.
- Explain notable decisions briefly when handing off. Give detailed explanations when asked. When Patrick says "Next", continue without automatically reviewing or testing his changes. Review only when requested or at an agreed checkpoint. Raise meaningful concerns without launching an unrelated investigation.
- Ask before committing, pushing or merging and present the proposed message. Use small descriptive commits, each covering a coherent change. Don't create or switch branches without approval. Old numbered phase branches are historical; the new branch naming and final Git workflow are pending Patrick's decision. Small approved documentation changes may go directly to main.
- Keep the game playable at integration checkpoints. For changes visible to players, update CHANGELOG.md Unreleased in plain language. Patrick decides release versions.
- Follow docs/target-architecture.md and docs/spell-system-design.md as the previously agreed starting direction. Use docs/refactoring-roadmap.md for dependency ordering and acceptance gates; review task scope before implementation. Do not treat old roadmap checkboxes or newly listed concepts as approval to start work.
- Keep documentation proportional to real work. No recurring full-code reviews or full test runs for unrelated changes. Report only tests actually run.

## Existing project conventions

- Never use en dashes in docs, comments or messages.
- Patrick supplies real art and audio; use placeholders and record them in assets/ASSETS.md.
- No dark outlines on terrain, trees or decorations; transitions use texture.
- Don't invent biomes, ores or content. Existing content reference (not approval for new features): surface forest and one ocean, copper only
  (plus the Phase 5 sticks and rocks (pickups that give wood and stone); Phase 7: green
  and blue slime, slime, wooden and copper swords, copper armor, bed, paper, blank and spell
  scrolls, the Spell Weaving Table, and the spells in data/spells; placeholder sounds;
  Phase 21: Dark Forest Dirt, Grass, Stone and walls, Stone Bricks and Dark Forest Stone
  Bricks, the Forest Spirit Pendant; Phase 22: Slime Core, Summon Slime; Phase 23: the Catalog; Phase 24: no pickaxes or axes,
  the gathering spells from the start, the Copper Dagger, Empower tiers; Phase 25: spell
  schools, marks, the Dual Storm Axes and the Storm Charm; Phase 35: Sand, Glass, Clay
  Bottle, Clay Jug, Glass Vial, Glass Bottle, Glass Flask, Large Potion Cabinet, Potion Shelf;
  Phase 37: Healing and Mana in each bottle, Pantry Rack, Food Pantry, Bookshelf, Barrel,
  Crate, three Hanging Nets, Liquid Barrel, Iron Liquid Barrel; later: Long Hanging Net,
  Siphon Liquid, Bookshelf (tall), Glow Potion, Shaping Spell; Phase 52: Sand Bricks, the Bomb, voxel sand and water; Phase 54: thirst, swimming, bottles of water; Phase 55: the ocean (beaches, Hard Sand) and ponds; Phase 56: crabs, fish, raw and cooked crab and fish, dune grass, seagrass, kelp; Phase 62: fireflies, the Bug Net, the Firefly Lamp; Phase 64: the Deep (chasm, arena, flooded caves, scene caverns, all empty for now); Phase 65: Abyssal Stone; Phase 66: Kelp (item), Water Breathing in each bottle; Phase 67: the Alchemist's Bench, Murky Mixture; Phase 73: the Command spell; Phase 75: the Floating Torch spell, Magic Essence from slimes; Phase 76: Copper, Silver, Gold and Platinum Coins, the coin pouch; Phase 79: Clay Bucket; Phase 81: salt water, Salt, rain, Rain Catcher, Clay Rain Catcher, lakes; Phase 96: Arrow Shot, Air Bubble, Animate Weapon, Dancing Daggers, Abyssal Water Bolt and its tome; Phase 113: the journal; Phase 114: the prologue scene, Beam, Cross Beam, Diagonal Beams). Ideas for later: docs/backlog.md (not scope until briefed).
  New content gets a design brief first.
- World generation tunables live in `data/worldgen/forest.tres`, not in code. Patrick
  plans to tune generation himself.

## World generation

- Whole-world map: `godot --headless --path . --script res://tools/preview_world.gd -- --seed=42` (options in docs/world-generation.md)
- F6 in game regenerates from the saved settings. Caves must fit the Scholar (8 tall, 3 wide).

## Art pipeline

- Player sprite: `godot --headless --path . --script res://tools/import_aseprite.gd -- --in=res://art/Scholar-casual.aseprite --out=res://assets/sprites/scholar`
- Feminine body (BodyTypes): same command with `--in=res://art/Scholar-casual-2.aseprite --out=res://assets/sprites/scholar_f`, then `python3 tools/upscale_doll.py assets/sprites/scholar_f`; fitted armor: `make_armor_art.gd -- --body=feminine`
- Hairstyles: `assets/sprites/hair/*.png` + `hair.json` offsets; placeholders from `python3 tools/make_hair_art.py`
- Character colors: `godot --headless --path . --script res://tools/make_character_palette.gd` (after color changes)
- The player is a paper doll (docs/character-art.md). Prefer code-posed fallbacks over
  asking Patrick for frames; he draws real poses later.
- Item types (hold + attack animations as curves): `data/item_types/`, defaults from
  `tools/make_item_types.gd` (never `--force` over Patrick's edits without asking).
- Items: `data/items/`, spells: `data/spells/`, objects: `data/objects/`, recipes: `data/recipes/`, enemies: `data/enemies/`, spawn tables: `data/spawns/`,
  defaults from `tools/make_items.gd` (same `--force` rule; `--only=a,b`);
  placeholder icons, held sprites, sapling and cracks from `tools/make_item_art.gd`.
- Armor overlays on the paper doll: placeholders from `tools/make_armor_art.gd`
  (`assets/armor/`, listed in each armor item's `wear`).
- Sounds: placeholders from `tools/make_sounds.gd` (`assets/sounds/<id>.wav`, kept unless
  `--force`). Play one with `EventBus.sound_requested.emit(id, position)`.
- UI look: `UiSkin` (src/ui/ui_skin.gd) with nine-slice art in `assets/ui/` from
  `tools/make_ui_art_hd.py` (3x detail, dark arcane; Phase 91). Draw every new window, slot and button with it.
- Screenshots of menus: `-- --menu=characters` (or `new_character`, `worlds`, `new_world`); add
  `--overlay=off` to hide the F3 overlay.
- Scripted runs can aim with `--aim=DX:DY` (offset from the chest) for mining shots.
- Terrain, trees, backdrop: `godot --headless --path . --script res://tools/generate_tiles.gd -- --export=game` (style V5 = "t5"), then `-- --export=terrain_hd` for the detailed (128x128) dirt, stone, walls and clay
- Detailed art: 2 art pixels per world pixel (32x32 icons, `HeldItemLook.detail = 2`, 128x128 terrain), see "Detailed art" in docs/guide.md
- Tile size is 8 px (`World.TILE`). The Scholar is ~3 tiles wide, ~8 tall.

## Code conventions

- Static typing everywhere (`var x: int`, typed arrays and dictionaries, typed returns).
- Files snake_case, `class_name` PascalCase, signals past tense (`tile_changed`).
- Autoload scripts have no `class_name` (the autoload name is the global).
- Content is data: new items/tiles/spells/recipes are `.tres` under `data/<category>/`
  extending `GameData`, never hardcoded in scripts.
- Trusted co-op: host owns shared terrain, items, enemies and shared transactions. Player movement is client-owned in the target model. Keep basic consistency checks; no competitive anti-cheat. Preserve existing authority checks until the agreed migration changes them.
- Exported tunables (`@export`) for anything Patrick may want to tweak while playtesting.

### Code style (Patrick, 2026-12-03)

The code should read like one cohesive, professionally written game. Applies to new code and to code being refactored (don't restyle
untouched files just for style).

- Natural, consistent names that fit the project; readable over clever.
- Comments explain intent, constraints, reasons and non-obvious behavior. No comments that
  restate the code, no decorative banners, no boilerplate doc blocks, no repetition.
- No unnecessary abstractions, wrappers, helpers or indirection; no defensive checks without
  a concrete failure they prevent; don't build for hypothetical future requirements.
- Godot-native patterns where they fit; strong typing and clear ownership.
- Cohesion and maintainability over file-size or method-length targets. Never trade
  correctness, robustness or architecture for brevity.
- Follow existing conventions where they are good; propose a change when a better design is
  justified.

## Native code

- The sand step (`VoxelStep`, Phase 94), the water step (`WaterStep`, Phase 97) and the
  light map (`LightStep`, Phase 99) are C++ (`native/src/`); built libraries live in `addons/voxel_native/bin/` and are committed. After changing `native/src/`, rebuild
  Windows debug and release (mingw) and Linux debug: commands in docs/code-map.md
  ("Native code"). Keep `VoxelLayer`'s GDScript steps working (and matching: `test_both_steps_agree`) until Patrick says delete them.

## Verification

Choose checks that cover the change and affected dependencies. Documentation-only changes do not require running Godot. For code or resource moves, check import, references and the affected scenes; for logic changes, run relevant GUT tests and manual checks. Full regression runs and menu/world smoke checks belong at agreed integration or release checkpoints, not every edit. Rebuild native libraries only when relevant native code or build configuration changes; verify exports by hand at major milestones.

Existing commands:
```
godot --headless --path . --import
godot --headless --path . -s addons/gut/gut_cmdln.gd
godot --headless --path . --quit-after 120
godot --headless --path . -- --quit=120
```

## Screenshots for Patrick

Render on a virtual display with DevCli (see README):

```
xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-driver opengl3 -- --shot=60:/tmp/a.png --quit=65
```

Software rendering is slow (single-digit FPS in the overlay); that's not real performance.

## Communication and Token Efficiency

Be concise in routine communication. Avoid redundant explanations, unnecessary progress narration, and excessive tool output.

Do not sacrifice reasoning depth, implementation quality, architectural consistency, testing, or adherence to requirements to reduce token usage.

Retrieve only relevant context, but investigate additional files whenever necessary for correctness.
