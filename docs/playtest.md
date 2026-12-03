# Playtest checklist: Phases 5 to 11

Check out `phase-11-spell-controls`: each phase branch is built on the one before, so it
contains main plus Phases 5 to 10 and is the only branch to test. Phases 5 to 7 haven't
been fully playtested yet. Numbers are first
guesses; the docs listed say where each tunable lives.

## Handy console commands (the ~ key)

| Command | For |
|---|---|
| `devkit` | Tools, blocks, all spells (and quick slots filled to try) |
| `god`, `mana`, `heal` | Survive while testing |
| `time 21` / `time 12` | Jump to night or noon |
| `summon green_slime 3`, `summon blue_slime` | Enemies at the cursor |
| `peaceful`, `butcher`, `spawns`, `kills` | Control and inspect spawning |
| `quick z levitate` | Put a spell in a quick slot (q1..q8, e1..e8, z, x, c, buff1..buff6) |
| `equip dev grimoire` | A tier 3 book for Hyper Drill |
| `give copper bar 30`, `place bed`, `use` | Items, furniture, right click at the cursor |

## Phase 5: crafting (crafting.md)

- [ ] Start from nothing: sticks (Wood) and rocks (Stone) from the ground; Hand Hammer, stone tools.
- [ ] Workbench, furnace, anvil: recipes show, crafting amounts work.
- [ ] Chests hold items and save; doors open, close and block.
- [ ] Mana drains while casting and refills.

## Phase 6: characters, UI, survival (survival.md, crafting.md)

- [ ] New character page, colors, hairstyle; picking a character and a world.
- [ ] Crafting (K) and chest windows on the right; UI looks right.
- [ ] Health, mana, hunger panel bottom left; the clock.
- [ ] Day and night (24 minute days); light stops at walls and closed doors.
- [ ] Hunger drains slowly; berries and berry bushes (2 to 3 days to regrow).
- [ ] Dying drops the magic bag; world options (hunger off, keep items).

## Phase 7: combat, equipment, beds, spells (combat.md, items-and-mining.md)

**Enemies and spawning**
- [ ] Slimes feel right: hop height, timing, damage, readable at night.
- [ ] Spawn pace by day (about every 10 s, 5 max) and night (about every 6 s, 6 max), never inside your view even zoomed out.
- [ ] No Blue Slimes until you've killed a Green one; then about 1 in 9.
- [ ] Nothing spawns underground (more than 20 tiles below the surface) or indoors.
- [ ] Enemies far away (90 tiles) despawn.

**Fighting and gear**
- [ ] Wooden and Copper Swords: reach and when the hit lands.
- [ ] Copper armor: defense lowers damage; it looks right on the character (helmet,
  chestplate, greaves).
- [ ] Equipment window (P): character preview, slots, stats, folding Quick spells,
  dragging it around.

**Beds**
- [ ] Right click by day sets the spawn point; at night you sleep to morning.
- [ ] Can't sleep with an enemy near; break the bed and die: back at world spawn.

**Spells**
- [ ] Fly is faster; Shift boosts (and drains mana fast).
- [ ] Levitate: hovers about 5 tiles up, follows the ground, glides; Down lowers you.
- [ ] Hyper Drill (needs the Dev Grimoire): big round hole, heavy mana.
- [ ] Air Push shoves slimes; pushes you back in the air.
- [ ] Blink: goes toward the cursor, never into blocks.
- [ ] Light Orb follows you; Wisp: hold to steer, let go to leave it (3 max).
- [ ] Mend heals while on.

**Spell controls:** replaced in Phase 11 (Q/E wheels, Z X C, B, R).

**Scrolls**
- [ ] Paper, Blank Scroll (needs Slime), Spell Weaving Table at the Workbench.
- [ ] Scroll recipes at the table; left click a scroll casts it once (learning is the Spells tab now).

## Phase 8: spell types and sound (branch phase-08-spell-types, on top of Phase 7)

`cast <spell>` in the console casts any spell at the cursor for free.

- [ ] Gel Cushion: needs 5 Slime; saves one bad fall (squish), else 2 minutes.
- [ ] Arcane Bolt: tap vs full charge.
- [ ] Healing Circle heals inside only; Spark Ward zaps the first slime on it.
- [ ] Familiar shoots slimes; Conjure Platform holds you, Down + Jump drops through, fades.
- [ ] Arcane Edge: sword hits harder; Barrier pops when you get low.
- [ ] Chain Spark jumps between slimes; Recall: stand still 3 s, moving cancels.
- [ ] Seek Ore underground at night.
- [ ] Sounds: anything too loud, annoying or missing?

**Phase 9: underground**
- [ ] Caves with no light are black; torches, the campfire and glowcaps light them.
      Sunlight fades a few blocks into the ground. Too dark or too bright?
- [ ] Campfire (5 wood + 3 stone): big warm light, Cozy buff nearby, gone when you leave.
- [ ] Caves roomier: most tunnels walkable, a few tight bits left.
- [ ] Iron ore appears from about 40 tiles down, more deeper; stone and copper pickaxes
      mine it slowly; iron bars, tools, sword and armor craft and work.
- [ ] Mushrooms: field and red caps on the surface and in caves, duskcaps and glowcaps
      only in caves; field mushroom and red cap are edible. `forage glowcap` places one.

**Food and alchemy**
- [ ] Clay patches just under the grass; dig some, fire Clay Flasks at the furnace (2 Clay each).
- [ ] Campfire right click opens Cooking: roasted berries, cooked mushroom, stew (needs a bowl).
- [ ] Stew gives Well Fed (faster, more regen) for 5 minutes.
- [ ] Alchemy Table tabs: Potions, Coatings, Flasks. Can you tell flasks apart at a glance?
- [ ] Healing / Mana Potions work, and you can't chug a second one until the sickness ends.
- [ ] Poison Coating: sword hits poison slimes (green numbers). Poison Flask throws, shatters, cloud.

**Phase 10: detailed art (branch phase-10-hires-art)**
- [ ] Dirt, stone, their walls and clay look like before, just finer. Anything off?
- [ ] Healing / Mana Potion and Clay Flask: thin clay vials in the slot, hand and on
      the ground; badge in the slot's top right corner.
- [ ] Try a 1440p window if you can: detailed art is exactly 2 screen pixels there.
- [ ] Stations (workbench, furnace, anvil, campfire, alchemy and spell weaving tables)
      look like before, with wood grain and finer edges.
- [ ] Table and Shelf (workbench). Hold a potion, mushroom or bar and right click the
      floor, table top or shelf to display it; right click to take it back. Not on
      stations. Breaking the table drops what's on it.

**Phase 11: spell controls (branch phase-11-spell-controls, on top of Phase 10)**
- [ ] Hold Q (or E): the wheel opens; let go on a spell. Tap Q: the same spell again.
- [ ] The panel beside the hotbar shows Q, E, Z, X, C; the gold bolt = casts right away.
- [ ] Equipment (P), Quick spells: drag spells in from the Spell Index; click a slot's
      top right corner to flip cast / in hand. Do the defaults feel right?
- [ ] Z, X, C each cast or equip their spell.
- [ ] B casts the buff set (dev kit: Arcane Edge, Barrier, Gel Cushion). Out of mana:
      it says which didn't go off.
- [ ] R = Mining Spell in hand, Ctrl + R = Chopping Spell; again puts it away.
- [ ] Spell Index: tabs and search (typing there doesn't move you or open wheels).
- [ ] Tooltips: name, description, mana, needs.
- [ ] Chain Spark fires at nothing (and misses); hits chain as before.
- [ ] Familiar, Light Orb and Wisps show a timer in the buff row; Wisps show 2/3.
- [ ] No keyboard throw (Q) or interact (E) any more; walk toggle is Caps Lock;
      the debug brush moved to F4.

**Fixes from your Phase 11 testing**
- [ ] Digging down underground: no bright area with a hard line any more.
- [ ] Right click with blocks, a pickaxe or the Mining Spell does the back wall first;
      doors, chests and stations still open.
- [ ] Punches push slimes a little but don't stop their hops.
- [ ] H (put away) then punch works (fixed again); pressing that slot's number takes it
      back out; picking things up leaves an empty hand empty.
- [ ] Spell Weaving Table: Spells tab (learn for copper bars, no scroll), Scrolls, Copy.
- [ ] New caves (F6 or unexplored areas): tunnels tall enough to walk and hop through.
- [ ] Craft window: hold Shift or Ctrl, the amount and costs change to match.
- [ ] Night in a cave: slimes on the surface above stay up there (and despawn when far).
- [ ] Inventory open, sword or pickaxe on the mouse: left click swings / mines; right
      click throws the stack.
- [ ] Food and potions: left click eats / drinks (right click doesn't).
- [ ] Coat one of two wooden swords: only that one is coated (badge, tooltip, under the
      hotbar); Z/X/C with a coating coats the held weapon.
- [ ] Inventory open, potion on the mouse over a shelf: preview, right click puts it there.
- [ ] Click a window's x: the hotbar item isn't used.
- [ ] `infinite`, `give spellbook_t1` (no "(dev)").
- [ ] Wood next to grass or stone: no green or gray bump on top.
- [ ] Chain Spark and projectiles stop at walls and closed doors; Healing Circle through a
      wall: "Out of sight".
- [ ] Place a bed facing left: you don't turn, it stays as the preview showed.
- [ ] Recall, then move: no cooldown.
- [ ] Spell tooltip: types small beside the name, tier top right. Buff set takes Buff
      spells only.
- [ ] Levitate: down lowers you and you stay there; up goes back up.
- [ ] Die: buffs, Light Orb, familiars end. New world On death options; permadeath
      character shows as a ghost.
- [ ] `bush` needs 3 tiles of grass apart.
- [ ] Move fast / zoom out at night: no bright ground at the edges.
- [ ] Sunrise: no straight edge on the glow.
- [ ] Dig a long line: items merge on the ground, no big lag.
- [ ] New world (or F6): tunnels in pieces of different lengths.
- [ ] Chest: Quick stack, Rename, name on hover. Right click a wall torch: it comes down.
- [ ] Sleep area: no spawns within ~14 tiles of a bed or ~12 of a campfire.
- [ ] Scribe's Desk (workbench) makes scrolls; the Spell Weaving Table only learns.
- [ ] Jump up through a hole in a floor (no platform): you step onto the floor.
- [ ] Poison Coating on the mouse, right click a sword: badge on the sword, tooltip hits
      left, 10 poisoned hits. Dummy shows green numbers.
- [ ] New Poison Coating vial and round Poison Flask art.
- [ ] Leave a world and come back: you're where you stood. Wall yourself in a box,
      leave and come back: you're at your bed / spawn.
- [ ] `give spellbook_t2` works.
- [ ] Place a bed / workbench facing left: it's mirrored (and stays so after reload).
- [ ] F7 (or `creative`): Creative window; tabs, search, click for a stack.
- [ ] `books`: tier 1 / 2 / 3 test books.
- [ ] Concentrating (Fly): its icon and name under the held item.
- [ ] Mushrooms look small in the inventory and hand.
- [ ] Dev Focus tooltip: just the changes, "Focus" on the right.
- [ ] Spell in hand: icon and name under the hotbar.
- [ ] Cave edges in shadow: no checkerboard blocks.
- [ ] Crafting with materials in a nearby chest (within 24 tiles): inventory used first.
- [ ] Console `freecraft`: craft anything with no materials; again turns it off.
- [ ] Flying or jumping over a slime: a sword can't hit it far below you.
- [ ] Healing Circle: casting again moves it (no stacking).
- [ ] Book tooltip: name and Tier on top, Spell power, modifiers. No "Holds 4 spells".
- [ ] Hover Q E Z X C beside the hotbar: full spell tooltip.
- [ ] Spell Weaving Table: Spells | Scrolls; group buttons and search filter both.
- [ ] Scrolls tab only lists spells you know, at full cost, with the max mana gate.
- [ ] Spell Pages: `page fly` in the console, left click the page: you know Fly again.
      Scrolls never teach.
- [ ] Inventory open, pick up blocks / a wall / a chest / a sapling: over the world they
      show the placement preview and click to place from the mouse stack; non-placeables
      still throw.
- [ ] Mouse stack: blocks, platforms and ropes place too (even with an empty hotbar slot).
- [ ] Craft amount goes back to 1 after crafting / another recipe / reopening.
- [ ] Z X C: put an item there (click the slot with it on the mouse). Food eats, a block or
      station goes in hand (from the backpack too).
- [ ] Equipment window Movement slot: put Levitate there; F uses it.
- [ ] Picking a cast-right-away spell on a wheel doesn't cast it; tapping does.
- [ ] Quick panel: key letters above the squares.
- [ ] Swords and punches don't hit through closed doors or walls; still hit downhill.
- [ ] A magic bag on top of a workbench: right click opens the bag (and it's outlined).
- [ ] Right click a buff (Arcane Edge, Familiar, Wisps) in the buff row: it ends.
      Potion sickness and Cozy don't.

**Phase 12: home and storage (branch phase-12-home-storage)**
- [ ] Lumber Rack (workbench: 25 wood + 4 logs): only wood and logs go in, 10 stacks of
      100 (1,000). The pile grows a full staggered layer at a time, every 10%.
- [ ] Potion Cabinet (workbench: 20 wood + 2 copper bars + 2 clay flasks): only potions,
      coatings and flasks, 10 stacks. The shelves fill with bottles the color of what's
      inside (red healing, blue mana, green poison).
- [ ] Their windows show "used / total" and a fill bar; Shift+click and Deposit all skip
      what doesn't fit.
- [ ] `stock <item> [count]` puts items in the chest you have open.
- [ ] New world: raspberry (pink) and blueberry (blue) bushes among the red ones.
      `bush raspberry` / `bush blueberry` in the console.
- [ ] Hits on blocks make their sound again (it was lost west of spawn).
- [ ] Slimes spawn everywhere again, including far left of spawn.
- [ ] Pickaxe in hand, right click an outlined stick or rock in front of a back wall:
      you pick it up (the wall stays).
- [ ] Lumber Rack: logs in staggered rows, filling a full layer at a time.
- [ ] Raspberries fill more (+14), blueberries heal more (+4 health).
- [ ] Campfire: Raspberry Compote (4 + a bowl, Mending: +1 health/s for 4 min) and
      Blueberry Mash (4 + a bowl, Light Step: +15% speed for 4 min).

**Playtest fixes (your notes)**
- [ ] Sticks and rocks on grass, cliffs and cave floors; they come back over time
      (`pickups 10` then walk a bit), never on screen or indoors.
- [ ] Slimes: wander past you by day, chase at night or once hit; random hop sizes,
      slithers up 1-block steps, no more hopping in place.
- [ ] Spawn pace feels right (Terraria numbers), nothing pops in on screen when zoomed out.
- [ ] Hover outline on doors, chests, stations, beds, sticks, ripe bushes.
- [ ] Open doors close from any part of the face.
- [ ] Craft row: [-] [n] [+] Craft, typing a number, Shift = 10, Ctrl = a stack.
- [ ] Stone Pickaxe 2x2, Ctrl + wheel to 1x1.
- [ ] Trees drop Logs; 1 Log = 4 Wood; Logs build a log cabin (block and back wall);
      torches need slime; no flint (stone tools are stone + wood). Old saves convert.
- [ ] Punching a slime hurts it; punches aim at the cursor (a slime downhill); sword swings reach downhill.

**Phase 13: Tele Grab (branch phase-13-tele-grab)**
- [ ] Learn Tele Grab at the Spell Weaving Table. Hold left click: a violet portal at the
      cursor (out to 25 tiles), items near it fly in and pop out at your hand.
- [ ] Portal is red and nothing happens when there's a wall between you and it.
- [ ] Costs 3 mana a second; stops when you're out.
- [ ] Mine a far wall with the Mining Spell, then Tele Grab the ore.

**Fixes from your Phase 12 notes**
- [ ] Place a chest, Lumber Rack or Potion Cabinet: no error (the hover name tooltip
      crashed with no window under the mouse).
- [ ] Mining Spell, Chopping Spell, Fly / Levitate tooltips: "Has its own key".
- [ ] Creative window (F7): click 1, Shift 10, Ctrl a stack, right click an infinite stack
      (place or eat from it forever; its tooltip says so).
- [ ] Air Push: no hits through walls; stronger push; aim down on the ground: a gust jump.

**Phase 14: Dark Forest (branch phase-14-dark-forest)**
- [ ] New world: the Dark Forest (one big region since Phase 15). `tp` there or walk.
- [ ] Darkwood trees drop Darkwood Saplings; planted, they grow darkwood trees.
      The map preview shows them as purple trees.
- [ ] Tall darkwood trees close together, dark trunks backdrop, half the daylight; the
      edge fades in and out.
- [ ] Chop a darkwood tree: Darkwood Logs; 1 Darkwood Log = 4 Darkwood (by hand); Darkwood
      builds blocks and back walls.
- [ ] Forest Spirits: dart about, stop, charge (sparks) for 1 s, shoot (15 damage).
      Walls block their shots; they don't shoot what they can't see.
- [ ] They drop Magic Essence, and a Spirit Core now and then. `summon forest_spirit`.

**Phase 15: satchel, trash, discovered recipes, Call Spirit (branch phase-15-satchel-spirits)**
- [ ] The inventory is the blue cloth satchel: darker toward the middle, no cell lines,
      knot and crystal on the right when open.
- [ ] Trash (bin, bottom right): drop a stack on it, or Ctrl + click a slot. Click it
      with an empty mouse to take the last one back.
- [ ] New world: one big Dark Forest (a quarter of the world) on one side of spawn,
      about 1,900 tiles away on Small. The map preview shows it.
- [ ] Pine trees drop "Sapling" (was Tree Seed).
- [ ] Kill Forest Spirits until a Spirit Core drops: "New recipe: Scroll: Call Spirit";
      it's at the Scribe's Desk (Blank Scroll + 3 Essence + 1 Core).
- [ ] The scroll calls a Forest Spirit that charges (sparks) and shoots enemies, 90 s.
- [ ] `give page_call_spirit`: reading it says to use the table; "Learn: Call Spirit"
      appears at the Spell Weaving Table (page + 5 Essence + 1 Core).

**Phase 16: jump spells, Empower, world map, darkwood (branch phase-16-moves-map-empower)**
- [ ] Air Step (Movement slot, F): free while on; Jump in the air = a second jump with
      snappier steering; 8 mana; the landing doesn't hurt even from high up.
- [ ] Bound: Jump in the air = a long forward leap in an arc; 12 mana; safe landing.
- [ ] Each works once per time in the air, and re-arms when you land.
- [ ] Spell Weaving Table: Learn and Empower tabs. Empower: "Spark: Efficient 1/5" for
      2 Magic Essence; the tooltip's mana goes down 5% per rank.
- [ ] N opens the world map: what you've seen fills in as you walk; wheel zooms, drag
      pans, N or Esc closes. Save, quit, come back: still explored.
- [ ] Workbench: Upgrade (20 Darkwood + 3 Iron Bars) turns it into a Darkwood Workbench;
      it makes Reinforced Wood and Reinforced Darkwood (4 + 1 Iron Bar), sturdy blocks
      and walls.
- [ ] Blocks stack to 9999.
- [ ] Lumber Rack: takes any logs and wood in full stacks (10 of them); the log pile
      grows as stacks fill (5 full stacks = half).
- [ ] Darkwood Log (from darkwood trees) places a darkwood log block; right click a wall.

**Phase 17: leg rig test (branch phase-17-leg-rig)**
- [ ] Console `legs planted`: stand on a slope or a step: each foot on its own ground,
      the lower one reaching down. Running: your frames, nudged onto the ground.
- [ ] `legs posed`: walk, run, jump with a code-made gait. Compare with `legs drawn`.
- [ ] Tune live: Remote, Player > Doll, the "Legs (rig test)" exports.

**Phase 18: emotes, chat, chair (branch phase-18-sit-emotes-chat)**
- [ ] Enter opens the chat; type hello, Enter: it's in the log and over your head.
- [ ] /sit sits on the floor; /wave; /cheer; /stand; /emotes lists them. Walk to stand up.
- [ ] Workbench: Wooden Chair (4 wood). Right click it: you sit facing away from the
      back, thighs level. Place it facing left: you sit facing left.
- [ ] While typing, WASD, I, K and the rest don't do anything in the game.

**Phase 19: doll render test (branch phase-19-doll-render)**
- [ ] Console `doll grid on`, then compare `art 1x`, `art 2x`, `art 2x_smooth`,
      `turn rotsprite`. Look at arms swinging a tool, legs on a chair (`place chair`,
      right click it) and `/sit`. `doll grid off art 1x turn basic` is how it was.
- [ ] `doll squash on`: jump and land. `doll sway on`: run and stop, watch the hair.
- [ ] `doll blend off`: hands snap between poses instead of sliding.
- [ ] Which combination to keep as the default (and what to drop) is your call.
- [ ] Optional: draw a `Sit` frame in Aseprite, reimport, rerun `tools/upscale_doll.py`.

**Phase 20: 3D body prototype (branch phase-20-3d-body)**
- [ ] Console `body 3d`. Walk, run, jump, swing tools, cast, `/sit`, `/wave`, `/cheer`,
      sit on a chair. `body doll` to compare with the Scholar.
- [ ] **Colors first:** does the 3D body's blue match the world's look? If it's too
      dark or washed out, try `body colors as_is`, `srgb`, `linear` and note which.
- [ ] `body step 12` vs `body smooth`: hand-drawn feel or fluid?
- [ ] `body detail 1` to `4` (2 is the default, the detailed art size).
- [ ] `body bands 2` vs `3`, `body trim 0`, `body turn 0` / `30`.
- [ ] `body style model` (the default): the rigged placeholder posed by its bones.
- [ ] Your own model: follow [3d-character.md](3d-character.md), export to
      `assets/body3d/scholar.glb`, `body 3d`.

**Phase 21: Dark Forest ground and more (branch phase-21-dark-forest-blocks)**
New worlds only for the ground (old chunks keep their blocks). `tp dark` gets you there.
- [ ] Dark Forest Dirt, Stone, Grass and walls under the Dark Forest, down to the bottom,
      with wobbly, mixed edges. Are the colors right (`tools/make_dark_forest_terrain.py`)?
- [ ] The dark backdrop and Forest Spirits follow the ground you're in: dig out of it,
      or build a Dark Forest Stone room in the normal forest.
- [ ] Grass spreads onto Dark Forest Dirt as blue-black grass; seeds work on it.
- [ ] Stone Bricks and Dark Forest Stone Bricks at a Furnace (2 stone each).
- [ ] Forest Spirit Pendant (Spell Weaving Table: 1 Spirit Core, 10 Magic Essence, 10 Iron Bars):
      two summoned spirits, hitting 20% harder. Yours are darker blue.
- [ ] Spirit lights glide smoothly; Light Orb too.
- [ ] Hold the mouse button with Chain Spark in hand, or hold its quick key: keeps casting.
- [ ] Bound: 48 tiles/s ahead, a low arc; pull back to slow down.
- [ ] No trees hanging over drops; trunks lean a little, some mirrored.
- [ ] Health and mana show current/total (108/120). Only one of each accessory.
- [ ] Forest Spirits (wild and yours) always glow, brighter while charging and shooting.
- [ ] No clay under the Dark Forest.

**Phase 22: summons (branch phase-22-summons)**
- [ ] A Forest Spirit Core shows Learn: Summon Forest Spirit (core + 5 Magic Essence);
      its Spell Page teaches it on a left click, anywhere.
- [ ] Slimes rarely drop a Slime Core (1 in 40) or Spell Page: Summon Slime (1 in 100).
      `give slime_core` to test quickly.
- [ ] Summon Slime: your slime (gold cross) goes straight for enemies (aimed hops, slides
      into them up close) and hits them, stays
      near you otherwise. Evolve at the Empower tab: it's a Blue Slime next cast.
- [ ] With the Pendant: a slime and a spirit together.

**Phase 119b: Timber Frame Wall (branch phase-119b-timber-wall)**
- [ ] The Timber Frame Wall is square plaster panels framed by wooden posts and rails, no
      boards in the middle.

**Phase 119: building blocks (branch phase-119-building-blocks)**
- [ ] Workbench, Building tab: Wood Paneling, Wood Paneling (Horizontal), Wood Shingles
      (1 wood makes 4), Fieldstone (1 stone makes 4), Wattle and Daub (a clay and a wood
      make 4). Place each; right click places the walls (Wattle and Daub: either click).
- [ ] Shingles shaped into slopes with the Shaping Spell make a roof.
- [ ] A log wall next to another wall or a block: its end has a thin dark outline with
      rounded log corners; with nothing beside it, the logs still stick out round.
- [ ] A row (or two) of X Braces makes a lattice; their arms run into posts, cross beams
      and blocks at the ends.
- [ ] Braces running into rock never draw over the rock.

**Phase 118: reinforced beams (branch phase-118-reinforced-beams)**
- [ ] Workbench: Beam, Cross Beam, Diagonal Beam, Shallow Beam, Steep Beam, X Brace (2 from
      a wood) and their Reinforced versions (Darkwood Workbench, 4 wood + 1 iron bar make 4).
- [ ] Face left and place a brace: it rises to the left; face right: to the right. Runs
      still join.
- [ ] Reinforced runs: an iron band every third tile, iron plates on free ends. New icons.
- [ ] Your prologue's old Left diagonals still show.

**Phase 117c: beam sets and angles (branch phase-117c-beam-sets)**
- [ ] Workbench: Beam, Cross Beam, Diagonal Beam (and Left), Shallow Beam (and Left),
      Steep Beam (and Left), X Brace, and the same nine as Rough. 2 from a wood each.
- [ ] Shallow and Steep beams cover two tiles; a run of them up a slope is one brace, and
      their ends tuck into posts, cross beams and rock.
- [ ] Two 45 degree braces meeting at a peak: put an X Brace at the peak.
- [ ] The Capped beams are gone (the palette keeps their spots empty).

**Phase 117b: timber beams (branch phase-117b-timber-beams)**
- [ ] Beams are thick and dark (Valheim): posts and cross beams meet with no gap, braces
      tuck behind posts and cross beams and into blocks, free ends are beveled with nails.
- [ ] The Capped set (Workbench, 2 from a wood): the lighter, thinner look with end caps;
      joins the same way. Mixing both sets works.
- [ ] Your prologue's beams now show the thick look; the palette has the Capped ones too.

**Phase 117: depth layers (branch phase-117-depth-layers)**
- [ ] F3: the "depth" line reads Surface near spawn, then Underground a few tiles below
      sea level, Caverns about 60 below (and "N above / below").
- [ ] Dig a room underground and take out its back walls (or open a natural cave without
      walls), with a torch: behind it, a brown rock backdrop; deeper, in the Caverns, a
      darker blue-grey one. No sky or hills showing underground.
- [ ] In a hill or mountain above sea level, tunnel in and remove the back walls: sunlight
      and sky come in (it's still the Surface layer).
- [ ] The surface, the ocean and the Dark Forest look as before.

**Phase 116: editing the prologue in game (branch phase-116-prologue-editor)**
- [ ] Commit or stash your own prologue changes first (in case you want to undo a save).
- [ ] Dev, Prologue, then console `prologueedit`: orange EDITING line, flying, dev kit;
      blocks outside the orange areas now break and place.
- [ ] Build something (blocks, a Timber Frame Wall, beams, a crate, some water), then
      `prologuesave`: it prints counts. In Godot, reload the scene: your build is painted
      there, furniture as PrologueObject nodes; areas, trees and Spawn unchanged.
- [ ] Press F6: the prologue rebuilds with your build, still in edit mode.
- [ ] `prologueedit` again: protection is back.
- [ ] `git diff scenes/prologue/prologue.tscn` after a save with no changes: only small
      differences (no repainting of everything).

**Phase 115e: playtest fixes (branch phase-115e-playtest-fixes)**
- [ ] A ravine or a shaft open to the sky, even with its natural back walls: light comes
      down it and fades gradually over many tiles (like Terraria), not within a few.
- [ ] A cave with rock above it (covered) still goes dark quickly past its entrance.
- [ ] Stand in or above a ravine, then move down a little: the ravine's light doesn't
      suddenly drop (the light now counts sunlight from above the screen).
- [ ] Near the ocean, fly up and down past the sea surface: the water's light stays steady.
- [ ] Beams: place a column of Beams (caps top and bottom), a row of Cross Beams (caps
      left and right), a run of Diagonal Beams (one solid brace, no pinching where tiles
      meet). Where a beam touches a block or another beam, no cap: it runs into it.
- [ ] Timber Frame Wall: Workbench, 1 wood makes 4. Left or right click places it. Posts,
      rails, plain plaster panels and boards below.
- [ ] New character: no Command spell, middle mouse empty. Learn Summon Slime (or Animate
      Weapon): Command is learned and goes on the middle mouse. Old characters keep it.
- [ ] Prologue (Dev, Prologue): no Command spell.
- [ ] World with hunger off: no hunger bar; thirst off: no thirst bar; the panel shrinks.
- [ ] New world: the spawn pond is a real pond now, about 24 wide and 6 deep.

**Phase 115d: no light from back walls (branch phase-115d-no-wall-glow)**
- [ ] A sealed room with back walls above ground is dark by day without torches; light
      comes in through a door, a gap or a broken back wall; torches light it as before.

**Phase 115c: walled caves dark again (branch phase-115c-walled-light)**
- [ ] Prologue and real worlds: tunnels and caves with back walls near the surface are
      dark without torches (no glow); a house with back walls above ground is still dimly
      lit by day; breaking a back wall near the surface still lets sunlight in.

**Phase 115b: prologue sky line (branch phase-115b-prologue-sky-line)**
- [ ] The air under your cliff's overhang is sky and sunlit (no shaded gradient).
- [ ] Optional: add a Marker2D named GroundLine to the prologue scene to move the line.

**Phase 115: sunlight through open air (branch phase-115-sky-light)**
- [ ] Prologue: the air under the left cliff's overhang shows the sky and is lit (no
      black area); the mine with its back walls stays shaded.
- [ ] A real world: dig into a hillside, then remove the back walls of the hole: sunlight
      comes in and you see the sky. Leave the walls: it stays dark like a cave.
- [ ] Deeper than about 20 tiles below the ground, removing walls doesn't light it.
- [ ] A house with back walls stays dark inside by day (no change).

**Phase 114c: F6 error fix (branch phase-114c-prologue-f6-fix)**
- [ ] F6 in the running prologue: no "set_input_as_handled on a null value" error in the
      Debugger.

**Phase 114b: prologue F6 and kit (branch phase-114b-prologue-reload)**
- [ ] Main menu, Dev, Prologue: you have a new character's things (Copper Dagger, the
      gathering spells), not the dev hotbar.
- [ ] With the prologue running, change something in prologue.tscn in the editor, save,
      press F6 in the game: the change shows, and you're where you stood.

**Phase 114: the prologue scene (branch phase-114-prologue-editor)**
- [ ] Main menu, Dev, Prologue (or console `prologue`): you wake in a ravine by a pond,
      a cliff on the left; the camp to the right (crates, barrel, campfire, table, chair,
      four pines); 9:00 and the clock doesn't move; no hunger or thirst drain.
- [ ] Walk right: the mine entrance with beams, the workshop (Spell Weaving Table,
      bookshelf, Workbench, torches), the rubble (stone) and the passage down to the
      fight cavern and portal chamber. Journal notes at the camp, the mine, the workshop
      and the rubble.
- [ ] Nothing breaks except the rubble (and the copper over it) and the four pines; you
      can't place blocks, walls or furniture anywhere (only Phase 115 will let you through).
- [ ] Die after the checkpoint at the top of the passage (console `kill`): you come back
      there, not at the pond.
- [ ] In the Godot editor: open scenes/prologue/prologue.tscn, paint some Blocks, move a
      piece in Objects, resize an Area, save, run the prologue: your change is there.
- [ ] Beams in a normal world: craft them at a Workbench (2 from a wood), place them,
      walk through them.

**Phase 113: the first day (branch phase-113-first-day)**
- [ ] Make a new character and a new world: hunger and thirst start at 60; after a
      moment a journal note appears at the top ("Where am I?...") and then a second one.
- [ ] A small pond is within a short walk (about 42 to 70 tiles) of spawn; walking near it
      writes "Water! I should drink while I can."
- [ ] The buff row: with hunger and thirst above 75 a Well Fed icon (hover: +15% mana
      regen); under 25 a red Hungry or Thirsty icon; at 0 Starving or Parched. Console
      `hunger 10`, `thirst 10`, `hunger 100` to check. Mining is slower and spells weaker
      while hungry (try a tree or the dummy).
- [ ] Late on the first day: "It'll be dark soon..."; at night "Night..."; the next
      morning "I made it through the night...". Each only once.
- [ ] O opens the Catalog's Journal tab with every line and its time; O again closes it.
- [ ] Pause, Settings: "Journal notes on screen" off: no notes (the journal still fills).
- [ ] Forest by day: few slimes (at most 2 around); at night as many as before.
- [ ] World options with hunger and thirst off: no tier icons, no food and water lines.
- [ ] An old character: no journal start, hunger and thirst as saved.
- [ ] Console `journal`, `journal night`, `journal reset`.

**Phase 112: Starbound's water (branch phase-112-starbound-water)**
- [ ] Water Test World, `plugs`: rig 2 (lake over caves) drains down through the caves
      and fills them; no water vanishes.
- [ ] Rig 9 (U-tube): after the plug opens, the right shaft fills slowly from the bottom
      until both sides are about level.
- [ ] Dig a shaft up from a flooded cave under a lake: water slowly climbs it, up to about
      the lake's level, not higher.
- [ ] Rig 3 (waterfall): a thin stream runs down the wall into the pool, no sideways
      stripes in the air.
- [ ] Rig 6 (salt meets fresh): the salt slides under the fresh water; they end as two
      layers (salt below), not mixed.
- [ ] Rig 8 (flood tank): the tank drops as one body and settles into a level pool.
- [ ] Pour a bucket on flat ground: it spreads out into a thin layer within seconds.
- [ ] Still water stops moving (F3 "water" line: active count drops back toward 0).
- [ ] The ocean on a real world: FPS like before; dig under the sea floor: the tunnel
      floods.
- [ ] Console `watertune`: lists the values; `watertune climb 0.3` climbs faster;
      `watertune lateral 0.1` levels slower.
- [ ] `pourpixels`, `waterspeed`, `waterfix` are gone (unknown command).

**Phase 111: falling water as drops (branch phase-111-falling-pixels; drops removed in 112, skip)**
- [ ] Water Test World, `plugs` (or pull each lever): every rig's falling water comes down
      as droplets, not tiles. The waterfall (rig 3) arcs out from the wall and lands in a
      clean pool at the bottom.
- [ ] Pools fill and drain smoothly: the surface rises and sinks instead of stepping a
      tile at a time.
- [ ] Rig 8 (flood tank): the whole tank rains down and ends as a level pool; FPS stays
      playable (it's the worst case, about 20000 drops).
- [ ] Splashes where a fast stream hits water.
- [ ] Mine the side of a pond on a real world: it pours out as droplets and the water
      ends level below; nothing vanishes.
- [ ] Swim under a stream: the drops don't count as water (no swimming in the air).
- [ ] Save and quit while water is falling, reload: the water is in tiles where the drops
      were, none lost.
- [ ] `pourpixels off`: falling water is tiles again (the old way); `pourpixels on` back.
- [ ] The ocean on a real world: no FPS change from before.
- [ ] The `cellwater` command is gone (pixel water removed); the old 107 to 110b items
      below no longer apply.

**Phase 110: pixel water rules (branch phase-110-pixel-water-rules, dev only)**
- [ ] Water Test World, `cellwater world`, `plugs`: streams pour as connected streams
      with some spray (no stripes); the waterfall shoots out of its hole and arcs into
      spray; the flood tank drops as one block; rooms fill evenly; lakes drop flat.
- [ ] Rig 9 (U-tube): the right shaft stays dry; `cellwater climb on` evens them out.
- [ ] `rigfilm 0 /tmp/rigs` (console) makes filmstrips of every rig if you want to compare.

**Phase 106b: water flow drawn (branch phase-106b-water-drawing)**
- [ ] Normal water: dig a room under or beside a lake and open it: you see the water pour
      in as it happens, and the lake's surface drops; no undrawn water, no leftover water.

**Phase 108c: weight (branch phase-108c-water-weight, dev only)**
- [ ] `cellwater world` in the deep: dig a tunnel sideways off the sea: water pours in as
      a jet and fills it to its ceiling in a few seconds. A shaft dug up stays dry.
- [ ] Water Test World, `cellwater world`, `plugs`: the ocean's dry cave pours full
      (no instant fill); salt meets fresh mixes over time instead of flipping at once.
- [ ] Lakes and the flood tank pour out of holes faster than before, then go still.

**Phase 108b: the sea fills openings (branch phase-108b-sea-fills, dev only)**
- [ ] `cellwater world` by the ocean, dig a tunnel sideways off the sea floor: it fills
      quickly, right up to its ceiling.
- [ ] Dig a shaft up from a flooded sea cave: it stays dry.
- [ ] Pour fresh water (a bucket or bottle won't work yet: use `water 4 4` at the cursor
      over the sea, before turning pixel water on, or mine into a lake that drains in):
      it blends in, the sea stays at its level.
- [ ] Fly far and back: changed spots kept, memory (F3 mem) grows much less than before.
- [ ] `cellwater world off`: the F3 "cell water" line disappears.

**Phase 109: ocean frame drops (branch phase-109-ocean-perf)**
- [ ] Stand at the same ocean spot as before (pixel water off): FPS steadier, F3
      "frame ... >50ms" barely climbs, "chunk generate (main)" stays low.
- [ ] Fly fast over land and sea: the map (N) still fills in around where you went.
- [ ] Kelp and seagrass sway like before; cut kelp disappears and regrows.
- [ ] No "unknown item 'dev_...'" warnings when your character loads.

**Phase 108: pixel water on real worlds (branch phase-108-pixel-water-world, dev only)**
- [ ] A fresh world, at the ocean: console `cellwater world`. A short hitch, then the sea
      is pixels. F3 "cell water" starts with WORLD.
- [ ] Dig a channel from the beach into the sea, breach a cave under the sea floor, bomb
      the sea floor: the water pours in and the sea stays full. Watch F3 step ms and FPS.
- [ ] Swim: you float and lose breath in the pixel water like before.
- [ ] Fly far left or right and back: the water you changed is still as you left it.
- [ ] `cellwater world off` (or reload the world): the tile water is back, unchanged.
- [ ] Known: buckets, bottles, siphon, rain, fish and splashes don't see the pixels yet.

**Phase 107b: pressure for the pixel water (branch phase-107b-cell-water-pressure, dev only)**
- [ ] Water Test World, `cellwater` by the lake over caves, pull the lever: the caves
      fill much faster than before, and settle flat.
- [ ] `cellwater climb on`, then dig a shaft up from a flooded cave: water follows up to
      the lake's level. `cellwater climb off`: it stays at the cave.
- [ ] `cellwater pressure 0` turns pressure off (compare), `cellwater pressure 60` is faster.
- [ ] F3 "cell water" shows how many cells pressure moved and the step ms.

**Phase 107: pixel water prototype (branch phase-107-cell-water-prototype, dev only)**
- [ ] Water Test World, stand by a rig, console `cellwater` (or `cellwater 160 100` for a
      bigger box): the tile water in the box turns into pixel water. Pull the rig's lever.
- [ ] Watch it pour: pixel-level streams, splash spread, salt sinking under fresh.
- [ ] F3 "cell water": step ms stays under a few ms with a big flood moving.
- [ ] `cellwater off` ends it (the water in the box is gone). Not saved; no swimming in it.

**Phase 106: water rework (branch phase-106-water-rework)**
- [ ] Water Test World, Flood tank lever: the tank drops as one body (no stripes), FPS stays up (F3 "water ... step" a few ms).
- [ ] Waterfall rig lever: the jet arcs out of the window and splashes, then falls.
- [ ] Salt meets fresh: the fresh basin is filled to its floor now.
- [ ] Ocean: if the animated line is still there, F3 open and tell Claude the tile (F3 "tile") it's on.

**Phase 105b: wiring fixes (branch phase-105b-wiring-fixes)**
- [ ] Water Test World: every Lever is easy to see (tall copper handle, red knob) and never hidden by a rock.
- [ ] Wrench: press, drag, let go: the run shows first in two straight legs, then lays copper wire (thick now); right button drag takes it up.

**Phase 105: wiring (branch phase-105-wiring)**
- [ ] Water Test World: a Lever beside each rig; flip it and the glass plug goes dim and lets the water through; flip again and it's solid.
- [ ] Hold the Wrench (`give wrench`, `give wire 50`): wire shows; left click and drag lays copper wire, right click takes it up (wire comes back).
- [ ] `give actuator 10`: put one on a block, wire it to a Lever or Button (`give lever`, `give button`), fire it: the block toggles. Walk and swim through it while it's off.
- [ ] Mine an inactive block: it and its actuator drop. You can't place a block into an inactive tile.
- [ ] Save, quit and reload: wiring and inactive blocks are still there.

**Phase 104b: slower water, test world cheats (branch phase-104b-test-world-perks)**
- [ ] Water Test World: you start with no damage, infinite mana, no enemies, unlimited reach.
- [ ] Waterfall rig: the jet arcs and falls instead of shooting across. Try `waterspeed 1 1` and `2 2` too if it's off.

**Phase 104: Water Test World (branch phase-104-water-test-world)**
- [ ] Main menu (debug build): Water Test World. Eight labeled rigs; glass plugs.
- [ ] Mine each plug and watch: sideways flood, down through caves, waterfall, terraces, salt under fresh, ocean caves, the big flood (F3 for FPS).
- [ ] Console `plugs` opens them all; `watertest 42` twice gives the same layout, `watertest` a new one.
- [ ] The ocean rig: any lines across the water at the same depth (the chunk seam bug)?

**Phase 103: flowing pixels (branch phase-103-flow-pixels)**
- [ ] Break into a cave from a lake, drop a lot of water (`water 10 6`) over a ledge: pixels cascade down with the falls and skip along the front as it spreads.
- [ ] A calm lake makes no pixels; a draining one does.
- [ ] Too thin or too busy: `WaterFx` `flow_units_per_pixel` (lower = more), `flow_per_tile`, `flow_per_step`; speeds `flow_fall_speed`, `flow_side_speed`.
- [ ] FPS with a big flood on screen (F3).

**Phase 102b: water lag, sway (branch phase-102b-water-lag)**
- [ ] Fill a big area at once (F3 open): no lag spike from the droplets.
- [ ] Ripples settle in about a second instead of swaying back and forth.

**Phase 102: voxel-looking water (branch phase-102-water-pixels)**
- [ ] Break into a cave from under a lake, and dig a shaft beside one: the water rushes in as streams breaking into pixels at their sides, not falling blocks.
- [ ] Where a stream lands in a pool the surface churns, and droplets splash out sideways.
- [ ] Jump into a pond, wade along it, jump out: the surface sloshes and settles flat.
- [ ] Console `ripple 60` at the cursor on a pool; tweak `WaterRipples` and the shader's `pour_ragged` / `pour_gaps` if it's too much or too little.
- [ ] FPS steady with a big waterfall and a lot of sloshing (F3).

**Phase 101: Floating Crossbow (branch phase-101-floating-crossbow)**
- [ ] Workbench, Items tab: Rope (2 Wood = 3), Wooden Crossbow (8 Wood, 2 Rope), Wooden Bolts (1 Wood, 1 Stone = 10).
- [ ] Hold the crossbow and left click: a bolt flies at the cursor (one used), about one a second; with none left it says "No Wooden Bolts". Bolts that hit a block sometimes drop back.
- [ ] Learn Floating Crossbow (`learn floating_crossbow`), select the crossbow and cast it (a quick key works): it floats over your shoulder and aims at the cursor; left click fires. Switching slots ends it.
- [ ] Ranks (`give magic_essence 50`, Spell Weaving Table): Reload Speed, Shot Speed, Shot Power, then Piercing (through enemies), Multishot (2 then 3 bolts for one), Homing (curves onto enemies).

**Phase 96b: spell review (branch phase-96b-spell-review)**
- [ ] Spark, Arcane Bolt, Arrow Shot, Abyssal Water Bolt in the open: they fly off the screen instead of stopping halfway.
- [ ] Arrow Shot with Homing (Empower, Spell Weaving Table): arrows curve onto nearby enemies, harder each rank, and bend round a corner to one behind a wall.
- [ ] Abyssal Water Bolt (`give tome_abyssal_water_bolt`): goes through a row of slimes hitting each; a soft teal light moves with it in a dark cave.
- [ ] Familiar and Summon Forest Spirit shoot enemies across the screen (not behind rock).
- [ ] Dancing Daggers cast from a quick key (Z, X, C...) with a dagger selected: it floats and throws. Note: it's tier 2, so a starting spellbook says "Too powerful".

**Phase 100: water detail (branch phase-100-water-fx)**
- [ ] Dig a shaft beside a lake and break through: droplets fall beside the stream and splash up where it lands.
- [ ] Still water has a faint moving shimmer; falls have streaks running down. Too much or too little: the shader uniforms in `water.gdshader`, rates in `WaterFx`.
- [ ] FPS steady with a big waterfall on screen (F3).

**Phase 99c: Terraria-style moving lights (branch phase-99c-terraria-lights)**
- [ ] Mining Spell in a dark cave: the blocks you'd mine glow softly in a square; no circle at the cursor; the floating pickaxe and axe glow faintly.
- [ ] Held torch, Light Orb, Wisp, Floating Torch: shorter reach, follow exactly, bend round corners, fade a couple of blocks into rock.
- [ ] Glowcaps: a faint blue tint, no circle through the rock under them.
- [ ] Too dim or too bright overall: `LightMap.light_strength` (moving lights), or the radii in the .tres files.

**Phase 98b: water speed, sea pop-in (branch phase-98b-water-speed)**
- [ ] Console `waterspeed 1 1`, `waterspeed 1 2`, `waterspeed 2 2`, `waterspeed 4 3` (now): dig the same tunnel off a lake each time; tell Claude which feels right.
- [ ] Fly across the ocean at top speed: no patches without water.

**Phase 99b: sea plants behind the water (branch phase-99b-plants-behind-water)**
- [ ] Seagrass and kelp look underwater the same way you do; kelp above the surface looks normal.

**Phase 99: lighting in two layers (branch phase-99-lighting)**
- [ ] Hold a torch, cast Light Orb and Wisps, aim the Mining Spell: each light moves exactly with its item, no lag.
- [ ] Light from a held torch is dimmed by walls between it and the room beyond.
- [ ] F3: "light rebuild" runs only when blocks change and takes a few ms; FPS steadier, especially on the sea floor.
- [ ] Day to night still fades smoothly; placed torches look as before.

**Phase 98: Terraria's water flow (branch phase-98-terraria-water)**
- [ ] Break into a lake: water rushes in and the surface goes flat right away, no jitter or sway.
- [ ] Long tunnels off a lake or the ocean fill fast and all the way.
- [ ] A bucket on flat ground: an even layer. Waterfalls: streams and sheets.
- [ ] F3 "water": active tiles drop to 0 soon after things settle.
- [ ] Tunables on VoxelLayer: `water_passes` (speed, 1 to 8), `water_reach` (1 to 3).

**Phase 97f: kelp FPS, surface flicker (branch phase-97f-water-fixes)**
- [ ] Standing among kelp on the sea floor: FPS stays up.
- [ ] Lake surfaces: no tall flickering columns.
- [ ] F3 FPS line also shows physics time.

**Phase 97e: water drawn like Terraria (branch phase-97e-water-gpu)**
- [ ] Fly fast into, across and down through the ocean: water is always there, no dark patches, no lag from it.
- [ ] Lakes, waterfalls, buckets look as before (flat rows, sheets, surface line), minus the grain.
- [ ] Water against rock: no gaps at the rounded rock corners.
- [ ] Sand dropped into water still shows over it.

**Phase 97d: calm surfaces (branch phase-97d-water-calm)**
- [ ] Break into a lake: once it evens out nothing zips along the surface and it ends flat.

**Phase 97c: water painting speed (branch phase-97c-water-perf)**
- [ ] Fly into and across the ocean: no lag spikes, no dark patches left unpainted.
- [ ] Break into a big lake and let it slosh and even out: FPS stays up.
- [ ] F3 "water" line: paint ms stays low; "waiting" goes back to 0 quickly.
- [ ] The water looks the same as 97b (grain, surface line, sheets).

**Phase 97b: level water, new look (branch phase-97b-water-level)**
- [ ] Lakes and pools end dead flat, even very wide ones; no slant after big digging.
- [ ] A long tunnel off a lake or the ocean fills right to its ceiling (no notches along the top).
- [ ] A bucket on flat ground: one even thin layer, no dashes.
- [ ] Waterfalls: a thin stream from a small leak, a solid sheet from a wide one (no checkerboard or dots).
- [ ] No lighter squares inside pools or along their floors.
- [ ] The ocean (and salt water) is a lighter blue green; salt poured into a pond shows as a band at the bottom.
- [ ] Make a new world, dig near a pond and the ocean, save, quit, reload: the pond and the ocean are still full.
- [ ] Too grainy or too flat? `water_grain` on VoxelLayer (0 to 1).

**Phase 97: water rework (branch phase-97-water-rework)**
- [ ] Dig a long tunnel off the bottom of a lake: the water rushes in as a body, then settles flat.
- [ ] A bucket of water on flat ground spreads into a thin layer; a few drops gather into a puddle, not specks everywhere.
- [ ] Dig a room up into rock from under water: it stays dry.
- [ ] Dig caves next to the ocean: they flood and the ocean stays full (it never runs out). A lake drained into a cave goes down.
- [ ] Pour salt water (Siphon or bucket) into a fresh pond: it sinks to the bottom; the top is still fresh (fill a bottle from the top).
- [ ] Load a world beside water: it's there on the first frame, no filling in.
- [ ] F3 "water" line: active tiles and step time stay low once water settles. `voxnative off` runs the GDScript step to compare.
- [ ] Old worlds: their lakes and the water you moved are still there.

**Phase 85d: load times (branch phase-85d-load-times)**
- [ ] Load your Testing world where you left off at the ocean: much faster than before.
- [ ] F3 has a "load" line (after the first second); console `loadtimes` lists each part. Send it to Claude if a load feels slow.

**Phase 96: new spells (branch phase-96-new-spells)**
- [ ] Console `learn arrow_shot` (and the others) or the Spell Weaving Table; `give tome_abyssal_water_bolt`.
- [ ] Arrow Shot: a fast green arrow, straight; Empower shows Swift and Rapid.
- [ ] Tome of Abyssal Water Bolt: hold it and click: a glowing aquamarine bolt (glows in caves).
- [ ] Air Bubble: a sphere around you; in water you swim fast in any direction, don't sink, don't lose breath. On land: nothing.
- [ ] Animate Weapon (dagger or sword selected, cast from a quick slot): it floats off and strikes enemies near you; its slot is dimmed and can't swing; moving it out of the slot ends it.
- [ ] Dancing Daggers (dagger selected): left click throws it and it comes back; switching slots ends it. Buy Whirl: right click spins it at the cursor. Afterimages: copies juggle.

**Phase 85c: Terraria-style water (branch phase-85c-terraria-water)**
- [ ] Dig a tunnel sideways into rock from under water: it fills all the way in.
- [ ] From inside that tunnel, dig up into the rock: the room above stays dry, with a flat water line at the opening.
- [ ] Dig a space open to the water along its side (like the diagonal cut earlier): it fills, like Terraria.
- [ ] No diagonal staircase edges where water meets air; edges are flat.
- [ ] Mine under a shelf with open water past its ends: the air works out and up; no slivers left.
- [ ] Water that won't fall into open space below it: console `waterfix kinds`, then `waterfix wake`; tell Claude which one fixed it.

**Phase 85b: air pockets, faster loads (branch phase-85b-air-pockets)**
- [ ] F3 has a "water" line: it should say native. Console `voxnative off` / `on` switches to compare.
- [ ] Mine under a sloped or stepped ceiling under water: the air climbs to the top in one pocket, no slivers under each step.
- [ ] Under a shelf with open water past its ends, the air goes out around it and up to the surface.
- [ ] No scattered thin lines of air; pockets bigger than a few cells stay to breathe in.
- [ ] Loading your Testing world: faster than this morning; the water in view is there from the first frame.

**Phase 94: native water, bubbles, fair turns (branch phase-94-native-water)**
- [ ] F3 / `--perf` shows "voxel step native": the C++ step is running (if it says just "voxel step", tell Claude).
- [ ] Mine a block under water: the hole fills right away and the air pops up as one pocket under the ceiling (or the surface), no stripes trickling up.
- [ ] Clay Bucket into a dry cave and Bombs next to water: water spreads flat, no staircase slopes.
- [ ] Lots of water moving (several Bombs by a lake): nothing freezes mid-fill.
- [ ] Ocean and the Deep still smooth; water saves and loads as before.
- [ ] Compare: set VoxelLayer `use_native` off in the inspector (or tell Claude): same behavior, slower.

**Phase 93: inventory buttons (branch phase-93-inventory-buttons)**
- [ ] Craft, Equip, Spells, Catalog stack in a narrow column with small gaps; coin bag and trash under them.
- [ ] Each button still opens its window and lights up while it's open.

**Phase 92: inventory in the new UI style (branch phase-92-inventory-ui)**
- [ ] Hotbar and open inventory: navy panel with the gold frame, every cell a slot; the selected one glows gold, hover blue.
- [ ] Coin bag is a slot left of the trash (right of the hotbar when closed); click opens the pouch, one slot per coin, under the inventory's right end (bag turns gold); click again closes.
- [ ] Craft, Equip, Spells and Catalog buttons are smaller with smaller text; still easy to read and click.
- [ ] Trash (bottom right) shows the new bin; throwing something in shows the item instead.
- [ ] Craft, Equip, Spells, Catalog buttons light up while their window is open.

**Phase 91: nicer UI (branch phase-91-ui)**
- [ ] Windows, slots and buttons are the new navy and gold look, crisp, in game and in
      the menus. Hover and selected slots glow.
- [ ] The Alchemist's Bench recipe book is still readable (dark text on parchment).

**Phase 90: biome backdrops, Dark Forest colors (branch phase-90-biome-looks)**
- [ ] Walk into the Dark Forest: its own misty backdrop of tall trees fades in (console
      `tp dark`).
- [ ] At the ocean: the horizon sits on the sea; dive in: under the surface you see light
      shafts, and rocks and kelp at the bottom of the screen.
- [ ] Dark Forest trees are blue-teal, its stone black-grey-blue.

**Phase 89: caves (branch phase-89-caves)** (new world)
- [ ] More cave entrances; tunnels go on, wind and join; small caves near the top;
      bigger caverns deeper. Tunnels are tall enough to walk through mostly.
- [ ] Tunnels don't all end by bending upward.

**Phase 88: lakes, ponds, shorelines (branch phase-88-lakes-shores)** (new world)
- [ ] Lakes are big (80 to 200 wide); ponds range from puddles to big ponds.
- [ ] Banks slope down to the water: no cliffs at the edge of lakes or ponds.
- [ ] Some pools have sand beds, some dirt.
- [ ] The beach rises smoothly into the land (no cliff right at the sand).
- [ ] No thin rock strips floating in the Deep's water.

**Phase 87: rain (branch phase-87-rain)**
- [ ] `rain on`: walk or fly sideways, you move through the rain (it doesn't slide
      with you).
- [ ] `rain` shows in-game hours left; showers are mostly short, sometimes hours long
      (`rain on 6` for a long one).

**Phase 86: salt water fixes, creatures in water (branch phase-86-water-creatures)**
- [ ] Crabs on the beach and fish in the sea spawn again. No slimes appear under water.
- [ ] Siphon Liquid draws salt water from the sea ("Salt water 40 / 256") and pours it
      out; with salt water in it, it won't take fresh water and won't pour into a barrel.
- [ ] A slime in a pond sits at the surface with a soft bob and little hops, no jitter.
- [ ] Fish swim mid-water, not along the bottom, and turn off walls smoothly.

**Phase 85: ocean lag (branch phase-85-ocean-lag)**
- [ ] Swim across the ocean and down into the Deep (console `tp ocean`, `tp deep`):
      no stutter. F3 shows frame times.
- [ ] Water still looks right everywhere (far shores may fill in a moment after they
      come on screen).
- [ ] Pour a Clay Bucket into a dry cave: the water flows as before.

**Phase 84: message log (branch phase-84-message-log)**
- [ ] Catalog (J) has a fourth tab, Log. Unlock a recipe (pick up Clay, Sand...): it's
      listed at the top with the day and time. Learn a spell: "Learned: ...".
- [ ] The search box filters the log. Quit and come back: the log is still there.

**Phase 83: blocks vs walls, whole-block ores (branch phase-83-walls-ores)**
- [ ] Underground, a dirt block in front of a dirt wall stands out: walls are darker and
      greyer, with a soft shadow under and beside blocks. No outlines.
- [ ] Copper Ore is a whole copper-colored block with glints; Iron Ore a rusty one.
      Their icons match.

**Phase 82: tweaks (branch phase-82-tweaks)**
- [ ] Mining, building and filling reach 2 tiles further.
- [ ] Crafting uses wood in a Lumber Rack up to 24 tiles away.
- [ ] Open a Lumber Rack: Boards on the left, Logs on the right; a log won't go on the left.
- [ ] The Clay Bucket looks like fired clay and moves 4 tiles of water at a time.
- [ ] Catalog drop chances read "1/250 | 0.40%"; the Summon Slime page is that rare.
- [ ] Cooked food: Blueberry Mash +35, Roasted Berries +40, Compote +70, Stew +55.

**Phase 81: salt water, rain, catchers, lakes (branch phase-81-salt-rain-lakes)**
(Make a new world: lakes, ponds and salt water only come with newly generated land.)
- [ ] The sea is a slightly greener water. Right-click it with empty hands: "Too salty to
      drink". Fill a Clay Jug there: "Clay Jug of Salt Water".
- [ ] Campfire (or Furnace, Bottles tab): boil it into a Clay Jug of Water, plus 4 Salt.
- [ ] Find a lake (24 to 60 wide) or a pond: fresh water, drinkable.
- [ ] Console `rain on`: the sky greys, the sun hides, rain streaks fall and stop on roofs;
      none underground. `rain off` ends it.
- [ ] Rain Catcher (Workbench: 12 Wood, 4 Slime, 1 Clay Jug) and Clay Rain Catcher (Furnace:
      20 Clay, 4 Wood): placed under open sky they fill in rain (right click shows how
      full), not under a roof. Fill a bottle from one.
- [ ] A bucket of salt water won't pour into a Liquid Barrel.

**Phase 80: water sips (branch phase-80-water-charges)**
- [ ] A Clay Jug of Water: drink it, +20 thirst, and you still hold "Clay Jug of Water
      (3/4)". Four sips, then the empty jug.
- [ ] Right-click water with the 3/4 jug: back to full. Empty bottles fill as before.
- [ ] Open the inventory, pick up a Glass Vial of Water, right-click a part-drunk jug: one
      sip moves over, the empty vial stays on the mouse.
- [ ] Put your item away (or select an empty slot), right-click water: a sip sound, +20
      thirst.
- [ ] Part-drunk bottles aren't in the Catalog; Water Breathing still needs a full bottle.

**Phase 79: filling bottles, Clay Bucket (branch phase-79-fill-bottles)**
- [ ] Hold empty Glass Vials, right-click a pond: one Glass Vial of Water, and the pond
      loses one cell (barely visible). Shift + right-click: the whole stack.
- [ ] Right-click a Liquid Barrel with water holding a bottle: filled, the barrel shows 1
      less. With no water under the cursor, right click still opens chests.
- [ ] Furnace, Bottles tab: Clay Bucket (5 Clay). Right-click water: a tile of it goes
      away and you hold a Clay Bucket of Water. Left-click somewhere dry: the water pours
      out and you get the bucket back. Pouring into a barrel works too.

**Phase 78: recipe banner, coin bag, fewer coins (branch phase-78-banner-bag-coins)**
- [ ] Get Glass: "New recipes: Alchemist's Bench, Glass Bottle and 4 more" at the top
      middle, held a few seconds, fading out.
- [ ] A coin bag left of the hotbar: hover it for your coins, click it: the inventory
      with the coin pouch under it, on the left. Click again (or the pouch's x): closed.
- [ ] Coins come slower: 1 to 3 Copper a Green Slime, 2 to 5 a Blue, 10 to 20 a Spirit.

**Phase 77: Catalog Entities (branch phase-77-catalog-entities)**
- [ ] The Catalog's second tab is Entities, with Enemies, Bosses, NPCs and Peaceful.
      Slimes and the Forest Spirit under Enemies; fish, crabs and fireflies under
      Peaceful; Bosses and NPCs say "None yet".

**Phase 76: coins (branch phase-76-coins)**
- [ ] Kill slimes: Copper Coins pop out and fly to you even with a full inventory. They
      go in the coin pouch under the inventory (bottom right), not in your slots.
- [ ] 100 Copper turn into 1 Silver by themselves (`give copper_coin 250` to check).
- [ ] Click the pouch's header: it folds to one line ("Coins: 2s 50c"); again unfolds.
- [ ] Click a coin: one on the mouse (Shift: all of them). Click the pouch: back in.

**Phase 75: Floating Torch (branch phase-75-floating-torch)**
- [ ] Spell Weaving Table, Learn: Floating Torch (10 Torches, 5 Paper, 2 Magic Essence).
- [ ] Cast it at night: a little torch bobs beside your head and lights the way, 5 min.
      A Light Orb can be out at the same time.
- [ ] Empower: Brighter (3 ranks) and Kindled (2 ranks for 7.5 and 10 min; the
      expensive 3rd: it never goes out).
- [ ] Slimes drop Magic Essence now and then (1 in 10); Green Slimes rarely drop the
      Floating Torch's page.

**Phase 74: Catalog creatures (branch phase-74-catalog-creatures)**
- [ ] The Catalog's second tab is Creatures: enemies first, then fish, crabs, fireflies.
      Each page says Hostile or Passive.

**Phase 73: Command and the middle mouse slot (branch phase-73-command-spell)**
- [ ] The quick bar has "Mid" (middle mouse) with Command in it; so does the Equipment
      window (Z X C Mid).
- [ ] Summon your slime near two enemies; middle click the farther one: "Target!", a red
      reticle over it, and the slime goes for it. Middle click empty ground: back to the
      nearest.
- [ ] Put another spell on Mid: middle click casts it.

**Phase 72: tweaks (branch phase-72-tweaks)**
- [ ] Ctrl + Shift + R takes the Shaping Spell (Alt + R no longer does).
- [ ] Trees drop a few more Logs (3 to 5).
- [ ] Your slime ignores fish and crabs. Hit a fish: the slime dives after it.

**Phase 71: station tabs (branch phase-71-crafting-tabs)**
- [ ] Workbench: Stations, Furniture, Storage, Building, Items. Each makes sense?
- [ ] Hand recipes (Campfire, Torch, Wood, Platforms, bottles of water) are at the
      Workbench too.
- [ ] Furnace: Smelting, Bottles, Bricks. Copper Anvil: Weapons, Armor.

**Phase 70: recipes behind their key items (branch phase-70-recipe-unlocks)**
- [ ] A new character: the Workbench lists only recipes made of basics (Wood, Stone...).
- [ ] Get Glass: "New recipe: Alchemist's Bench" (and the Glass bottles at the furnace).
- [ ] Get a Red Cap or a Clay Flask: the Healing Potion shows at the Alchemy Table.

**Phase 69: Upgrade in the title bar (branch phase-69-station-upgrade-button)**
- [ ] A Workbench's window: Upgrade sits in the title bar beside "Tier 1", not in the list.
- [ ] Hover it: Darkwood Workbench, 20 Darkwood and 3 Iron Bars, with how many you have.
- [ ] With them, click it: the window says Tier 2 and the button is gone.

**Phase 68: Catalog drop chances and links (branch phase-68-catalog-drops)**
- [ ] An enemy's page lists each drop with how many and its chance; unseen drops are
      "???" but show their chance.
- [ ] Click a seen drop (blue): its item page opens. On an item's page, "Dropped by"
      lists each enemy with the chance; click one: its enemy page opens.

**Phase 67: the Alchemist's Bench (branch phase-67-alchemists-bench)**
- [ ] Workbench: Alchemist's Bench (16 Wood, 10 Stone, 4 Glass). Place it, right click it.
- [ ] Is it easy to understand without reading anything? The mortar, bowl and bottle
      stand, your ingredients on the right, the card showing what Mix makes.
- [ ] Drag an ingredient: the pieces that take it light up. Shift drags all of it.
      Right click an ingredient to add it; right click the table to take one back.
- [ ] Clay Flask + 2 Red Cap: the card says Healing Potion; Mix makes it.
- [ ] 2 whole Glowcap: Murky Mixture. Grind them first: Mana. 1 whole Glowcap: Glow.
- [ ] 2 ground Duskcap + Clay Flask: "Unknown mix", then Poison Coating and "New recipe";
      it's in Recipes after.
- [ ] Close the window with things on the table: nothing is lost.

**Phase 66: Water Breathing (branch phase-66-water-breathing)**
- [ ] Under water you have 20 s of breath; the status panel grows a breath row with the
      seconds left, and it goes away once your breath is full again.
- [ ] Mine kelp on the sea floor: it drops Kelp (more for taller kelp) and grows back
      after a day.
- [ ] Alchemy Table, Potions: a bottle of water + 2 Kelp makes Water Breathing in each
      bottle (2, 4, 6 or 8 minutes). Drink one: breath never runs out, the row is teal
      with the time left.

**Phase 65: Abyssal Stone and the endless sea (branch phase-65-abyssal-stone)**
- [ ] Dig down through a beach: a dark Abyssal Stone layer under the sand and Hard Sand,
      following the beach's curve and rising near its end to just above sea level; from
      the sea's edge a wall of it goes straight down to the bottom of the world.
- [ ] The ocean is a fifth of the world's width.
- [ ] Nothing breaks it: mining, a Bomb, the Shaping Spell.
- [ ] Drain or bottle a patch of sea: it fills back up over a few seconds while you're near.
- [ ] Swim far out and back, save and reload: the sea is all there, and saving a big
      explored ocean doesn't make the save huge.

**Phase 64: the deep ocean (branch phase-64-the-deep)**
- [ ] The ocean is much wider, its floor sloping to about 220 tiles deep.
- [ ] In the middle, a chasm of open water drops to near the bottom of the world, into a
      big empty arena chamber. It winds side to side, with jagged stretches of wall.
- [ ] Under the sea floor, the Deep: flooded caverns and tunnels, a few bigger empty
      caverns, black without a light (`fullbright` to look around).
- [ ] Sunlight only reaches about 24 tiles down into the sea.

**Phase 63: water on the map (branch phase-63-map-water)**
- [ ] Explore a pond or the ocean, open the map (N): the water shows blue.

**Phase 62: fireflies (branch phase-62-fireflies)**
- [ ] Dark Forest: fireflies drift and blink a few tiles up, glowing (best at night).
- [ ] Workbench: Bug Net (4 Wood, 6 Rope). Swing it at a firefly: caught, a Firefly in
      your bag. A sword just kills it.
- [ ] Workbench: Firefly Lamp (1 Glass Bottle, 3 Fireflies). Place it like a torch (also
      on a tree trunk): green light. Hold it: it lights around you.

**Phase 61: water fixes, critters, torches on trees (branch phase-61-water-fixes)**
- [ ] Wade into water: your legs (and fish, crabs, items) show through it, tinted.
- [ ] Slimes in water float up and bob at the surface, and hop off it.
- [ ] Crabs and fish don't use up the enemy count: slimes still spawn at the beach edge
      and forest with fish around. Fish turn up in ponds (from a little way off).
- [ ] Place sand against a loose sand pile: it keeps working (it used to stop).
- [ ] Torches go on tree trunks (not the canopy); cut the tree and they drop.

**Phase 60: dark caves (branch phase-60-dark-caves)**
- [ ] Deep caves are black without a light; daylight down a shaft or cave mouth fades out
      about 20 tiles in. Torches light caves as before.

**Phase 59: turn log walls (branch phase-59-turn-log-walls)**
- [ ] Shaping Spell, right click a log wall: full, bottom half, top half, then turned
      (upright). One more click: back to full. Other walls only get the halves.
- [ ] Console `wallshape turned 6 4` turns a whole patch of log wall at the cursor.

**Phase 58: drops in the ground (branch phase-58-drops-in-ground)**
- [ ] Fell a tree so it falls into a hillside: the logs and seeds land on top, not inside.
- [ ] Place a block on a lying item: it pops up onto the block.

**Phase 57: Storm Axes leap (branch phase-57-storm-leap)**
- [ ] Right click with the Dual Storm Axes: the leap carries about 18 tiles (was 8).

**Phase 56: sea life (branch phase-56-sea-life)**
- [ ] At the ocean: dune grass on the dry beach, seagrass and tall swaying kelp under water.
- [ ] Crabs scuttle on the beach and sea floor and ignore you; hit one and it pinches back.
      It drops a Raw Crab; a campfire cooks it into Crab Legs.
- [ ] Fish swim in the sea and dart away when you get close. Kill one: Raw Fish, cooked at
      a campfire into Cooked Fish. A fish knocked out of the water flops.
- [ ] Console: `summon crab 3`, `summon fish 5` at the cursor.

**Phase 55: ocean and ponds (branch phase-55-ocean)**
- [ ] New world: walk away from spawn (or `tp` about half the world over) to the ocean:
      a sandy beach down to deep water, sand then Hard Sand underneath, caves only deeper.
- [ ] Swim out and dive: it's 80 tiles deep in the middle. Breath runs out.
- [ ] Ponds here and there on flat ground: shallow water on a sand bed.
- [ ] Dig a beach or pond edge: water flows out, then settles. Sand you dig under falls.
- [ ] Leave and reload: the sea stays as you left it (nothing refills).
- [ ] World map preview (tools/preview_world.gd) shows the ocean and ponds in blue.

**Phase 54: water: swimming, breath, thirst, bottles, Siphon, barrels (branch phase-54-water)**
- [ ] Dig a deep pit, `water 6 10` into it, jump in: you swim (W or Space up, S down,
      slow sinking). Jump with your head out to climb out. Falling into water doesn't hurt.
- [ ] Head under water: bubbles over your head count down 10 s, then you drown slowly.
- [ ] New world option Thirst. The blue bar drains in about a day; at 0 it hurts.
- [ ] Standing in or next to water (or with water in the Siphon, or a barrel nearby):
      craft an empty bottle into a bottle of water by hand. Drink it: thirst up, the
      empty bottle back. Bigger bottles take and give more.
- [ ] Siphon Liquid: hold left click on water to draw it up ("Water x / 256"), right
      click to pour. Aim at a Liquid Barrel to fill or empty it; right click the barrel
      to see how full. Break a full barrel: the water spills.

**Phase 53: Sand Bricks counted like sand (branch phase-53-brick-grains)**
- [ ] Workbench: 16 Sand = 16 Sand Bricks; a block or wall takes 16, mining one gives 16.
- [ ] Bomb a Sand Bricks wall, mine a bitten tile: you get exactly the bricks left in it.
- [ ] Refill a bitten tile: it takes only the missing bricks.

**Phase 52: voxels: falling sand, water, Sand Bricks, Bomb (branch phase-52-voxels)**
- [ ] Place sand in the air (or dig out under a sand block): it falls apart into grains
      and piles at 45 degrees. `fill sand 6 4` high up drops a big pile.
- [ ] Walk on a pile: you step up its slope. Mine it: one Sand per grain.
- [ ] Sand counts in grains: a block takes 16. Topping up a part-full pile tile only
      takes what's missing.
- [ ] `water 3 3` in a dug-out pit: it falls and levels out. Sand dropped in sinks.
- [ ] Workbench: 16 Sand = 1 Sand Bricks. They don't fall. Throw a Bomb (`give bomb`) at
      a Sand Bricks wall: a round bite, the rest stays. Place a brick on a bitten tile:
      whole again. Mine a bitten tile: a brick back if half or more was left.
- [ ] Bombs break other blocks in the blast whole (with drops) and hurt you up close.
- [ ] Leave and reload: piles, water and bitten bricks are still there.
- [ ] Glass now takes 16 Sand.

**Phase 51: Shaping Spell, placing reach (branch phase-51-shaping)**
- [ ] Alt + R takes the Shaping Spell (everyone has it, old characters too). Click a
      placed block: bottom half, top half, then four slopes, back to full. Shift + click
      steps back. Right click: the wall goes full, bottom half, top half.
- [ ] Logs get one more step, "turned": a single log column lies sideways, a row stands up.
- [ ] You walk up slopes and can stand in the open half of a half block.
- [ ] Shapes are still there after leaving and loading the world.
- [ ] Placing blocks reaches as far as the Mining Spell (8, more with Empower Reach), not 12.
- [ ] Empower: Reach now lists the Shaping Spell. Dev console `shapes` builds a showcase.

**Phase 50: break dust, Glow Potion (branch phase-50-dust-glow)**
- [ ] Breaking a block or wall puffs a small dust cloud in its colors.
- [ ] Alchemy Table: Glow Potion (Clay Flask + 1 Glowcap): you glow for 4 minutes, hands free.

**Phase 49: plank section, Tele Grab forage (branch phase-49-plank-section)**
- [ ] Lumber Rack: boards lie flat in the left part, log ends on the right.
- [ ] Tele Grab pulls in sticks, rocks and mushrooms lying in its pull.

**Phase 48: Lumber Rack, storage capacity (branch phase-48-lumber-rack)**
- [ ] Lumber Rack is 5x4; logs and boards heap in their own colors (Darkwood purple) behind its front posts. Old placed racks: pick up and place again.
- [ ] Potion cabinets hold 6 stacks a slot (180 potions), Pantry Rack and bookshelves 5, Food Pantry 4, Shelf 2.

**Phase 47: bookshelves, fuller spots, right click fix (branch phase-47-bookshelves)**
- [ ] Bookshelf (4x6, 3 shelves over a cupboard) and Small Bookshelf (3x4): one spine per book; scrolls and paper don't show.
- [ ] Shelf spots fill up with overlapping bottles as the stack grows (one item: one; two or more: two or more).
- [ ] Creative search "book" no longer finds the Large Potion Cabinet (names only).
- [ ] Right clicking furniture that's too far away says "Too far away" instead of mining behind it.

**Phase 46: shelf spots, Creative tabs, wall pantry rack (branch phase-46-shelf-slots)**
- [ ] Potion cabinets, the Shelf and pantries: each slot is its own spot on a shelf; the window shows the slots as shelves (top shelf first) with planks.
- [ ] A cabinet slot holds 120 potions (4 stacks); a spot fills up with bottles as its stack fills.
- [ ] The Potion Shelf is now the Shelf (anything goes); the old display Shelf can't be crafted any more.
- [ ] Pantry Rack goes on a floor or a back wall.
- [ ] Creative tabs: Blocks, Furniture, Stations, Storage, Weapons, Armor, Magic, Consumables (food, potions, coatings, throwables), Materials.
- [ ] A torch put away (stowed) stops lighting you.

**Phase 45: liquid barrels, Siphon Liquid, nets, shelf spacing (branch phase-45-liquid-nets)**
- [ ] Right click a Liquid Barrel: a window with its gauge (empty, 0 / 1,000 or 2,500). The wooden one has a tap too.
- [ ] Spell Weaving Table: learn Siphon Liquid (does nothing yet); its Empower tree has Reach and Area.
- [ ] Small Hanging Net is 4 wide; new Long Hanging Net (2x5); net ropes as thick as placed rope.
- [ ] A full potion cabinet fills every shelf, bottles spread evenly.

**Phase 44: log ends, upright log walls, no_los (branch phase-44-log-ends)**
- [ ] Log rows end in rounded tips with a dark edge line on both sides (blocks and log walls).
- [ ] A single column of log walls stands upright like the blocks.
- [ ] Console `no_los`: spells and melee reach through blocks.

**Phase 43: station command (branch phase-43-station-cmd)**
- [ ] Console `station` lists stations; `station furnace` opens the Furnace window anywhere; `station workbench 2` the Darkwood Workbench; `station off` closes it.

**Phase 42: dev commands, logs, wall brightness (branch phase-42-dev-logs)**
- [ ] Console `instant_placement`, `instant_break`, `no_drop` toggle as named.
- [ ] A single column of logs stands upright; a run of log walls ends in rounded tips.
- [ ] Back walls are one clear step darker than their blocks for every material (dirt and stone caves are a bit brighter than before, clay and sand walls darker).

**Phase 41: the Empower tree (branch phase-41-empower-tree)**
- [ ] Spell Weaving Table > Empower: each spell once. Click one: a tree of round nodes with icons; locked ones dim with a padlock until the node above has a rank.
- [ ] Click a node: name, rank, what it does, "Max area 2 -> 3", cost, Empower. No "copper bars, then iron" text.
- [ ] Mining: Power, then Area (3x3, 4x4, 5x5) and Reach. Placing blocks goes as big as Mining's area.
- [ ] Summons: Lasting, then Evolve (Summon Slime) and Limit (one more out at a time, 2 ranks).
- [ ] Damage spells: Potency, then Efficient (and Arc on Chain Spark).
- [ ] Console `crafttab <tab> [row|name]` picks a crafting tab and row.

**Phase 40: sand, reinforced wood (branch phase-40-sand-reinforced)**
- [ ] Sand places as a block and (right click) a Sand Wall.
- [ ] Reinforced Wood and Reinforced Darkwood (block and wall): a strap every 2 blocks, rivets every block.

**Phase 39: freecraft empowers, stat tooltips (branch phase-39-empower-free)**
- [ ] With `freecraft` on, Empower ranks cost nothing.
- [ ] Mining and Chopping tooltips: a short line, then stats one per line (power, speed, area, reach) and "Key: R".

**Phase 38: shelf fit (branch phase-38-shelf-fit)**
- [ ] Big bottles no longer poke through the shelf above. The Pantry Rack has a solid back.

**Phase 37: storage, filled bottles, torch, ropes, Catalog search (branch phase-37-storage-potions)**
- [ ] Alchemy Table, Potions tab: Healing and Mana in every bottle (Clay Bottle / Jug, Glass Vial / Bottle / Flask), from the empty bottle and herbs. Bigger heals more; glass more than clay; bigger means longer sickness.
- [ ] Pantry Rack and Food Pantry: food only, shown on the shelves. Bookshelf: books as spines, scrolls and paper in the drawer.
- [ ] Barrel and Crate hold anything; things stand on them.
- [ ] Hanging Nets (Small 3x2, 2x3, Large 6x4) only go under a block, hang by rope, and show what's inside behind the mesh.
- [ ] Liquid Barrel and Iron Liquid Barrel place (both need iron; nothing to put in them yet).
- [ ] Potion cabinets: bottles behind the glass doors.
- [ ] Hold a torch: held out in front, lights the ground and walls around you at night.
- [ ] Ropes side by side join; clicking a rope with rope adds to its bottom.
- [ ] Catalog: Search box (Items, Enemies) finds found things by name.
- [ ] Creative infinite stack shows an infinity sign, not 9999.
- [ ] The hip book sits on the hip behind your hand.
- [ ] Holding right click to place walls doesn't let go when you drag over a tile that already has one.
- [ ] Brick blocks stand out from brick walls (lighter, a soft shadow on the wall). Glass looks like one continuous pane.

**Phase 36: fixes (branch phase-36-fixes)**
- [ ] A few Dark Forest blocks up in the air no longer turn the biome dark; a big build or the real Dark Forest still does.
- [ ] Back walls are brighter, room walls especially; torches light a room well at night.
- [ ] Clay: right click places a Clay Wall. Glass: left click a see-through block (walls and sky show through, light passes), right click a Glass Wall.
- [ ] Shelf bottles are about twice as big, round where the icon is round, the Poison Flask its own shape, glass not offset.
- [ ] Potion Bookcase is now called Large Potion Cabinet.
- [ ] Right click a stack: one onto the mouse; hold it to keep taking, faster. Shift + right click: half.

**Phase 35: bottles, glass, potion furniture (branch phase-35-bottles-glass)**
- [ ] Creative window: Sand, Glass, Clay Bottle, Clay Jug, Glass Vial, Glass Bottle, Glass Flask, Potion Bookcase, Potion Shelf.
- [ ] Furnace: 1 Sand makes 1 Glass; the bottles from Glass and Clay.
- [ ] Potion Cabinet is 3x5 with glass doors and needs 4 Glass; old saves: pick old cabinets up and place them again.
- [ ] Fill a cabinet: potions show as clay bottles (colored band and seal), glass bottles show their liquid; Clay Jugs and Glass Flasks take two spots.
- [ ] Stand a cabinet on a cabinet (also on chests, tables, Lumber Racks); the bottom one won't come up until the top one is gone.
- [ ] Potion Bookcase (4x6) and Potion Shelf (3x2, needs a back wall) fill the same way.
- [ ] Console `freeplace`: blocks and walls go in mid air.

**Phase 34: Creative window, quit confirmation (branch phase-34-creative-window)**
- [ ] F7 opens the **Creative** window (not "Dev items"); the tabs wrap onto two rows.
- [ ] Dev tab: Dev Grimoire, Dev Focus, Dev Ring, Dev Tome. Test tab: placeholder held items, test books, Mining v2+ (click one, drop it on a quick slot).
- [ ] Enemies tab: click spawns one in front of you, Shift + click 5.
- [ ] Pause > Quit Game asks: Save & Quit, Quit without saving, Cancel.

**Phase 33: the hovering tool (branch phase-33-phantom-hover)**
- [ ] With Mining or Chopping in hand, the phantom tool floats behind your shoulder, bobbing, and follows you.
- [ ] Mining pulls it from there into the swing (all styles and Mining v2 to v8); letting go, it drifts back.
- [ ] With anything else in hand it's gone.

**Phase 32: dev things kept in saves (branch phase-32-keep-dev-spells)**
- [ ] With the dev kit, put Mining v2 to v8 on your Q and E wheels, Save & Quit, come back: they're all still there, on the same slots, with the dev items.

**Phase 31: fixes (branch phase-31-devkit-all-spells)**
- [ ] `devkit` teaches every spell, Air Step and Bound included.
- [ ] Spell Pages for spells you know say "Already known".
- [ ] With a spell dragged onto the mouse, clicking in the world doesn't swing or cast what's in your hand.
- [ ] Tooltips wrap into a narrow box with smaller text and stay on screen at the edges.

**Phase 30: book poses (branch phase-30-book-poses)**
- [ ] With a weapon or nothing in hand, the spellbook hangs on your hip.
- [ ] Readying Spark, Air Push or Mining puts the book in your back hand; the hip is empty.
- [ ] Quick casting Spark (Z) with the Dual Storm Axes out: one axe stays in the front hand, the book thrusts out from the back hand, then returns to the hip.
- [ ] Chain Spark (or Arcane Bolt): the book floats in front of your chest, both hands push.
- [ ] Barrier, Mend, Levitate: the book stays on the hip and glows while you gesture.

**Phase 26: phantom swings (branch phase-26-phantom-swings)**
- [ ] Holding Mining or Chopping lights up the blocks under the cursor (Starbound style): a blue glow on each block (no outline) and real light that shows them in the dark. Red box where it can't work.
- [ ] Each swing the tool appears, strikes the middle of the box fast with a streak and a flash, and fades.
- [ ] Compare Mining with the dev kit's Mining v2 to v8 (spell window, then a quick slot), or console `phantom echo` / `phantom comet` / `phantom arc`.
- [ ] Underground it lights up the dark around the strike.

**Phase 25: weapons and schools (branch phase-25-weapons-schools)**
- [ ] Spell tooltips name the school ("Storm spell"); the Dual Storm Axes and Storm Charm tooltips explain themselves.
- [ ] Console `hold dual_storm_axes`: one axe in each hand; chops alternate hands, the third crosses both.
- [ ] Axe hits leave slimes shocked (blue flicker, small damage ticks for 3 s).
- [ ] Spark and Chain Spark do 25% more to shocked enemies; holding the axes adds 20% to Storm spells, quick casting included.
- [ ] Right click with the axes: leap toward the cursor and slam down, hitting and shocking everything near where you land; 5 s cooldown, no fall damage.
- [ ] Storm Charm (+15% Storm damage) stacks with the axes.

**Phase 24: tools are spells (branch phase-24-gathering-spells)**
- [ ] A new character has the Copper Dagger in slot 1 and knows Mining and Chopping (R, Ctrl + R); no pickaxes or axes anywhere.
- [ ] Mining and Chopping cost no mana (tooltip says "Mana: Free").
- [ ] Holding them conjures a glowing phantom pickaxe or axe that winds up and strikes; blocks crack on each strike. Visible underground too.
- [ ] Iron ore says "Too hard" until Empower > Power rank 1 (10 copper bars); the tool turns copper colored.
- [ ] Power rank 2 (12 iron bars): area up to 4x4, iron glow. Reach adds 2 tiles a rank. Sharpness speeds chopping.
- [ ] New tiers: Potency (damage spells), Arc (Chain Spark jumps), Distance (Blink), Lasting (buffs, lights, summons).
- [ ] An old character loads with both spells learned.

**Phase 23: the Catalog (branch phase-23-catalog)**
- [ ] J or the Catalog button (inventory, next to the trash) opens it; x, J and Esc close it.
- [ ] Items tab: unfound items are silhouettes; "N / M found" goes up as you pick things up.
- [ ] Item page: Made at, Dropped by, Used in; the Recipes button jumps to the Recipes tab.
- [ ] Enemies tab: kill a slime, its page shows stats, slain count and drops (unseen ones dark).
- [ ] Recipes tab: drop Slime or Darkwood in the slot; unknown recipes are "???" with
      their station; clicking a known row moves to that item.

## Known

- Window positions reset when you quit. Accessories aren't drawn on the character.
