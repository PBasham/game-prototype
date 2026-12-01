class_name BodyTypes
extends RefCounted
## The body types a character can pick on the New Character page (Phase character-type-2).
## Each body is its own Aseprite file imported to its own sheet; everything else (tags,
## joints, hair, colors) works the same on every body.
##
##   masculine  art/Scholar-casual.aseprite   -> assets/sprites/scholar
##   feminine   art/Scholar-casual-2.aseprite -> assets/sprites/scholar_f
##
## Armor overlays are fitted per body: a body with an armor suffix wears
## assets/armor/<item>_<part><suffix>.png when it exists (tools/make_armor_art.gd
## --body=feminine), else the default overlay.
##
## To add a body: import its sheet, add a line to BODIES, run tools/upscale_doll.py on it
## and make_armor_art.gd --body=<id>.

const DEFAULT := &"masculine"

## id -> [label, sheet base path, armor suffix]. Listed in the order the menu cycles.
const BODIES: Dictionary[StringName, Array] = {
	&"masculine": ["Masculine", "res://assets/sprites/scholar", ""],
	&"feminine": ["Feminine", "res://assets/sprites/scholar_f", "_f"],
}


static func ids() -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(BODIES.keys())
	return out


static func valid(body: StringName) -> StringName:
	return body if BODIES.has(body) else DEFAULT


static func label(body: StringName) -> String:
	return String(BODIES[valid(body)][0])


## Sheet base path (add "@x2n" and so on for the upscaled render-test copies).
static func sheet(body: StringName) -> String:
	return String(BODIES[valid(body)][1])


static func armor_suffix(body: StringName) -> String:
	return String(BODIES[valid(body)][2])
