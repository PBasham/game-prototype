// Phase 107 prototype: Noita-style water on 2x2 world-pixel cells (16 a tile) for one
// rectangle of the world, to see how a real pixel-level liquid looks and costs. Not the
// game's water (WaterStep): a dev lab, started from the console (`cellwater`).
//
// A cell is empty (0), fresh water (1), salt water (2), sea water (3) or solid (255). Each step, bottom
// row first, a water cell falls (up to `fall` cells), else slides down a diagonal, else
// runs sideways up to `disperse` cells toward a drop it can see within `look`
// cells (Noita's dispersion); with no drop in sight it rests, so still water sleeps.
// Salt sinks through fresh. The grid is split into 32x32-cell chunks, each with a dirty
// rect: only chunks where something moved last step are looked at.
//
// Phase 107b, pressure: water touching what moved is grouped into bodies (connected
// cells). If a body has an open spot (an empty cell beside or under it) lower than its
// highest surface cell, up to `pressure_rate` top cells jump to the lowest open spots each
// pressure pass (every `pressure_every` steps). So tanks drain through a hole as a full
// stream and rooms fill fast. Spots: beside the body (widening a layer, even on its own
// water), or past a hole or ledge from water standing on solid ground. With `climb` on,
// also the spot on top of a surface cell: then water rises up shafts and the far side of
// a U-tube to the body's top (Starbound). Off (default): pressure never starts a new
// layer, so water only gets higher where it pours in from above (Terraria-like).
//
// Phase 108, a whole world (dev toggle): the grid is a window that follows the player
// (`shift` moves it by whole 32-cell steps), filled a world chunk at a time (`put_chunk`)
// and kept (`get_rect`/`set_rect`) as it leaves if its water changed (`touched_in`). The
// chunks of a body too big for pressure are skipped for `big_hold` passes, not re-scanned.
// Phase 108c: sea water is its own value (3, drawn like salt); the generator's sea cells
// stay full and take in what lands on them (sea()). Weight: water under water or rock is
// pushed sideways with no drop needed, so spaces fill to their ceilings, never upward.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include <cstdint>
#include <vector>

namespace godot {

class CellWater : public RefCounted {
	GDCLASS(CellWater, RefCounted)

public:
	void setup(const Vector2i &size_cells);
	void set_cell(int x, int y, int v);
	int get_cell(int x, int y) const;
	// Sets a w x h block of cells (a tile is 4 x 4).
	void fill_rect(int x, int y, int w, int h, int v);
	void configure(int fall, int disperse, int look);
	// One step. Returns how many cells moved.
	int step();
	// One byte a cell, row by row (for the picture).
	PackedByteArray bytes() const;
	int water_count() const;
	int dirty_chunks() const;
	void wake_all();
	void configure_pressure(int rate, int every, bool climb, int max_body);
	// Cells moved by pressure in the last step; cells in the bodies it looked at.
	int pressure_moved() const { return last_pmoved; }
	int pressure_scanned() const { return last_pscanned; }
	// Tiles to cells: one byte a tile, 0 air, 255 solid, otherwise bits 0-4 the water's
	// cells (0 to 16, filled from the bottom), bit 5 salt, bit 6 the sea (keeps full).
	void put_tiles(int tx, int ty, int tw, int th, const PackedByteArray &kinds);
	// A rectangle of cells, row by row.
	PackedByteArray get_rect(int x, int y, int rw, int rh) const;
	void set_rect(int x, int y, int rw, int rh, const PackedByteArray &data);
	// Moves the contents by (dx, dy) cells, multiples of 32; what comes in is solid.
	void shift(int dx, int dy);
	void set_big_hold(int passes) { big_hold = passes; }
	// Phase 110: the most a resting cell is pushed sideways a step (cells), reached at
	// `depth_full` cells of water over it.
	void set_weight_reach(int cells) { weight_reach = std::max(cells, 0); }
	void set_depth_full(int cells) { depth_full = std::max(cells, 1); }
	// Phase 110b: cells a falling cell runs along a water surface when it lands.
	void set_land_spread(int cells) { land_spread = std::max(cells, 0); }
	// Phase 108c: the sea cells of a chunk again (generator water 2), after set_rect.
	void set_sea_tiles(int tx, int ty, int size, const PackedByteArray &sea_tiles);
	// True when water moved in that area since it was made (or cleared).
	bool touched_in(int x, int y, int rw, int rh) const;
	void clear_touched(int x, int y, int rw, int rh);
	void put_chunk(int tx, int ty, int size, const PackedInt32Array &blocks, const PackedByteArray &solid,
			const PackedByteArray &sea_tiles, const PackedInt32Array &water, const PackedByteArray &sand);

protected:
	static void _bind_methods();

private:
	static constexpr int CH = 32;
	struct Rect {
		int x0 = 1 << 30, y0 = 1 << 30, x1 = -1, y1 = -1;
		bool any() const { return x1 >= x0; }
		void add(int x, int y) {
			if (x < x0) x0 = x;
			if (y < y0) y0 = y;
			if (x > x1) x1 = x;
			if (y > y1) y1 = y;
		}
		void clear() { x0 = y0 = 1 << 30; x1 = y1 = -1; }
	};

	int w = 0;
	int h = 0;
	int cw = 0;
	int chh = 0;
	int fall = 2;
	int disperse = 5;
	int look = 128;
	int prate = 12;
	int pevery = 1;
	bool climb = false;
	int pmax = 200000;
	int last_pmoved = 0;
	int last_pscanned = 0;
	std::vector<uint32_t> seen;  // pressure pass number a cell was last grouped in
	uint32_t pass = 0;
	bool too_big = false;  // the last body hit pmax: it gets no pressure
	int big_hold = 120;
	int weight_reach = 16;
	int depth_full = 16;
	int land_spread = 3;
	std::vector<uint16_t> fell;  // step a cell last fell (tick & 65535)
	std::vector<int8_t> vel;  // sideways momentum (cells a step) of moving water
	std::vector<uint8_t> pres;  // depth a cell last felt (over it, or passed from beside)  // 2 tiles: the tile water's reach a step
	std::vector<uint32_t> big_chunk;  // pass until which a chunk counts as part of a too-big body
	std::vector<uint8_t> touched;  // per 32-cell chunk: water changed since made
	std::vector<uint8_t> source;  // 1: a cell of the generator's sea (keeps full)
	inline void touch(int x, int y) { if (inside(x, y)) touched[size_t(y / CH) * cw + x / CH] = 1; }
	std::vector<int> visited;
	int sea();
	std::vector<int> stack;
	std::vector<int> tops;
	std::vector<int> opens;
	int pressure();
	void body(int start);
	uint32_t tick = 0;
	std::vector<uint8_t> cells;
	std::vector<uint16_t> stamp;  // tick & 65535 of the step a cell last moved into
	std::vector<Rect> cur;
	std::vector<Rect> next;
	std::vector<Rect> pdirty;  // touched since the last pressure pass

	inline bool inside(int x, int y) const { return x >= 0 && y >= 0 && x < w && y < h; }
	inline uint8_t at(int x, int y) const { return inside(x, y) ? cells[size_t(y) * w + x] : 255; }
	inline bool empty(int x, int y) const { return at(x, y) == 0; }
	// Water that fell in the last two steps: a pixel of a stream (Phase 110b).
	inline bool falling(int x, int y) const {
		uint8_t c = at(x, y);
		return c >= 1 && c <= 3 && uint16_t(uint16_t(tick) - fell[size_t(y) * w + x]) <= 1;
	}
	inline bool passable(int x, int y) const { return empty(x, y) || falling(x, y); }
	void mark(int x, int y);
	void wake_span(int x0, int x1, int y);
	void move(int x, int y, int nx, int ny);
	static inline uint32_t hash(uint32_t a) {
		a ^= a >> 16; a *= 0x7feb352d; a ^= a >> 15; a *= 0x846ca68b; a ^= a >> 16;
		return a;
	}
};

} // namespace godot
