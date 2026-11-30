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
	ClassDB::bind_method(D_METHOD("configure_pressure", "rate", "every", "climb", "max_body"), &CellWater::configure_pressure);
	ClassDB::bind_method(D_METHOD("pressure_moved"), &CellWater::pressure_moved);
	ClassDB::bind_method(D_METHOD("pressure_scanned"), &CellWater::pressure_scanned);
	ClassDB::bind_method(D_METHOD("put_tiles", "tx", "ty", "tw", "th", "kinds"), &CellWater::put_tiles);
	ClassDB::bind_method(D_METHOD("get_rect", "x", "y", "w", "h", "which"), &CellWater::get_rect);
	ClassDB::bind_method(D_METHOD("set_rect", "x", "y", "w", "h", "data", "which"), &CellWater::set_rect);
	ClassDB::bind_method(D_METHOD("shift", "dx", "dy"), &CellWater::shift);
	ClassDB::bind_method(D_METHOD("set_big_hold", "passes"), &CellWater::set_big_hold);
}

void CellWater::setup(const Vector2i &size) {
	w = std::max(size.x, 1);
	h = std::max(size.y, 1);
	cw = (w + CH - 1) / CH;
	chh = (h + CH - 1) / CH;
	cells.assign(size_t(w) * h, 0);
	stamp.assign(size_t(w) * h, 0);
	seen.assign(size_t(w) * h, 0);
	big_chunk.assign(size_t(cw) * chh, 0);
	source.assign(size_t(w) * h, 0);
	cur.assign(size_t(cw) * chh, Rect());
	next.assign(size_t(cw) * chh, Rect());
	pdirty.assign(size_t(cw) * chh, Rect());
}

void CellWater::configure(int f, int d, int l) {
	fall = std::max(f, 1);
	disperse = std::max(d, 1);
	look = std::max(l, disperse);
}

void CellWater::configure_pressure(int rate, int every, bool c, int max_body) {
	prate = std::max(rate, 0);
	pevery = std::max(every, 1);
	climb = c;
	pmax = std::max(max_body, 1);
}

void CellWater::mark(int x, int y) {
	for (int dy = -1; dy <= 1; dy++) {
		for (int dx = -1; dx <= 1; dx++) {
			int px = x + dx, py = y + dy;
			if (!inside(px, py)) continue;
			next[size_t(py / CH) * cw + px / CH].add(px, py);
			pdirty[size_t(py / CH) * cw + px / CH].add(px, py);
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
		pdirty[size_t(i)] = r;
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
		Rect &p = pdirty[size_t(cy) * cw + cx];
		p.add(std::max(x0, cx * CH), y);
		p.add(std::min(x1, cx * CH + CH - 1), y);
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
	moved += refill();
	last_pmoved = 0;
	last_pscanned = 0;
	if (prate > 0 && tick % uint32_t(pevery) == 0) moved += pressure();
	return moved;
}

// Groups the body around `start` (4-connected water), collecting its surface cells
// (empty above) into `tops` and the empty cells beside or under it (and above it, with
// `climb`) into `opens`. Stops growing past `pmax` cells (then it is left alone).
void CellWater::body(int start) {
	tops.clear();
	opens.clear();
	stack.clear();
	visited.clear();
	too_big = false;
	stack.push_back(start);
	seen[size_t(start)] = pass;
	while (!stack.empty()) {
		int i = stack.back();
		stack.pop_back();
		visited.push_back(i);
		int x = i % w, y = i / w;
		const int nx[4] = { x - 1, x + 1, x, x };
		const int ny[4] = { y, y, y + 1, y - 1 };
		for (int k = 0; k < 4; k++) {
			if (!inside(nx[k], ny[k])) continue;
			int j = ny[k] * w + nx[k];
			uint8_t c = cells[size_t(j)];
			if (c == 1 || c == 2) {
				if (seen[size_t(j)] != pass) {
					seen[size_t(j)] = pass;
					stack.push_back(j);
				}
			} else if (c == 0) {
				if (k == 3) {
					tops.push_back(i);  // a surface cell
					if (climb && seen[size_t(j)] != pass) {
						seen[size_t(j)] = pass;
						opens.push_back(j);  // rising: the spot on top
					}
					continue;
				}
				// Only spots beside the body: one under it is a drop, which falling already
				// handles. A spot beside it on the same row widens a layer that's already
				// there, so water that pours in from above fills a room fast; only `climb`
				// may start a new layer on top (the spot above a surface cell, above).
				if (k == 2 || seen[size_t(j)] == pass) continue;
				uint8_t below = at(nx[k], ny[k] + 1);
				// Air under the spot: only a spill, from a body cell standing on solid
				// ground (water at a hole or a ledge's edge; never a falling stream).
				if (below == 0 && at(x, y + 1) != 255) continue;
				seen[size_t(j)] = pass;
				opens.push_back(j);
			}
		}
		if (int(visited.size()) > pmax) {
			// Too big: no pressure, and the chunks it reached are left alone for
			// `big_hold` passes (re-scanning an ocean every pass is what costs).
			too_big = true;
			for (int v : visited) big_chunk[size_t((v / w) / CH) * cw + (v % w) / CH] = pass + uint32_t(big_hold);
			break;
		}
	}
	last_pscanned += int(visited.size());
}

int CellWater::pressure() {
	pass++;
	if (pass == 0) {
		std::fill(seen.begin(), seen.end(), 0u);
		std::fill(big_chunk.begin(), big_chunk.end(), 0u);
		pass = 1;
	}
	int moved = 0;
	for (int ci = 0; ci < cw * chh; ci++) {
		Rect r = pdirty[size_t(ci)];
		pdirty[size_t(ci)].clear();
		if (!r.any() || big_chunk[size_t(ci)] > pass) continue;
		for (int y = r.y0; y <= r.y1; y++) {
			for (int x = r.x0; x <= r.x1; x++) {
				int i = y * w + x;
				uint8_t c = cells[size_t(i)];
				if ((c != 1 && c != 2) || seen[size_t(i)] == pass) continue;
				body(i);
				if (too_big || opens.empty() || tops.empty()) continue;
				// Highest tops first, lowest open spots first.
				std::sort(tops.begin(), tops.end());
				std::sort(opens.begin(), opens.end(), [](int a, int b) { return a > b; });
				int n = std::min({ prate, int(tops.size()), int(opens.size()) });
				for (int k = 0; k < n; k++) {
					int t = tops[size_t(k)], o = opens[size_t(k)];
					if (o / w <= t / w) break;  // not lower than this top: level
					if (cells[size_t(o)] != 0 || cells[size_t(t)] == 0) continue;
					cells[size_t(o)] = cells[size_t(t)];
					cells[size_t(t)] = 0;
					stamp[size_t(o)] = uint16_t(tick);
					mark(t % w, t / w);
					mark(o % w, o / w);
					wake_span(t % w - look, t % w + look, t / w - 1);
					wake_span(t % w - look, t % w + look, t / w);
					moved++;
				}
			}
		}
	}
	last_pmoved = moved;
	return moved;
}

// The sea keeps full: an empty sea cell next to water (or at the window's edge) fills
// with salt. Only cells near what moved this step are looked at.
int CellWater::refill() {
	int n = 0;
	for (int ci = 0; ci < cw * chh; ci++) {
		Rect r = next[size_t(ci)];
		if (!r.any()) continue;
		for (int y = r.y0; y <= r.y1; y++) {
			for (int x = r.x0; x <= r.x1; x++) {
				size_t i = size_t(y) * w + x;
				if (cells[i] != 0 || !source[i]) continue;
				bool wet = false;
				const int nx[4] = { x - 1, x + 1, x, x };
				const int ny[4] = { y, y, y + 1, y - 1 };
				for (int k = 0; k < 4 && !wet; k++) {
					if (!inside(nx[k], ny[k])) { wet = k < 2; continue; }
					uint8_t c = cells[size_t(ny[k]) * w + nx[k]];
					wet = c == 1 || c == 2;
				}
				if (!wet) continue;
				cells[i] = 2;
				stamp[i] = uint16_t(tick);
				mark(x, y);
				n++;
			}
		}
	}
	return n;
}

void CellWater::put_tiles(int tx, int ty, int tw, int th, const PackedByteArray &kinds) {
	if (kinds.size() < int64_t(tw) * th) return;
	const uint8_t *k = kinds.ptr();
	for (int j = 0; j < th; j++) {
		for (int i = 0; i < tw; i++) {
			uint8_t v = k[size_t(j) * tw + i];
			int x0 = (tx + i) * 4, y0 = (ty + j) * 4;
			int water = 0;
			uint8_t kind = 0;
			bool sea = false;
			if (v == 255) {
				kind = 255;
			} else if (v != 0) {
				water = std::min(int(v & 31), 16);
				kind = (v & 32) ? 2 : 1;
				sea = (v & 64) != 0;
			}
			int rows = (water + 3) / 4;
			for (int cy = 0; cy < 4; cy++) {
				for (int cx = 0; cx < 4; cx++) {
					int x = x0 + cx, y = y0 + cy;
					if (!inside(x, y)) continue;
					size_t idx = size_t(y) * w + x;
					uint8_t c = kind == 255 ? 255 : (cy >= 4 - rows ? kind : 0);
					cells[idx] = c;
					source[idx] = sea ? 1 : 0;
					mark(x, y);
				}
			}
		}
	}
}

PackedByteArray CellWater::get_rect(int x, int y, int rw, int rh, int which) const {
	PackedByteArray out;
	out.resize(int64_t(rw) * rh);
	uint8_t *o = out.ptrw();
	const std::vector<uint8_t> &src = which == 1 ? source : cells;
	for (int j = 0; j < rh; j++) {
		for (int i = 0; i < rw; i++) {
			int px = x + i, py = y + j;
			o[size_t(j) * rw + i] = inside(px, py) ? src[size_t(py) * w + px] : (which == 1 ? 0 : 255);
		}
	}
	return out;
}

void CellWater::set_rect(int x, int y, int rw, int rh, const PackedByteArray &data, int which) {
	if (data.size() < int64_t(rw) * rh) return;
	const uint8_t *d = data.ptr();
	std::vector<uint8_t> &dst = which == 1 ? source : cells;
	for (int j = 0; j < rh; j++) {
		for (int i = 0; i < rw; i++) {
			int px = x + i, py = y + j;
			if (!inside(px, py)) continue;
			dst[size_t(py) * w + px] = d[size_t(j) * rw + i];
			if (which == 0) mark(px, py);
		}
	}
}

template <typename T>
static void shift_grid(std::vector<T> &g, int w, int h, int dx, int dy, T fill) {
	std::vector<T> out(g.size(), fill);
	for (int y = 0; y < h; y++) {
		int sy = y + dy;
		if (sy < 0 || sy >= h) continue;
		for (int x = 0; x < w; x++) {
			int sx = x + dx;
			if (sx < 0 || sx >= w) continue;
			out[size_t(y) * w + x] = g[size_t(sy) * w + sx];
		}
	}
	g.swap(out);
}

// New content at (x, y) is what was at (x + dx, y + dy): moving the window right by dx.
void CellWater::shift(int dx, int dy) {
	shift_grid<uint8_t>(cells, w, h, dx, dy, 255);
	shift_grid<uint8_t>(source, w, h, dx, dy, 0);
	shift_grid<uint16_t>(stamp, w, h, dx, dy, 0);
	std::fill(seen.begin(), seen.end(), 0u);
	std::fill(big_chunk.begin(), big_chunk.end(), 0u);
	pass = 0;
	int cdx = dx / CH, cdy = dy / CH;
	auto move_rects = [&](std::vector<Rect> &rs) {
		std::vector<Rect> out(rs.size());
		for (int cy = 0; cy < chh; cy++) {
			for (int cx = 0; cx < cw; cx++) {
				int sx = cx + cdx, sy = cy + cdy;
				if (sx < 0 || sy < 0 || sx >= cw || sy >= chh) continue;
				Rect r = rs[size_t(sy) * cw + sx];
				if (r.any()) {
					r.x0 -= dx; r.x1 -= dx; r.y0 -= dy; r.y1 -= dy;
				}
				out[size_t(cy) * cw + cx] = r;
			}
		}
		rs.swap(out);
	};
	move_rects(next);
	move_rects(pdirty);
	for (Rect &r : cur) r.clear();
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
