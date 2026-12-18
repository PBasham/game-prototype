# Changelog

Player-facing notes, newest first. Each release: **New**, **Changed**, **Fixed**, then
what testers should try. "Unreleased" collects changes until Patrick calls a release;
the version also goes in `project.godot` (`application/config/version`).

## Unreleased

### New
- **New building blocks:** Wood Paneling (upright or horizontal), Wood Shingles for
  roofs, Fieldstone for foundations, and Wattle and Daub back walls. Workbench, 1 makes 4.
- **Depth layers:** the world now has a Sky, Surface, Underground and Caverns, counted from
  sea level. Underground there's a rock backdrop behind open caves (darker and bluer in
  the Caverns) instead of the sky.
- **The journal:** your character writes down their thoughts as you play: waking up
  lost, finding water, getting hungry, night coming. They pop up as a note at the top of
  the screen; press **O** to read them all (Catalog, Journal tab). Notes can be turned off
  in Settings.
- **Well Fed, Hungry and Thirsty:** eating and drinking well makes your mana refill
  faster; going hungry or thirsty weakens your spells and slows mining and chopping.
- A pond is always near where you start.
- **Beams:** Beam, Cross Beam and two Diagonal Beams, wooden supports to decorate mines
  and buildings: thick, dark timbers that join each other and the blocks they touch.
  Braces come at three slopes (Diagonal, Shallow, Steep) plus an X Brace, and rise the
  way you face when you place them. Reinforced Beams add iron bands and plates. You walk
  past them. Workbench, 2 from a piece of wood (Reinforced: 4 wood and an iron bar make 4).
- **Timber Frame Wall:** a back wall of wooden posts, braces and plaster panels.
  Workbench, 4 from a piece of wood.
- **Body type** on the New Character page: Masculine or Feminine. The feminine Scholar
  has her own drawn body, and copper and iron armor are fitted to it.
- **Ten new hairstyles:** Buzz, Side Part, Spiky, Curly, Shaggy, Bob, Long, Ponytail,
  Bun and Braid. Any hairstyle works on either body, and every one takes your hair color.
- **Wiring**: a Wrench, copper Wire, Actuators, Levers and Buttons (Anvil and
  Workbench). Wire a Lever to actuated blocks and flip it: the blocks switch off (you and
  water pass through) and back on.
- **Wooden Crossbow** and **Wooden Bolts**: craft them at the workbench (Rope can now be
  crafted too). Left click shoots a bolt; some can be picked up again.
- **Floating Crossbow** spell: your crossbow floats beside you and fires your bolts.
  Ranks: Reload Speed, Shot Speed, Shot Power, Piercing, Multishot and Homing.
- Arrow Shot has a new Empower rank, **Homing**: arrows curve onto nearby enemies,
  even round walls.
- Five new spells: **Arrow Shot** (a fast, straight arrow), **Air Bubble** (swim
  freely and breathe under water for a minute), **Animate Weapon** (your weapon fights
  on its own), **Dancing Daggers** (throw your floating dagger and it comes back; later
  ranks add a whirl and juggling copies), and **Abyssal Water Bolt**, cast only from a
  rare tome.

### Changed
- Log walls get a neat outlined end where they meet another wall or a block.
- Sunlight now comes down open ravines and shafts, fading gradually, even past their
  back walls; covered caves still go dark quickly.
- You learn the **Command** spell with your first summon spell instead of starting with it.
- Worlds without hunger or thirst don't show those bars.
- Back walls no longer glow with daylight: a closed room is dark inside until light gets
  in through an opening or you light a torch.
- Sunlight reaches open air near the surface: a hole dug into a hillside with its back
  wall removed, or the space under an overhang, now shows the sky and is lit. Back walls
  still keep rooms and caves shaded.
- New characters wake up a bit hungry and thirsty.
- Forest days are calmer (fewer slimes); nights are as dangerous as before.
- **Water works like Starbound's now:** it has pressure. Water pushes through flooded
  caves and slowly climbs the other side of a U-bend (or a shaft dug up from a flooded
  cave) until both sides are level. Pools level out smoothly, a falling body of water
  drops as one, and waterfalls run as a thin stream.
- Salt water is heavier than fresh: it sinks and slides underneath, and the two stay as
  separate layers.
- Water spilling off an edge arcs out a little before it falls.
- Water flows and falls slower and more naturally (it shot across and dropped too fast).
- Flowing water sheds pixels as it pours and spreads, like the old pixel water.
- Water looks like the old pixel water again: falling water rushes and breaks into
  droplets, and pools slosh when water pours in or you jump in, then settle.
- Spell shots fly as far as Terraria's: off the screen instead of stopping halfway.
  The Familiar and Forest Spirit shoot enemies much farther away.
- Abyssal Water Bolt goes through every enemy in its path and lights up the world
  around it.
- Falling water throws off droplets and splashes where it lands; still water shimmers
  faintly.
- Lights work more like Terraria's: they hug caves, bend round corners and fade a
  couple of blocks into rock. Most lights reach less far, Glowcaps give a faint blue
  tint, the Mining Spell softly lights the blocks it will mine (no light at the cursor),
  and the floating pickaxe and axe glow faintly.
- Sea plants are drawn behind the water, so they look underwater the same way you do.
- Water now flows by Terraria's rules: it rushes into tunnels and goes flat right away,
  with no jitter on lake surfaces.
- Water reworked (like Terraria): each tile holds an amount of water, drawn in the same
  little cells. Water rushes into tunnels and caves as a body, sloshes and settles flat,
  never climbs, and small amounts still trickle and gather into puddles.
- The ocean never runs out: caves dug beside it flood and it stays full. Lakes and ponds
  are still finite.
- Salt water poured into fresh water sinks to the bottom instead of turning it salty.
- Water looks smoother, like Terraria: flat surfaces, even thin layers, and waterfalls
  that fall as one sheet. Lakes and long tunnels end perfectly level.
- Salt water (the ocean) is a lighter blue green.
- Water is much faster to simulate: big floods (bombs by a lake, buckets into caves)
  stay smooth.
- Tunnels dug beside water fill all the way, edges are flat, and a room dug up into
  rock from under water stays dry (an air pocket you can breathe in).

### Fixed
- The ground no longer darkens when you move down a little near a ravine or the sea.
- Water that flowed on its own (into a room you dug, out of a place it drained) wasn't
  drawn until you mined or placed something: rooms looked dry while you swam in them.
- Big frame drops while exploring, worst by the ocean: the world map was building the
  land ahead of you all at once to color it. It now fills in a little each frame and
  waits for the land to be ready.
- The sea plants cost less every frame (they sway the same).
- Big floods no longer lag, and falling water drops as one body instead of in stripes.
- Less lag when a lot of water falls at once; ripples settle sooner.
- Dancing Daggers cast from a quick key no longer ends the moment it starts.
- Lights carried by you, your familiars and spells now move exactly with them instead of
  trailing behind, and lighting no longer keeps the game busy (steadier FPS).
- Low FPS among kelp on the sea floor, and flickering bits on lake surfaces.
- Sea water no longer shows up late when flying fast across the ocean.
- Lag when swimming into the ocean or when a big lake evens out; water no longer pops
  in late when you move fast.
- Ponds and lakes near places you changed could be missing after reloading a world
  (worlds made from now on).
- Worlds load much faster when you left off near the ocean (or anywhere far from the
  spawn), and faster after a lot of play.
- Water in view appears right away when you load a world instead of filling in.
- Water stopping partway when a lot of it was moving at once.
- Water settling into staircase slopes instead of spreading flat after an explosion.

### Try this
- Dig a U-bend under a pond, or a shaft up from a flooded cave, and watch the water
  climb slowly to the pond's level.
- Make a new character, switch the Body to Feminine and cycle through the hairstyles.
- Put copper or iron armor on a feminine character and check how it fits while running
  and jumping.
- Build a water gate: actuated glass under a pond, wired to a Lever.
- Cannonball into a pond and watch the ripples spread.
- Float your crossbow with Multishot and Homing and clear a cave of slimes.
- Dig a long tunnel off the bottom of a lake and watch it rush in.
- Dig caves right next to the ocean: they flood, and the ocean stays full.
- Pour some sea water into a pond: it sinks to the bottom.
- Set off a few Bombs next to a lake and watch it drain and level out.
- Pour a Clay Bucket into a dry cave.
