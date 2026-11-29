// Phase 97: the water step in C++ (VoxelLayer.water_step in GDScript is the same rules; this
// is the fast one). Water is an amount per tile, like Terraria: VoxelLayer.water maps a tile
// to fresh | salt << 9 in units (16 a cell, 256 a full tile). Sand and bricks stay cells in
// VoxelLayer.tiles; they only take room here.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/callable.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int64_array.hpp>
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
	// The sideways flow on a tile's right edge (tests and the F3 overlay).
	double flow_at(const Vector2i &tile) const;
	int64_t flow_count() const;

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
	int level_units = 2;
	bool ocean_endless = true;
	int salt_sink_units = 16;
	int sim_radius = 96;
	double budget_ms = 5.0;
	double push = 0.6;
	double momentum = 0.9;
	int settle_max_run = 512;

	Callable kind_fn;
	std::unordered_map<int64_t, int> kinds;
	std::unordered_map<int64_t, double> hflow;  // a tile's right edge, + to the right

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
	void build_pass(Dictionary &active, const Vector2i &center, int64_t tick);
	bool flow(const Vector2i &t, bool flip);
	void edge_flow(const Vector2i &a, const Vector2i &b, std::vector<std::pair<Vector2i, double>> &edges,
			std::unordered_set<int64_t> &in_edges);
	void flow_sideways(const std::vector<Vector2i> &done, std::unordered_set<int64_t> &moving);
	double flow_of(const Vector2i &t) const;
	bool rests(const Vector2i &t);
	void settle_runs(const std::vector<Vector2i> &done, std::unordered_set<int64_t> &moving);
	static bool in_shape(int s, double x, double y);
};

} // namespace godot
