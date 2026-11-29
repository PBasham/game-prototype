// Phase 99: the static light map in C++ (LightJob.run in GDScript is the same work; this
// is the fast one). Sky light and torches (tile objects that glow) over a chunk-aligned
// rectangle; moving lights are drawn by the light shader every frame instead.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>

namespace godot {

class LightStep : public RefCounted {
	GDCLASS(LightStep, RefCounted)

public:
	// inputs: LightJob._inputs(). Returns {bytes: RGBA8 (RGB torches, A sky), solid: one
	// byte a tile, 255 where light is stopped}.
	Dictionary run(const Dictionary &inputs);

protected:
	static void _bind_methods();
};

} // namespace godot
