# Character art and the paper doll

How the character is drawn in game and how to make art for it. The Scholar is drawn as
a **paper doll**: each body layer of `art/Scholar-casual.aseprite` is its own sprite,
and code decides which frame each part shows.

- **Code:** `src/player/doll/` (`paper_doll.gd`, `doll_rig.gd`, `item_motion.gd`,
  `arm_track.gd`, `item_type_data.gd`, `held_item_look.gd`, `character_look.gd`,
  `palette_swap.gdshader`)
- **Item types (hold and attack animations):** `data/item_types/*.tres`
- **Try it:** main menu, **Doll Viewer** (debug builds), or `-- --scene=doll`
- **Tests:** `tests/unit/test_paper_doll.gd`

## The workflow

1. Edit `art/Scholar-casual.aseprite` (masculine body) or `art/Scholar-casual-2.aseprite`
   (feminine body, see Body types below).
2. Re-import (the feminine body goes to `scholar_f`), then remake the upscaled copies:
   ```
   godot --headless --path . --script res://tools/import_aseprite.gd -- --in=res://art/Scholar-casual.aseprite --out=res://assets/sprites/scholar
   godot --headless --path . --script res://tools/import_aseprite.gd -- --in=res://art/Scholar-casual-2.aseprite --out=res://assets/sprites/scholar_f
   python3 tools/upscale_doll.py assets/sprites/scholar
   python3 tools/upscale_doll.py assets/sprites/scholar_f
   ```
3. If you changed or added colors, rebuild the palette (see Colors below):
   ```
   godot --headless --path . --script res://tools/make_character_palette.gd
   ```
4. Open the Doll Viewer to check every pose at once, then play.

Nothing else needs to change: new tags and layers are picked up automatically.

## Layers

Each visible layer becomes a part. The importer skips hidden layers, group layers, and
layers named `backdrop` or `Ref`. Parts draw in the same order as in Aseprite (bottom
layer first).

The **layer name** decides which channel a part belongs to:

| Name contains | Channel | Animates with |
| --- | --- | --- |
| `Leg`, `Foot` | legs | the movement animation |
| `Arm`, `Hand` + `Front` | front arm | the arm mode (below) |
| `Arm`, `Hand` + `Back` | back arm | the arm mode |
| anything else (`Torso`, `Head`) | body | follows the legs' frame |

Each arm must be two layers, `<Front|Back> Arm Upper` and `<Front|Back> Arm Lower`.
That's what lets code bend the elbow. Your file already works this way.

## Tags

Tags name animations. A tag with no prefix applies to every channel; a prefixed tag
applies to one channel and wins over the plain one for that channel.

| Tag | Used for |
| --- | --- |
| `Breath` | Standing still |
| `Jog` | Moving (playback speed follows how fast you move). Plays in reverse when walking backwards while aiming. |
| `Jump` | In the air. Frames are picked from the arc, not a timer (see guide.md, Player animation). |
| `Idle Pose` | Climbing (for now). Its first frame is also the **rest frame** for code-posed arms unless `arms/Rest` exists. |
| `Land` | Optional. Brief landing pose. Without it, code drops the upper body 2 px (`land_dip`). |
| `Stand` | Optional. A standing pose used instead of `Breath` when standing still with an item out or while attacking (for example a side-view combat stance). Without it, `Breath` is used. |

**Arm tags** (all optional; until they exist, arms are code-posed):

| Tag | When | Notes |
| --- | --- | --- |
| `arms/Rest` | Reference pose for code posing | One frame, arms hanging straight down. Defaults to the first `Idle Pose` frame. |
| `arms/Jog`, `arms/Breath`, ... | Empty hands | Override the arms of that movement animation only. |
| `arms/<type>/<motion>` | That motion for a whole item type | e.g. `arms/sword/Slash`, `arms/crossbow/Hold`, `arms/bow/Draw`. Frames spread across the motion's duration. |
| `arms/<item id>/<motion>` | One specific item | Beats the type's frames. |
| `arms/Hold1H`, `arms/Hold2H`, `arms/Use` | Generic fallbacks | Used by types whose motions name them (tools, swords). |

Similarly `body/<anim>` overrides the torso and head, and `legs/<anim>` the legs.

**What to draw for an arm tag:** draw only the arm layers on those frames (the other
layers can be anything; they're ignored for arm tags). Keep the shoulder where it is in
the rest frame.

## Arms: natural, holding, attacking

The arms follow the movement animation unless a **motion** is playing:

- **Holding** an item plays its type's `hold` motion (looped). Melee weapons and tools
  are held in **your drawn arm**: the item rides in the hand and swings
  with the run, so picking it up doesn't change the arm. Aiming items (wand, crossbow,
  bow) pose the arm to point at the cursor. The spell book is held still in front by
  the back hand.
- **Attacking/using** plays one of its type's `attacks` (see Item types below).
- **Switching** between your drawn arm and a code pose (starting or ending an attack,
  aiming, combo hits) slides the hand over `blend_time` (0.07 s, on the PaperDoll)
  instead of jumping.

A motion plays **hand-drawn frames** if the art has them, else **code poses** the arms
from the motion's curves. The doll looks for drawn frames in this order, and uses the
first tag that exists (frames are spread across the motion):

1. `arms/<item id>/<motion name>`, for one specific item, e.g. `arms/frostbrand/Slash`
2. `arms/<item type>/<motion name>`, for every item of a type, e.g. `arms/crossbow/Hold`,
   `arms/sword/Slash`, `arms/dagger/Stab`
3. `arms/<drawn_tag>`, a generic fallback set on the motion (`Hold1H`, `Hold2H`, `Use`)

So you can draw one generic one-handed hold, then a special crossbow hold, then a unique
pose for one legendary sword, and each overrides the one before only where it applies.
Draw only the arm layers on those frames and keep the shoulder where it is in the rest
frame.

The **Doll Viewer** shows every placeholder item held (top row) and its whole attack
combo on a loop (bottom row), plus unarmed punches. **Code posing: forced** switches to
code posing everywhere, to compare once you've drawn some poses. The line under the
buttons lists the arm tags your art has.

### 3/4 idle vs side view

`Breath` and `Idle Pose` are drawn in a **3/4 view** (shoulders far apart, the back
shoulder behind the torso); `Jog` and `Jump` are side views. Holding items uses your
drawn arms, so that's fine. Only code-posed moves (attacks, aiming) reach from the 3/4
shoulders while standing, where the back arm can end up behind the torso. If that ever
bothers you, a `Stand` tag (side view) replaces Breath while an item is out.

## Legs posed in code (rig test, Phase 17)

The legs can be posed by code like the arms: each leg is already two layers
(`<Front|Back> Leg Upper`, `... Leg Lower`), so code finds the hip, knee and foot in
the rest frame (`DollRig.legs`) and bends the knee to put the foot where it should go
(inverse kinematics, the same two-bone solve as the arms; the knee bends forward).
"Front" and "Back" are the near and far leg (drawing order), not ahead and behind.

`PaperDoll.leg_mode` (an export on the Player's `Doll` node; console `legs drawn |
planted | posed`) picks how:

| Mode | Standing | Running | Jumping |
| --- | --- | --- | --- |
| `DRAWN` (default) | your frames | your frames | your frames |
| `PLANTED` | each foot set on the ground under it (steps, slopes; hips drop up to `max_hip_drop` so the lower foot reaches) | your frames, each leg nudged up or down (up to `max_leg_nudge` px) to the ground under its foot | your frames |
| `POSED` | feet planted like PLANTED | a walk made in code: each foot slides back on the ground, then swings forward in an arc (`stride_px`, `step_lift_px`, `stance_px`) | feet tucked (`air_tuck`) |

The ground comes from `Player._ground_under_doll` (the same smoothed ground the feet
follow on stairs). Posed legs are drawn from the rest frame's pixels, rotated, so very
bent legs show the boot turned; that's the trade-off against drawn frames. New poses
(crouch, sitting, a kick) become numbers in code instead of frames once the gait is
settled. Code: `_foot_targets` and `_pose_leg` in `src/player/doll/paper_doll.gd`,
`_measure_leg` in `doll_rig.gd`.

## Emote poses (Phase 18)

`PaperDoll.pose` (set from `Player.emote`) poses the doll in code, whatever the frames
say:

| Pose | Chat | What it does | Tunables ("Poses (emotes)" on the Doll) |
| --- | --- | --- | --- |
| `sit` | right click a chair | hips come down to the seat, thighs level, shins down to the floor | `seat_height` (the chair sets it: `ObjectDef.seat_height_px`) |
| `sit_floor` | `/sit` | hips on the floor, the near leg out long, the far knee up | `floor_hip_height`, `floor_reach` |
| `wave` | `/wave` | the near arm up, swinging | `wave_angle`, `wave_swing`, `wave_speed` |
| `cheer` | `/cheer` | both arms up, a little hop | `cheer_angles`, `cheer_bounce` |

Sitting poses the legs with the same knee solve as the rig test (`_sit_targets`), and
the body comes down by however far the hips drop. Emote arms are `_emote_arm_angle`.
A new emote is a name in `Player.EMOTES`, a pose here, and its legs or arms in those
two functions.

## Render test: pixel grid, 2x art, RotSprite, motion (Phase 19)

Switches for comparing ways of drawing the doll, all in game from the console (~):

```
doll                                   # prints the current settings
doll grid on art 2x_smooth turn rotsprite squash on sway on
doll grid off art 1x turn basic        # back to how it was
```

| Switch | Values | What it does |
| --- | --- | --- |
| `grid` | on, off | **On:** the doll is drawn into its own small canvas (`DollCanvas`, a SubViewport) at art resolution, then shown in the world. A turned limb is redrawn in whole square pixels lined up with the body, instead of rotated pixels at odd angles. |
| `art` | 1x, 2x, 2x_smooth | **2x:** the sheet doubled with plain nearest (same look, twice the pixels to turn). **2x_smooth:** doubled with Scale2x, which rounds diagonals. Both are drawn at half size, so the Scholar stays the same size. |
| `turn` | basic, rotsprite | **rotsprite:** draws from a 4x Scale2x sheet and shrinks it onto the grid (nearest), a RotSprite style turn with cleaner lines. Forces the grid on. |
| `squash` | on, off | Landing squashes a little and springs back; rising stretches. Tunables: "Motion extras" on the Doll (`squash_land`, `squash_time`, `stretch_rise`). |
| `sway` | on, off | Hair swings on a spring as you move (`sway_stiffness`, `sway_damping`, `sway_max`). |
| `blend` | on, off | The hands slide between poses (`blend_time` 0.07) or snap (0). |

The same switches are exports on the Player ("Doll render (test)") and the Doll.

**The 2x sheets** come from `python3 tools/upscale_doll.py` (needs numpy and Pillow):
`assets/sprites/scholar@x2n` (nearest), `@x2s` (Scale2x, **your starting point to refine
at 2x**), `@x4s` and `@x4ns` (for RotSprite). Each json has `art_scale` and the doubled
anchor and pivots; `DollRig` divides back so all doll math stays in original art pixels.
Rerun the script after reimporting the Aseprite file. To use a hand-refined 2x sheet,
draw over `scholar@x2s_parts.png` and keep the json next to it.

Hair and armor overlays are doubled the same way as the sheet (`rig.upscale_steps`,
`PaperDoll.scale2x`), so with 2x_smooth they're rounded like the body. Drawn 2x
overlays will still look better. Sitting in the long robe still needs drawn frames (below).

**Hand-drawn key poses:** add a tag `Sit` or `SitFloor` (or `legs/Sit`, `legs/SitFloor`)
to the Aseprite file, one frame, and that frame is shown for the pose instead of the
code-posed legs. Arms are still posed in code. `PaperDoll.use_drawn_poses` (off) goes
back to the code pose to compare. Align the drawing to the same foot anchor; the chair's
`seat_height_px` doesn't move a drawn frame.

## 3D body (Phase 20 prototype)

A second way to draw the character, the way Dead Cells does: a body made of 3D parts,
rendered small with hard banded shading into its own pixel canvas (a SubViewport), then
shown in the world like a sprite. It is a test: the drawn Scholar is still the default.

```
body 3d                  # the 3D body
body doll                # the drawn Scholar again
body step 12             # pose 12 times a second (hand-drawn feel); body smooth = every frame
body bands 2             # 2 or 3 shading bands
body trim 0.55           # the light edge (0 = none)
body turn 18             # head turned toward you, degrees
body detail 2            # render pixels per art pixel: 1 (Scholar size) to 4
body colors srgb         # auto | as_is | srgb | linear (see below)
```

**How it works.** The PaperDoll still does the thinking. `Body3D.attach` gives the doll
the 3D body's joints (`PaperDoll.joints_override`) and hides the drawn parts
(`parts_hidden`); the doll then works out the hands, the held item and the feet around
those joints, as always, and publishes them (`pose_state`, signal `posed`). Body3D bends
its arms and legs to those points (two-bone IK in the side plane) and draws the rest.
So every item, swing, spell, emote and chair works with it, and the held item is still
drawn by the doll, on top.

**Styles** (`body style`): `model` (default: Patrick's Blender character, see
[3d-character.md](3d-character.md); until it exists, the rigged placeholder
`assets/body3d/mannequin.glb`), and the code-made tests `fit` (muscle profiles),
`blocky`, `soft`, `round`.

**The code-made styles** are a mannequin made in code from capsules, spheres and boxes
(`Body3D._build`), sized from the Scholar: no model file. Its colors are each palette
group's dark, middle and light shades (recolored by the character's look), so the
character creator colors work. The robe is a tube over each thigh, so it follows the
legs when walking and sitting. Hair and armor overlays aren't on it yet.

**Detail** (`detail`, default 2): the canvas renders 1 to 4 pixels per art pixel and is
shown at that fraction, so the body is the same size with finer pixels. 2 matches the
detailed art (128x128 terrain, 32x32 icons). Higher costs almost nothing for one
character; the trim edge gets thinner with it.

**Tunables** (Player > Body3D in the Remote tree): `detail`, "Look" (`bands`, `trim`,
`light_dir`, `far_shade`, `color_space`), "Shape" (heights and bone lengths in art
pixels), "Motion" (`arm_swing`, `turn`). Shading cuts are in
`src/player/body3d/toon.gdshader`.

**Colors and renderers.** The editor and game normally run Forward+; screenshots here
use Compatibility, which handles color spaces differently. `color_space` "auto" picks
per renderer. If the 3D body looks too dark, too saturated or washed out next to the
world, try `body colors as_is`, `srgb` or `linear` and tell Claude which one matches.

**A modeled character:** see [3d-character.md](3d-character.md). The bones of a glTF
model are turned to point at the same IK targets (`_pose_model`).

## Joints (pivots)

Code needs the shoulder, elbow and hand of each arm.

- **Shoulders are measured in every frame**: the end of that frame's upper arm farthest
  from the lower arm (so a swung or raised arm still finds its shoulder). Posed arms
  attach where the body actually is in each pose.
- **Elbow and hand** come from the rest frame: elbow = bottom of the upper arm,
  hand = bottom of the lower arm. They define the arm's bone lengths.
- **The pixels of a code-posed arm** also come from the rest frame. The rest frame is
  the 3/4 idle, where the back arm is drawn thin at the top for perspective; rotated
  into a side pose that reads as a swapped bicep and forearm. So until an `arms/Rest`
  tag exists, the back arm borrows the **front** arm's pieces, darkened
  (`back_arm_from_front`, `back_arm_shade` on the PaperDoll). Best fix: draw a
  one-frame `arms/Rest` tag, side view, both arms hanging straight down; then both arms
  use their own pieces.
- **The elbow always bends the same way** (clockwise of the shoulder-to-hand line on a
  right-facing character): below the arm for a forward reach, behind it for a downward
  one, in front when raised.

If a measurement looks off (an arm rotating around the wrong point), add a layer named
**`Pivots`** and put single pixels in these exact colors (shoulders on any frame where
they're wrong, hands on the rest frame):

| Color | Joint |
| --- | --- |
| `#ff0000` | front shoulder |
| `#ff8000` | front hand |
| `#0000ff` | back shoulder |
| `#0080ff` | back hand |
| `#00ff00` | neck (reserved) |

The Pivots layer is never drawn.

## Tweaking animations yourself

Everything about holding and attacks is data you can edit:

1. Run the game (F5) and open the **Doll Viewer** from the menu (or play with an item).
2. In the editor, open `data/item_types/<type>.tres` (e.g. `sword.tres`). Expand
   `attacks`, pick a motion, expand `front` or `back`, click the `angle` or `reach`
   curve and drag its points; change `duration`, `lunge`, `item_angle`.
3. Save (Ctrl+S), then press **Reload** in the Doll Viewer, or **F7** in game. The new
   values apply immediately, no restart.

Tips: angle 0 = forward, -90 = up, 90 = down. Reach 1 = straight arm. Each curve's x
axis is time through the motion (0 to 1). To start over on one type, `git checkout`
that file.

## Items and item types

An item's look (`HeldItemLook`, `held_item_look.gd`):

| Setting | What |
| --- | --- |
| `id` | For item-specific drawn frames (`arms/<id>/...`) |
| `texture` | Drawn pointing **up and to the right**, handle at the bottom left (like an inventory icon) |
| `type` | Item type id: how it's held and its attacks (below) |
| `grip` | Pixel the holding hand holds |
| `grip2` | Pixel the other hand holds (two-handed items, or a bow's string) |
| `detail` | Art pixels per world pixel: 1 normal, 2 for double-detail art (a 32x32 sprite shown the size of a 16x16 one). Grips stay in texture pixels. See "Detailed art" in guide.md |
| `hold_override`, `attacks_override` | This item only: replace the type's hold or attacks |

**Item types** live in `data/item_types/<id>.tres` (`ItemTypeData`). Open one in the
Inspector to edit it:

| Setting | What |
| --- | --- |
| `held_in` | `FRONT` or `BACK` hand (a spell book sits in the back hand so the front hand can cast) |
| `hold` | The holding motion |
| `attacks` | The attack chain. Clicking again within `combo_window` seconds after one ends plays the next; holding the button keeps going (`repeat_while_held`). One attack = no combo. |
| `stow_style` | Where it goes when put away (H): `BACK`, `HIP`, `HIDDEN` |
| `two_handed` | The other hand holds `grip2` |

Each **motion** (`ItemMotion`) has:

| Setting | What |
| --- | --- |
| `name` | Used for drawn tags (`Slash`, `Fire`, `Hold`) |
| `duration` | Seconds (hold motions loop over it) |
| `aims` | Angles are relative to the direction of the cursor, and the body faces it |
| `front`, `back` | One `ArmTrack` per arm (below) |
| `item_angle_mode`, `item_angle` | The item points along the holding arm (`ARM`), at the cursor (`AIM`), or at a fixed angle (`FIXED`), plus the `item_angle` curve in degrees |
| `lunge` | Pixels the upper body leans forward over the motion (into a stab) |
| `drawn_tag` | Generic drawn fallback (`Hold1H`, `Hold2H`, `Use`) |

Each **arm track** (`ArmTrack`) is one of:

- `NATURAL`: the arm follows the movement animation.
- `POSE`: `angle` (degrees: 0 = forward, -90 = up, 90 = down, 180 = behind) and `reach`
  (hand distance from the shoulder: 1 = straight arm, 0.5 = elbow well bent) over the
  motion.
- `GRIP`: the hand holds the item's `grip2`, pulled back along the item by `pull`
  pixels (that's the bow draw).

`follows_aim` (on by default): when the motion aims, the arm's angle is measured from
the cursor direction, so it turns with the cursor. Turn it off for an arm that should
stay put while the other aims (the hand holding the spell book).

All of these are **curves**: in the Inspector, click a curve to open the curve editor
and drag points. The x axis is time through the motion (0 = start, 1 = end).

**Placeholder types** (from `tools/make_item_types.gd`):

| Type | Hold | Attacks (combo) | Put away |
| --- | --- | --- | --- |
| tool | in your drawn arm | Swing (overhead to forward) | back |
| big_tool | in your drawn arm | Slam (both hands) | back |
| dagger | in your drawn arm | Stab, Stab2, Slash | hip |
| sword | in your drawn arm | Slash, Backslash, Thrust | hip |
| greatsword | in your drawn arm | Overhead, Rising (both hands) | back |
| wand | aims | Flick | hidden |
| spell_book | back hand, held still in front at waist height, upright | Cast (front palm pushes at the cursor; the book stays put) | hip |
| crossbow | aims, one arm | Fire (recoil) | hip |
| bow | aims, back hand on the string | Draw (pull back, release) | back |
| unarmed | (empty hands) | Jab, Cross, Uppercut | |
| block | held small in your drawn arm (blocks, seeds, materials) | Place (a quick reach toward the cursor) | hidden |
| spell | the equipped spellbook in the back hand, held still (like spell_book) | Channel (front arm straight at the cursor; loops while held) | hidden |

Empty hands use the **unarmed** type: clicking punches (jab, cross, uppercut combo). The punches aim: the arm turns toward the cursor, up to 60 degrees up or down (`aim_limit_degrees` on each motion).
`unarmed_attacks` on the Player turns it off; the debug brush (F4) also takes over
empty-hand clicks while it's on.

To regenerate the defaults: `godot --headless --path . --script res://tools/make_item_types.gd -- --force`
(this overwrites your edits; without `--force` existing files are kept; with
`--update-holds` only the hold motions are replaced).

Where stowed items sit is on the PaperDoll: `stow_back_offset/angle`,
`stow_hip_offset/angle`.

**Facing and walking backwards:** while attacking, or holding something that aims, the
character faces the cursor. Moving the other way plays the legs in reverse at
`backpedal_speed` (0.8) of normal speed. Both are on the Player.

## Colors

Recoloring uses a **palette swap**: every color in the art belongs to a group, and the
look says what each group becomes.

- `assets/sprites/scholar_palette.tres` lists the groups: `skin`, `tunic`, `pants`,
  `leather` (boots, belt), `trim`, `hair`. It's generated by
  `tools/make_character_palette.gd`, which guesses each color's group from its hue and
  layer. Open the .tres to fix anything it got wrong.
- A `CharacterLook` (default: `assets/sprites/scholar_look.tres`) sets a target color
  per group. Every shade in the group moves onto the target, keeping its lightness and
  saturation relative to the group's middle shade, so shading survives.
- Colors not in any group are never changed. Keep each group's colors unique (don't use
  the same exact color for skin and boots).
- **Doll Viewer: Colors** randomizes a look to check it.
- **Players choose their colors** on the New Character page (main menu); the colors
  and hairstyle are saved in the character file (`CharacterData.colors`, `hairstyle`)
  and turned into a `CharacterLook` by `CharacterData.make_look()`. Console `color
  <group> <hex>` recolors the character in game.
- The swap shader (`palette_swap.gdshader`) multiplies by the node's modulate passed
  from `vertex()`. (Until Phase 6 it multiplied by `COLOR`, which already holds the
  texture, so the art showed darker than drawn and recolors came out murky.)

## Body types (Phase character-type-2)

Players pick **Body: Masculine / Feminine** on the New Character page. Each body is its
own Aseprite file with the same layers, tags and frame count, imported to its own sheet:

| Body | Aseprite | Sheet |
| --- | --- | --- |
| Masculine (default) | `art/Scholar-casual.aseprite` | `assets/sprites/scholar` |
| Feminine | `art/Scholar-casual-2.aseprite` | `assets/sprites/scholar_f` |

- The list is `BodyTypes.BODIES` (`src/player/doll/body_types.gd`): label, sheet, armor
  suffix. To add a body, import its sheet, add a line there, run `upscale_doll.py` on it
  and `make_armor_art.gd --body=<id>`.
- The body is part of the look: `CharacterData.body` (saved in the character's `look`,
  characters from before load as masculine) becomes `CharacterLook.body`. Setting a look
  with another body makes the doll load that body's sheet by itself
  (`PaperDoll.set_body`, keeping the held item and armor and the render-test variant
  in `sheet_suffix`), so the player, the menu previews and the Equipment window all follow.
- Both bodies share the palette (`scholar_palette.tres`): the feminine art uses only the
  original colors, so recoloring works the same. Keep it that way when editing, or
  rebuild the palette from both sheets.
- The feminine body (drawn by Claude from the Scholar, Patrick refines): narrower chest
  and shoulders, a bust, a pinched waist, hips that flare at the tunic hem, 3 px upper
  arms, smaller hands and 1 px slimmer thighs. The idle/breath torso and arms are hand
  drawn; the jump and jog frames were slimmed by script and may want touch-ups.
- Dev console: `look body feminine`, `look hair ponytail` (saved on the character).

## Hair, helmets, armor

- **Hair** is a sprite on the head: `CharacterLook.hair` (texture, facing right) placed
  at the head's top-left plus `hair_offset`. It moves with the head, sways from its
  top middle and takes the `hair` color group. It draws over the head but under the
  torso and arms, so long hair hangs behind the back. Every .png in
  `assets/sprites/hair/` is a hairstyle choice on the New Character page (file name =
  its name, listed alphabetically); draw them facing right, colored with the hair
  group's three colors (`3b2416`, `5c3a22`, `7d5533`) so they recolor. Hairstyles work
  on every body (the head is the same).
- **Where a hairstyle sits:** `assets/sprites/hair/hair.json` gives each style's
  `"offset"`, its image's top-left relative to the head's top-left in art pixels
  (`CharacterData.hair_offset`). A style without an entry sits at (-1, -2), like Short.
  Long styles start further back (-6) so they show behind the torso.
- **Placeholder hairstyles** (Phase character-type-2): Short (from
  `make_character_palette.gd`), and from `python3 tools/make_hair_art.py`: Buzz, Side
  Part, Spiky (masculine leaning), Curly, Shaggy (either), Bob, Long, Ponytail, Bun,
  Braid (feminine leaning). The tool keeps files that exist (your edits) unless
  `--force`; `--preview=/tmp/hair.png` draws them all. The drawings are ASCII grids in
  the tool.
- **Armor and clothing** use `PaperDoll.add_overlay(part, texture)`: a texture laid out
  like one row of the parts sheet (one 44x64 cell per frame), drawn right over that
  part and following its frames and code poses. For example, a chest piece is an
  overlay on `Torso`, sleeves are overlays on the arm layers, pants on the leg layers.
- An armor item lists its overlays in `ItemData.wear` (part name to texture) and
  `hides_hair` for helmets. `PaperDoll.wear(items)` dresses the doll; the Player and the
  Equipment window preview call it when equipment changes. A code-posed back arm that
  borrows the front arm's pixels also borrows that piece's front arm overlay.
- **Armor fitted per body:** a body with an armor suffix (feminine: `_f`) wears
  `<item>_<part>_f.png` when it exists, else the plain overlay
  (`PaperDoll.fitted_overlay`). Items list only the plain overlay in `wear`.
- **Placeholder armor** (`assets/armor/<item>_<part>.png`) is generated by
  `tools/make_armor_art.gd`: it takes the shape of each part (the top of the head for
  the helmet, angled: down to the neck at the back, above the eyes at the front; the chest and upper arms for the chestplate; the
  legs for the greaves) and fills it as a solid copper plate with its own shading, so
  every frame is covered. Nothing of the clothes underneath shows through. Replace
  them with hand-drawn overlays, same file names and layout:
  ```
  godot --headless --path . --script res://tools/make_armor_art.gd
  godot --headless --path . --script res://tools/make_armor_art.gd -- --body=feminine
  ```
  `--body` takes the shapes from that body's sheet and adds its suffix to the names.
  Iron armor (`iron_*`) is written alongside as the copper recolored tone for tone.

**Why this saves art:** the torso and head barely change between frames, so a helmet or
chest piece needs only the few frames those parts have. Pants follow the legs. Sleeves
follow the arm poses.
