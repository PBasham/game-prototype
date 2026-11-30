#include "cell_water.h"

#include <godot_cpp/core/class_db.hpp>

#include <algorithm>

namespace godot {

void CellWater::_bind_methods() {
	ClassDB::bind_method(D_METHOD("setup", "size_cells"), &CellWater::setup);
	ClassDB::bind_method(D_METHOD("set_cell", "x", "y", "v"), &CellWater::set_cell);
	ClassDB::bind_method(D_METHOD("get_cell", "x", "y"), &CellWater::get_cell);
	ClassDB::bind_method(D_METHOD("fill_rect", "x", "y", "w", "h", "v"), &CellWater::fill_rect);
	ClassDB::bind_method(D_METHOD("configure", "fall", "disperse", "look"), &CellWater::configure);
	ClassDB::bind_method(D_METHOD("step"), &CellWater::step);
	ClassDB::bind_method(D_METHOD("bytes"), &CellWater::bytes);
	ClassDB::bind_method(D_METHOD("water_count"), &CellWater::water_count);
	ClassDB::bind_method(D_METHOD("dirty_chunks"), &CellWater::dirty_chunks);
	ClassDB::bind_method(D_METHOD("wake_all"), &CellWater::wake_all);
}

void CellWater::setup(const Vector2i &size) {
	w = std::max(size.x, 1);
	h = std::max(size.y, 1);
	cw = (w + CH - 1) / CH;
	chh = (h + CH - 1) / CH;
	cells.assign(size_t(w) * h, 0);
	stamp.assign(size_t(w) * h, 0);
	cur.assign(size_t(cw) * chh, Rect());
	next.assign(size_t(cw) * chh, Rect());
}

void CellWater::configure(int f, int d, int l) {
	fall = std::max(f, 1);
	disperse = std::max(d, 1);
	look = std::max(l, disperse);
}

void CellWater::mark(int x, int y) {
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			int px = x + dx, py = y + dy;
			if (!inside(px, py)) continue;
			next[size_t(py / CH) * cw + px / CH].add(px, py);
		}
	}
}

void CellWater::set_cell(int x, int y, int v) {
	if (!inside(x, y)) return;
	cells[size_t(y) * w + x] = uint8_t(v);
	mark(x, y);
}

int CellWater::get_cell(int x, int y) const { return at(x, y); }

void CellWater::fill_rect(int x, int y, int rw, int rh, int v) {
	for (int j = y; j < y + rh; j++) {
		for (int i = x; i < x + rw; i++) {
			set_cell(i, j, v);
		}
	}
}

void CellWater::wake_all() {
	for (int i = 0; i < cw * chh; i++) {
		Rect &r = next[size_t(i)];
		int cx = (i % cw) * CH, cy = (i / cw) * CH;
		r.add(cx, cy);
		r.add(std::min(cx + CH - 1, w - 1), std::min(cy + CH - 1, h - 1));
	}
}

void CellWater::move(int x, int y, int nx, int ny) {
	size_t a = size_t(y) * w + x, b = size_t(ny) * w + nx;
	std::swap(cells[a], cells[b]);
	stamp[b] = uint16_t(tick);
	stamp[a] = uint16_t(tick);
	mark(x, y);
	mark(nx, ny);
	// The cell just left is a new drop for resting water up to `look` cells away on
	// the row above, and an opened path for water on its own row: wake both spans.
	wake_span(x - look, x + look, y - 1);
	wake_span(x - look, x + look, y);
}

void CellWater::wake_span(int x0, int x1, int y) {
	if (y < 0 || y >= h) return;
	x0 = std::max(x0, 0);
	x1 = std::min(x1, w - 1);
	int cy = y / CH;
	for (int cx = x0 / CH; cx <= x1 / CH; cx++) {
		Rect &r = next[size_t(cy) * cw + cx];
		r.add(std::max(x0, cx * CH), y);
		r.add(std::min(x1, cx * CH + CH - 1), y);
	}
}

int CellWater::step() {
	tick++;
	std::swap(cur, next);
	for (Rect &r : next) r.clear();
	int moved = 0;
	uint16_t now = uint16_t(tick);
	// Bottom chunk row first; inside each dirty rect, bottom row first.
	for (int cy = chh - 1; cy >= 0; cy--) {
		for (int cx = 0; cx < cw; cx++) {
			Rect r = cur[size_t(cy) * cw + cx];
			if (!r.any()) continue;
			for (int y = r.y1; y >= r.y0; y--) {
				bool rightward = ((y + tick) & 1) != 0;
				for (int k = 0; k <= r.x1 - r.x0; k++) {
					int x = rightward ? r.x0 + k : r.x1 - k;
					size_t i = size_t(y) * w + x;
					uint8_t c = cells[i];
					if (c == 0 || c == 255 || stamp[i] == now) continue;
					// Down: up to `fall` cells; salt sinks through fresh.
					int ny = y;
					while (ny - y < fall && empty(x, ny + 1)) ny++;
					if (ny != y) { move(x, y, x, ny); moved++; continue; }
					if (c == 2 && at(x, y + 1) == 1) { move(x, y, x, y + 1); moved++; continue; }
					// Diagonal, either way first.
					int d = (hash(uint32_t(x) * 73856093u ^ uint32_t(y) * 19349663u ^ tick) & 1) ? 1 : -1;
					if (empty(x + d, y + 1)) { move(x, y, x + d, y + 1); moved++; continue; }
					if (empty(x - d, y + 1)) { move(x, y, x - d, y + 1); moved++; continue; }
					// Sideways: only toward a drop (an empty cell below) within `look`
					// cells, moving at most `disperse` a step. No drop in reach: the
					// cell rests, so a flat surface goes still and its chunk sleeps.
					int best = 0;
					int bd = 0;
					int bdist = look + 1;
					for (int s : { d, -d }) {
						for (int n = 1; n <= look; n++) {
							if (!empty(x + s * n, y)) break;
							if (empty(x + s * n, y + 1)) {
								if (n < bdist) { bdist = n; bd = s; best = std::min(n, disperse); }
								break;
							}
						}
					}
					if (best > 0) { move(x, y, x + bd * best, y); moved++; }
				}
			}
		}
	}
	return moved;
}

PackedByteArray CellWater::bytes() const {
	PackedByteArray out;
	out.resize(int64_t(cells.size()));
	std::copy(cells.begin(), cells.end(), out.ptrw());
	return out;
}

int CellWater::water_count() const {
	int n = 0;
	for (uint8_t c : cells) if (c == 1 || c == 2) n++;
	return n;
}

int CellWater::dirty_chunks() const {
	int n = 0;
	for (const Rect &r : next) if (r.any()) n++;
	return n;
}

} // namespace godot
