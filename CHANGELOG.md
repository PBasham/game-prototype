# Changelog

Player-facing notes, newest first. Each release: **New**, **Changed**, **Fixed**, then
what testers should try. "Unreleased" collects changes until Patrick calls a release;
the version also goes in `project.godot` (`application/config/version`).

## Unreleased

### New
- Five new spells: **Arrow Shot** (a fast, straight arrow), **Air Bubble** (swim
  freely and breathe under water for a minute), **Animate Weapon** (your weapon fights
  on its own), **Dancing Daggers** (throw your floating dagger and it comes back; later
  ranks add a whirl and juggling copies), and **Abyssal Water Bolt**, cast only from a
  rare tome.

### Changed
- Water is much faster to simulate: big floods (bombs by a lake, buckets into caves)
  stay smooth.
- Mining under water: the hole fills right away and the air rises as one bubble,
  making a pocket you can breathe in under the nearest ceiling, instead of thin stripes
  of air creeping upward.

- Water levels out like in Terraria: tunnels dug beside water fill all the way, edges
  are flat, and a room dug up into rock from under water stays dry. Tiny slivers of
  trapped air fill in.

### Fixed
- Worlds load much faster when you left off near the ocean (or anywhere far from the
  spawn), and faster after a lot of play.
- Water in view appears right away when you load a world instead of filling in.
- Water stopping partway when a lot of it was moving at once.
- Water settling into staircase slopes instead of spreading flat after an explosion.

### Try this
- Dig a block out under water in a flooded cave and watch the air pocket form.
- Set off a few Bombs next to a lake and watch it drain and level out.
- Pour a Clay Bucket into a dry cave.
