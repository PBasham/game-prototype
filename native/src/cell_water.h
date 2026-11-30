// Phase 107 prototype: Noita-style water on 2x2 world-pixel cells (16 a tile) for one
// rectangle of the world, to see how a real pixel-level liquid looks and costs. Not the
// game's water (WaterStep): a dev lab, started from the console (`cellwater`).
//
// A cell is empty (0), fresh water (1), salt water (2) or solid (255). Each step, bottom
// row first, a water cell falls (up to `fall` cells), else slides down a diagonal, else
// runs sideways up to `disperse` cells toward a drop it can see within `look`
// cells (Noita's dispersion); with no drop in sight it rests, so still water sleeps.
// Salt sinks through fresh. The grid is split into 32x32-cell chunks, each with a dirty
// rect: only chunks where something moved last step are looked at.
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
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
	uint32_t tick = 0;
	std::vector<uint8_t> cells;
	std::vector<uint16_t> stamp;  // tick & 65535 of the step a cell last moved into
	std::vector<Rect> cur;
	std::vector<Rect> next;

	inline bool inside(int x, int y) const { return x >= 0 && y >= 0 && x < w && y < h; }
	inline uint8_t at(int x, int y) const { return inside(x, y) ? cells[size_t(y) * w + x] : 255; }
	inline bool empty(int x, int y) const { return at(x, y) == 0; }
	void mark(int x, int y);
	void wake_span(int x0, int x1, int y);
	void move(int x, int y, int nx, int ny);
	static inline uint32_t hash(uint32_t a) {
		a ^= a >> 16; a *= 0x7feb352d; a ^= a >> 15; a *= 0x846ca68b; a ^= a >> 16;
		return a;
	}
};

} // namespace godot
