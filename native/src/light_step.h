// Phase 99: the static light map in C++ (LightJob.run in GDScript is the same work; this
// is the fast one). Sky light and torches (tile objects that glow) over a chunk-aligned
// rectangle; moving lights are drawn by the light shader every frame instead.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

namespace godot {

class LightStep : public RefCounted {
	GDCLASS(LightStep, RefCounted)

public:
	// inputs: LightJob._inputs(). Returns {bytes: RGBA8 (RGB torches, A sky), solid: one
	// byte a tile, 255 where light is stopped}.
	Dictionary run(const Dictionary &inputs);
	// Phase 99c: moving lights, every frame, Terraria's way: each light seeds its tile (or
	// tiles) with its strength and spreads tile by tile, fading through air and
	// source_solid_factor times faster through blocks. inputs: {window: Rect2i (tiles,
	// from the map's corner), map_size: Vector2i, solid: PackedByteArray (the map's
	// block mask), lights: Array of [Vector2 pos, radius, Color, strength, Array seeds
	// (Vector2i tiles, or empty: the light's own spot)], source_solid_factor,
	// source_curve}. Returns RGB8 bytes for the window.
	PackedByteArray dynamic(const Dictionary &inputs);

protected:
	static void _bind_methods();
};

} // namespace godot
