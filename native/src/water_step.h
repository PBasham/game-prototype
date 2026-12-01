// Phase 97: the water step in C++ (VoxelLayer.water_step in GDScript is the same rules; this
// is the fast one). Water is an amount per tile, like Terraria: VoxelLayer.water maps a tile
// to fresh | salt << 9 in units (16 a cell, 256 a full tile). Sand and bricks stay cells in
// VoxelLayer.tiles; they only take room here.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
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
	// One step (or part of a pass): moves water in `water`, updates `active` (tile -> idle
	// steps). Returns {changed: Array[Vector2i]} (woken already; VoxelLayer repaints them).
	Dictionary step(Dictionary water, Dictionary tiles, Dictionary active, const Vector2i &center, int64_t tick);
	// Starts a new pass next step and forgets every flow (tests; a world reload).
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

	// Phase 111: falling water as drops. Water falling into open air (an empty tile with
	// room under it) leaves the tiles as drops (`unit` water each, a 2x2-pixel pixel) that
	// fly with gravity and go back into the tile they land in (on water or ground). They
	// live in step() (configure: drops, drop_gravity, drop_max_speed, drop_launch_speed,
	// max_drops). Also there: drawn water eases toward the real amount (`ease_units` a
	// step), so tiles fill and empty smoothly instead of popping.
	int drops_count() const { return int(drops.size()); }
	int drops_units() const {
		int n = 0;
		for (const Drop &d : drops) {
			n += d.f + d.s;
		}
		return n;
	}
	// True while drops fly or drawn water is easing: keep calling step().
	bool busy() const { return !drops.empty() || !easing.empty(); }
	// MultiMesh buffer (Transform2D + Color, 12 floats an instance) for `capacity`
	// instances, drops first; x drawn nearest `center_x` (world pixels, the world wraps).
	PackedFloat32Array drops_buffer(int capacity, double center_x, double world_w, const Color &fresh, const Color &salt);
	// Puts every drop into the tile it's in (or the open one above): saving, unloading.
	void drops_flush(Dictionary water, Dictionary tiles);

protected:
	static void _bind_methods();

private:
	struct W {
		int f = 0;
		int s = 0;
		int open = -1;  // open cell mask, -1 = not worked out yet
		int64_t orig = 0;  // packed as it was before this step
		bool dirty = false;
	};

	int width_tiles = 1;
	int height_tiles = 1;
	int unit = 16;
	int sleep_steps = 20;
	bool ocean_endless = true;
	int salt_sink_units = 16;
	int sim_radius = 96;
	double budget_ms = 5.0;
	int passes = 4;
	int reach = 3;
	int64_t pass_count = 0;
	int settle_max_run = 512;
	int momentum_tiles = 3;
	int fringe_px = 3;
	int flow_min_units = 8;
	int max_flow_events = 400;
	int max_pours = 800;
	Rect2i view;  // tiles on screen (flow events only there)
	std::unordered_map<int64_t, int> mom;  // Phase 106 momentum, tile -> dir * tiles left

	struct Drop {
		float x, y, vx, vy;  // world pixels, pixels a step
		uint16_t f, s;
	};
	std::vector<Drop> drops;
	bool drops_on = true;
	float drop_gravity = 0.12f;
	float drop_max_speed = 4.0f;
	float drop_launch_speed = 1.5f;
	int max_drops = 20000;
	int ease_units = 32;
	struct Ease {
		int shown;
		bool salt;
	};
	std::unordered_map<int64_t, Ease> easing;  // drawn amount of tiles still easing
	PackedFloat32Array landed_out;  // x, y, speed of drops that hit water (splashes)
	bool launch(const Vector2i &from, int f, int s, int dir, float speed);
	void step_drops();
	void land(Drop &d, const Vector2i &t);
	Vector2i tile_at(float x, float y) const;
	void ease_pass();
	void encode_shown(const Vector2i &t, const Ease &e);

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

	std::vector<Vector2i> pending;
	size_t pending_at = 0;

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
	bool on_water(const Vector2i &t);
	void build_pass(Dictionary &active, const Vector2i &center, bool rightward);
	bool flow(const Vector2i &t, bool flip);
	bool spread(const Vector2i &t, int &f, int &s);
	bool rests(const Vector2i &t);
	void settle_runs(const std::vector<Vector2i> &done, std::unordered_set<int64_t> &moving);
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
