class_name ObjectDef
extends TileDef
## A tile object (data/objects): something attached in a tile rather than a block, on
## its own layer between the back wall and the front block. It can share a tile with a
## platform or a wall, never with a solid block. Rope, torches, and furniture (crafting
## stations, chests, doors).
##
## Art: `frames`, a strip of frames 8 * width_tiles wide and 8 * height_tiles tall;
## which frame shows depends on `style`.
##
## Furniture covers several tiles: its id is stored in the bottom-left tile (the
## anchor) and the "filler" object in the rest, so nothing else can go there.

enum Style {
	ROPE,       ## frames: single, top, middle, bottom (joins ropes above and below)
	TORCH,      ## frames: standing on a block, on a block to the left, to the right, on a wall
	FURNITURE,  ## one frame (`frame`); covers width_tiles x height_tiles
}

@export var frames: Texture2D
@export var style := Style.ROPE
## How many tiles tall it's drawn, upward from its tile (frames are 8 x 8*height). The
## tiles above it must be free of solid blocks; a block placed there pops it off.
@export var height_tiles := 1
## What it needs to stay put. Torches need a solid block below or beside them, or a
## back wall behind; they pop off as an item when it's gone. Rope needs anything next
## to it (a block, a platform, more rope, or a wall behind) to be placed, and then stays.
@export var needs_support := false

## Holds one item on display (see World.request_place_display): drawn as that item,
## right click takes it back. The "display" object; no frames of its own.
@export var display := false
## Items can be put on display on its top (tables, shelves; not stations).
@export var display_surface := false
## Every tile of it needs a back wall when placed (wall shelves).
@export var needs_wall := false
## Goes on a floor or, failing that, against back walls (the Pantry Rack): either works.
@export var floor_or_wall := false

## Art pixels per world pixel: 1 normal, 2 for double-detail art (a 5x4 tile workbench
## is then 80x64 px instead of 40x32). sprite_width_px stays in world pixels.
@export_range(1, 4) var detail := 1
@export_group("Furniture")
## Tiles wide (furniture). The anchor is the bottom-left tile.
@export var width_tiles := 1
## Which frame of the strip to show (a door's open version uses frame 1).
@export var frame := 0
## Phase 115e: 1x1 pieces that join their own kind in a line (beams). The strip then has
## four frames: alone, first end, middle, last end (top or left or lower end first).
## Phase 117c: braces at Valheim's other angles cover two tiles: SHALLOW (2 across, 1 up)
## and STEEP (1 across, 2 up); CROSSING (the X brace) has one frame and joins everything.
enum Joins { NONE, VERTICAL, HORIZONTAL, RISING_RIGHT, RISING_LEFT, SHALLOW_RIGHT, SHALLOW_LEFT,
	STEEP_RIGHT, STEEP_LEFT, CROSSING }
@export var joins := Joins.NONE
## Phase 118: joined pieces with a fifth frame (a plain middle) use it except on every
## `band_every`th tile along the line (Reinforced beams: an iron band every few tiles).
## 0: no fifth frame.
@export var band_every := 0
## World pixels its art reaches past its tile on every side (the strip's frames are that
## much bigger): diagonal beams overlap at the corners so the line doesn't pinch.
@export var overdraw_px := 0
## Needs solid blocks or platforms under its whole bottom row. Those blocks can't be
## mined while it stands.
@export var needs_floor := false
## Stops the player (a closed door).
@export var blocks_movement := false
## Blocks and back walls can be placed against it (doors): blocks next to it or on top,
## walls next to it, on top or behind it.
@export var anchors_building := false
## Right click / E swaps it for this object (a door opening or closing).
@export var toggles_to: StringName = &""
## Phase 105: right click (or E) fires the wire through it (a Lever also flips through
## toggles_to; a Button just fires).
@export var wire_trigger := false
## Used instead of toggles_to when the player is on the right (a door then swings open
## to the left, away from them). Empty = always toggles_to.
@export var toggles_to_left: StringName = &""
## Column of the footprint the object turns around when it toggles (a door's hinge):
## the toggled object is placed so its hinge column lands on the same tile.
@export var hinge_offset := 0
## Sprite width in px when it's wider than the footprint (an open door is drawn 3
## tiles wide from its 1 tile doorway); 0 = the footprint's width.
@export var sprite_width_px := 0
## Where a wider sprite sits: centered on the footprint, starting at its left edge
## (growing right), or ending at its right edge (growing left). An open door starts at
## its hinge.
enum SpriteAlign { CENTER, FROM_LEFT, FROM_RIGHT }
@export var sprite_align := SpriteAlign.CENTER
## Enemies don't spawn within this many tiles of it (a bed, a campfire), so an open
## camp is safe without walls. Kept small so it doesn't clear a whole area. 0 = none.
@export var spawn_safe_tiles := 0.0
## Right click takes it down (a torch off the wall): it's removed and drops its item.
@export var right_click_takes := false
## Furniture: mirrored when you place it while facing left, so it faces the way you
## did (a bed's headboard, a workbench's vise). Off for things that mustn't flip.
## Doors never flip (they open toward a side already).
@export var flips := true
## Special storage: only items with this storage tag (ItemData.storage_tags) go in, and
## each slot holds `container_stack_cap` (0 = the item's own stack).
@export var container_accepts: StringName = &""
@export var container_stack_cap := 0
## Special storage: each slot holds this many of an item's own stacks (potion cabinets
## and pantries 4: a slot takes 120 potions), so it beats a chest for its kind.
@export var container_stack_mult := 1
## How it shows how full it is: FRAMES = its strip has 11 frames, 0% to 100% in 10%
## steps (Lumber Rack); BOTTLES = bottles on its shelves in the colors of what's
## inside (Potion Cabinet).
## PILE: the Lumber Rack: frame 0 (the empty rack), with what's inside drawn on it in
## staggered rows filled a layer at a time: round log ends for logs, square board ends
## for wood, each in its item's color (`ItemData.shelf_color`, else its icon's).
## BOTTLES also does food on a pantry's shelves (anything with an icon).
## BOOKS: books and tomes stand as spines on the upper shelves (their icon's color),
## scrolls, pages and paper lie on the bottom shelf (bottle_shelves[0]).
## NET: what's inside heaped in the net's bag (net_bag, art px); its mesh is the
## front_frame.
enum FillLook { NONE, FRAMES, BOTTLES, PILE, BOOKS, NET }
@export var fill_look := FillLook.NONE
## BOTTLES: where the bottles stand, in art pixels of its picture: the shelf planks' tops
## (bottom shelf first) and where a shelf starts (bottle_x0). A shelf is
## bottles_per_shelf x bottle_step art px wide; bottles stand 1 px apart.
@export var bottle_shelves: Array[int] = [54, 38, 22]
@export var bottles_per_shelf := 7
@export var bottle_x0 := 8.0
@export var bottle_step := 5.0
## BOTTLES: the shelves split into this many sections each, one per storage slot: slot 0
## is the top shelf's leftmost section, reading left to right, top shelf down (the window
## lays its slots out the same way). Each section shows its own stack, as many as fit
## by how full the stack is. Slots past the shelves are hidden (a cupboard). 0 = the
## old flowing layout.
@export var slots_per_shelf := 0
## PILE: where the heap goes, in art px of its picture (log ends and board ends in
## staggered rows, bottom row first).
@export var pile_area := Rect2i(6, 8, 36, 36)
## PILE: the share of pile_area's width (from the left) where boards lie flat; logs take
## the rest. 0 = everything as ends.
@export_range(0.0, 0.9) var pile_boards := 0.0
## Storage split in two sides (Phase 82, the Lumber Rack): the first this many slots take
## boards (wood, darkwood, reinforced), the rest logs; the window shows them side by side.
## 0 = one side.
@export var split_slots := 0
## NET: the bag's inside, in art px of its picture (items heap up from its bottom).
@export var net_bag := Rect2i(4, 8, 40, 20)
## Liquid storage (Liquid Barrels): how much water it holds, in voxel cells (16 a tile).
## Fill and empty it with Siphon Liquid; crafting nearby can use its water.
@export var liquid_capacity := 0
## Rain Catchers (Phase 81): fresh water it gathers a minute in full rain, in voxel cells,
## while open sky is above it (fills up to liquid_capacity). 0 = none.
@export var catches_rain := 0.0
## A frame of its picture drawn over what's shown inside (glass doors, a net's mesh), so
## the contents sit behind it. -1 = none.
@export var front_frame := -1
## Hangs from the ceiling by rope: these columns (from its left) need a solid block right
## above its top row. Empty = not hanging.
@export var hang_points: Array[int] = []
## Flat on top: other furniture can stand on it (a cabinet on a cabinet). It can't be
## picked up while something stands on it.
@export var flat_top := false
## Storage slots (chests). It can only be picked up when empty.
@export var container_slots := 0
## Internal: the filler that marks the tiles furniture covers besides its anchor.
@export var filler := false

@export_group("Crafting station")
## Station kind for recipes (&"workbench", &"furnace", &"anvil"). Empty = not a station.
@export var station: StringName = &""
## A bed: right click sets your respawn point here, and at night you sleep till morning.
@export var bed := false
## A seat: right click to sit on it (a chair). The seat's height above the floor (px),
## and where it is across the footprint (px from the left edge, for the unflipped art;
## you sit facing away from the backrest).
@export var seat := false
@export var seat_height_px := 12.0
@export var seat_x_px := 9.0
## Recipes need at least this tier of their station.
@export var station_tier := 1
## Upgrading turns it into this station (the next tier) in place. Empty = top tier.
@export var upgrade_to: StringName = &""
## Item id -> count used up by the upgrade.
@export var upgrade_cost: Dictionary[StringName, int] = {}
@export_group("Light")
## Light given off (0 radius = none). Colored: warm for torches.
@export var light_color := Color(1.0, 0.75, 0.45)
## Tiles the light reaches through open air (less through blocks).
@export var light_radius := 0.0
## A buff while the player is within this many tiles (0 = none): the campfire's Cozy.
@export var aura_radius := 0.0
## Extra health per second the aura gives (added to the regular refill).
@export var aura_health_regen := 0.0
@export var aura_name := ""
@export_multiline var aura_description := ""
@export_group("")
