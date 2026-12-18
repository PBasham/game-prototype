// Phase 97, rules rewritten in Phase 112 after Starbound's: the water step (C++ only).
// Water is an amount per tile: VoxelLayer.water maps a tile
// to fresh | salt << 9 in units (16 a cell, 256 a full tile). Sand and bricks stay cells in
// VoxelLayer.tiles; they only take room here.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/color.hpp>
#include <godot_cpp/variant/rect2i.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include <cstdint>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace godot {

class WaterStep : public RefCounted {
	GDCLASS(WaterStep, RefCounted)

public:
	static constexpr int N = 4;
	static constexpr int CELLS = 16;

	void configure(const Dictionary &settings);
	// fn(tile: Vector2i) -> int: 0 open, 1 solid, 2 | shape << 4 shaped, 3 platform; add 8
	// when it mustn't be remembered (land not generated yet), 128 for a sea tile.
	void set_kind_provider(const Callable &fn);
	void forget_kind(const Vector2i &tile);
	void forget_kinds();
	// One step: moves water in `water`, updates `active` (tile -> idle steps). Returns
	// {changed: Array[Vector2i], old, pours, flow, chunks} (changed tiles are woken already
	// and drawn here).
	Dictionary step(Dictionary water, Dictionary tiles, Dictionary active, const Vector2i &center, int64_t tick);
	// Forgets remembered pressure (tests; a world reload).
	void reset_pass();

	// Phase 106: the water picture's data (water.gdshader): per region of 16x16 tiles a
	// 32x16 RGBA8 image (left half d1, right half d2 per tile), kept here so the step can
	// draw what it changes without GDScript. VoxelLayer encodes with the same rules
	// (_encode_water) when the C++ step isn't there.
	void paint_set(const Vector2i &tile, const Color &d1, const Color &d2);
	Array paint_get(const Vector2i &tile);
	// {Vector2i region: PackedByteArray (2048 bytes)} of regions changed since last time.
	Dictionary paint_take_dirty();
	void paint_drop(const Rect2i &tiles);
	void paint_clear();
	// Encodes these tiles (and the rock beside the ones with water) from `water`.
	void encode_tiles(Dictionary water, Dictionary tiles, const Array &list);

	// Phase 112: the pressure a tile of water feels (in tiles of water above it, more or
	// less), or -1 when the step hasn't worked it out. Tests and the F3 overlay.
	double pressure_at(const Vector2i &tile) const;

protected:
	static void _bind_methods();

private:
	struct W {
		int f = 0;
		int s = 0;
		int open = -1;  // open cell mask, -1 = not worked out yet
		int64_t orig = 0;  // packed as it was before this step
		bool dirty = false;
		float p = 0.0f;
		bool p_set = false;
		float p_orig = 0.0f;
	};

	int width_tiles = 1;
	int height_tiles = 1;
	int unit = 16;
	int full = 256;  // 16 * unit
	int sleep_steps = 20;
	bool ocean_endless = true;
	int salt_sink_units = 16;  // units that swap places a step when the heavier is on top
	bool salt_heavier = true;  // from the densities: salt water sinks under fresh
	int sim_radius = 96;
	int max_cells = 40000;
	int fringe_px = 3;
	int flow_min_units = 8;
	int max_flow_events = 400;
	int max_pours = 800;
	Rect2i view;  // tiles on screen (flow events only there)
	int64_t step_count = 0;

	// Phase 112, Starbound's way (see docs/items-and-mining.md, "Water"): each tile has an
	// amount and a pressure. Fractions are of a full tile.
	float lateral = 0.5f;  // share of the difference that moves to a lower neighbor a step
	int lateral_passes = 3;  // leveling passes a step
	float pressure_spread = 0.3f;  // share of a pressure difference evened out a step
	float pressure_push = 0.2f;  // water pushed sideways per tile of pressure difference
	float overfill = 0.25f;  // how much past full a tile can be squeezed
	float overfill_up = 0.1f;  // share of the squeezed extra that leaks up a step (climbing)
	float overfill_side = 0.5f;
	float overfill_down = 0.5f;
	float pressure_liven = 0.02f;  // a pressure change this big keeps a tile awake
	std::unordered_map<int64_t, float> pressure;  // remembered between steps (not saved)
	std::vector<Vector2i> woken;  // tiles to wake after the step (pressure reached them)

	struct Region {
		std::vector<uint8_t> px;
		bool dirty = false;
	};
	std::unordered_map<int64_t, Region> regions;

	Callable kind_fn;
	std::unordered_map<int64_t, int> kinds;

	Dictionary *water_ = nullptr;
	Dictionary *tiles_ = nullptr;
	std::unordered_map<int64_t, W> cache;
	std::vector<Vector2i> changed_list;
	std::unordered_set<int64_t> changed_set;


	static inline int64_t key(int x, int y) { return (int64_t(uint32_t(x)) << 32) | uint32_t(y); }
	static inline int64_t key(const Vector2i &t) { return key(t.x, t.y); }
	int wrap_x(int x) const;
	int kind(const Vector2i &t);
	bool sea(const Vector2i &t);
	W &at(const Vector2i &t);
	int capacity(const Vector2i &t);
	int units(const Vector2i &t);
	bool has_water(const Vector2i &t);
	void set_water(const Vector2i &t, int f, int s);
	void add_water(const Vector2i &t, int f, int s);
	bool falls(const Vector2i &t);
	bool alone(const Vector2i &t);
	// Phase 112.
	float level(const Vector2i &t);  // units / a full tile
	float &pres(const Vector2i &t);  // the tile's pressure (worked out the first time)
	void set_pres(const Vector2i &t, float p);
	// Moves `amount` units, never blending: going down the heavier liquid leaves first, up
	// or sideways the lighter (the layer on top). Returns what moved.
	int move(const Vector2i &from, const Vector2i &to, int amount, int dir_y);
	void sink(const Vector2i &t);  // the heavier liquid swaps under the lighter
	bool coin(const Vector2i &t) const;  // left first or right first, this step
	Vector2i side(const Vector2i &t, int dir) const { return Vector2i(wrap_x(t.x + dir), t.y); }
	void squeeze_out(const Vector2i &t);
	void fall(const Vector2i &t);
	static bool in_shape(int s, double x, double y);
	// The picture (ports of VoxelLayer._encode_water and friends).
	bool generated(const Vector2i &t);
	bool pours(const Vector2i &t);
	static int fill_rows(int open, int amount);
	void water_shape(const Vector2i &t, int out[5]);
	void encode(const Vector2i &t);
	void encode_fringe(const Vector2i &t);
	void put(const Vector2i &t, uint8_t a0, uint8_t a1, uint8_t a2, uint8_t a3, uint8_t b0, uint8_t b1, uint8_t b2, uint8_t b3);
	void paint_after(const std::vector<Vector2i> &list, const std::vector<int64_t> &olds, Array &pours_out);
};

} // namespace godot
