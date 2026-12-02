# The prologue (Phase 114)

A new character's first scene: a hand-built ravine, a miners' camp and a mine. It is
built by hand in the Godot editor, then the game turns it into a real world (real blocks,
light, water). Phase 115 adds the beats (Miner's Field Notes, the Spell Weaving Table,
the rubble, the broken Workbench, the fight, the portal); Phase 116 hooks it to new
characters (skip option) and adds the ruined portal at every world's spawn.

## Editing it

1. Open `scenes/prologue/prologue.tscn` in the Godot editor.
2. Select one of the tile layers in the Scene panel, then paint in the **TileMap** panel at
   the bottom (pick a tile, draw on the map; right click erases):
   - **Blocks**: dirt, stone, grass, ores... (every block in the game; source 0).
   - **Walls**: background walls (darker tiles; source 1).
   - **Decor**: one-tile objects: Beam, Cross Beam, Diagonal Beams, rope, torches (source 2).
   - **Water**: fresh water (blue) or salt water (teal) (source 3).
   Each tile is 8 px, one world tile. Tiles look like flat icons here; in the game they get
   the real art (detailed textures, grass and dirt blending).
3. **Objects** node: furniture and trees are `PrologueObject` nodes. Duplicate one
   (Ctrl+D) and drag it; set `object` in the Inspector to any id from `data/objects`
   (workbench, spell_weaving_table, tall_bookshelf, crate, campfire...) or `tree`. The node
   sits on the furniture's bottom-left tile (it stands on the tile below). It snaps to tiles.
   If a piece doesn't fit (blocked, floating), the game prints a warning and skips it.
4. **Areas** node: `PrologueArea` boxes (drag; `size` in tiles):
   - **BREAKABLE** (orange): blocks, walls and trees inside can be broken. Everything
     else in the prologue is protected (nothing breaks, nothing can be placed). For a tree,
     cover its trunk (the tiles above its ground).
   - **CHECKPOINT** (green): walking in moves your respawn point to the floor under the
     box's middle.
   - **JOURNAL** (blue): walking in writes `entry` (an id in `data/journal`) once.
   - **TRIGGER** (purple): walking in fires `entry` as an event (Phase 115: `fight`,
     `portal`).
5. **Spawn** (Marker2D): you wake on the ground under it.
   **GroundLine** (optional Marker2D, Phase 115b): the row sunlight counts as "the
   ground" for the whole map. Open air with no back wall down to 20 tiles below it
   (`LightMap.sky_depth_tiles`) shows the sky and is sunlit; deeper is underground.
   Without it, the row you wake up on.
6. Save. Try it: main menu, Dev, **Prologue**; or console `prologue`; or
   `godot --path . -- --world=prologue`. You play a fresh character with a new
   character's kit (the gathering spells and the Copper Dagger until Phase 116), not the
   dev kit.
7. **Editing while playing (Phase 114b):** run the project (F5 in the editor, not F6:
   the editor's F6 runs the raw scene on its own, flat icons and no game), go to Dev,
   Prologue, and keep the game running there. Save the
   scene in the editor, switch to the game and press **F6**: the prologue rebuilds from
   the saved scene in a second or two, and you're back where you stood (with your items).
8. **Editing in the game (Phase 116):** in the running prologue, open the console (~)
   and type `prologueedit`. Nothing is protected any more, you get the dev kit (once) and
   fly, and an orange "EDITING THE PROLOGUE" line shows. Build, dig, place blocks, walls,
   beams, rope, torches, furniture and water as in any world (F7: every item). Then type
   `prologuesave`: it writes the map back into `scenes/prologue/prologue.tscn` and prints
   what it wrote. `prologueedit` again turns edit mode off (protection back); F6 rebuilds
   from the saved scene (unsaved edits are thrown away; edit mode stays on).
   - **Save or close the scene in the Godot editor first.** The game and the editor write
     the same file: whichever saves last wins. After `prologuesave`, Godot asks to reload
     the scene: say yes.
   - Saved: Blocks, Walls, Decor and Water (a tile at least half full) for the map plus 32
     tiles around it, and furniture (unchanged pieces keep their node names; moved or
     broken ones are replaced or removed). Not touched: trees, Areas, Spawn, GroundLine.
   - Not saved: block and wall shapes (slopes, halves: the palette has whole tiles only),
     digging into the rock beside or below the map (that's rock by definition), anything
     not in the palette (it says which; rerun `tools/make_prologue_palette.gd`).

Above the painted area is sky; beside and below it, solid stone (protected).

## The palette

`scenes/prologue/palette.tres` is generated. After adding blocks, walls or small objects
to the game, rebuild it (existing tiles keep their spot, so painted tiles never change):

```
godot --headless --path . --script res://tools/make_prologue_palette.gd
```

The first rough layout came from `tools/make_prologue_layout.gd` (never overwrites the
scene unless `--force`).

## How it runs

`WorldInfo.prologue()` (kind `prologue`, temporary, no hunger or thirst) →
`PrologueGenerator` reads the scene once (`PrologueMap`) and builds chunks from it at
`ORIGIN` (100, 100) in a tiny world → the `Prologue` node places the furniture, stops the
clock at 9:00 (`hour`), turns off wild enemies, and handles the areas. `World.locked(tile)`
is the protection (checked when mining, chopping, shaping, exploding and placing).
