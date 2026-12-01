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
	ClassDB::bind_method(D_METHOD("get_rect", "x", "y", "w", "h"), &CellWater::get_rect);
	ClassDB::bind_method(D_METHOD("set_rect", "x", "y", "w", "h", "data"), &CellWater::set_rect);
	ClassDB::bind_method(D_METHOD("shift", "dx", "dy"), &CellWater::shift);
	ClassDB::bind_method(D_METHOD("set_big_hold", "passes"), &CellWater::set_big_hold);
	ClassDB::bind_method(D_METHOD("set_weight_reach", "cells"), &CellWater::set_weight_reach);
	ClassDB::bind_method(D_METHOD("set_depth_full", "cells"), &CellWater::set_depth_full);
	ClassDB::bind_method(D_METHOD("set_land_spread", "cells"), &CellWater::set_land_spread);
	ClassDB::bind_method(D_METHOD("set_sea_tiles", "tx", "ty", "size", "sea"), &CellWater::set_sea_tiles);
	ClassDB::bind_method(D_METHOD("touched_in", "x", "y", "w", "h"), &CellWater::touched_in);
	ClassDB::bind_method(D_METHOD("clear_touched", "x", "y", "w", "h"), &CellWater::clear_touched);
	ClassDB::bind_method(D_METHOD("put_chunk", "tx", "ty", "size", "blocks", "solid", "sea", "water", "sand"), &CellWater::put_chunk);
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
	touched.assign(size_t(cw) * chh, 0);
	source.assign(size_t(w) * h, 0);
	vel.assign(size_t(w) * h, 0);
	pres.assign(size_t(w) * h, 0);
	fell.assign(size_t(w) * h, 0);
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
	vel[size_t(y) * w + x] = 0;
	touch(x, y);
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
	std::swap(vel[a], vel[b]);
	std::swap(fell[a], fell[b]);
	stamp[b] = uint16_t(tick);
	stamp[a] = uint16_t(tick);
	touch(x, y);
	touch(nx, ny);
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
					int d = (hash(uint32_t(x) * 73856093u ^ uint32_t(y) * 19349663u ^ tick) & 1) ? 1 : -1;
					// Phase 110, momentum: water pushed out of a body (below) keeps going
					// sideways while it falls, slowing a cell a step: a jet arcs instead
					// of dropping straight down as stripes.
					int v = vel[i];
					if (v != 0 && empty(x, y + 1)) {
						int sv = v > 0 ? 1 : -1;
						int hx = 0;
						while (hx < std::min(std::abs(v), weight_reach) && empty(x + sv * (hx + 1), y)) hx++;
						int fx = x + sv * hx;
						int fy = y;
						while (fy - y < fall && empty(fx, fy + 1)) fy++;
						int nv = hx < std::abs(v) && hx < weight_reach && !empty(x + sv * (hx + 1), y) ? 0 : v - sv;
						if (fx != x || fy != y) {
							move(x, y, fx, fy);
							vel[size_t(fy) * w + fx] = int8_t(nv);
							if (fy != y) fell[size_t(fy) * w + fx] = uint16_t(tick);
							moved++;
							continue;
						}
						vel[i] = 0;
					} else if (v != 0 && at(x, y + 1) != 255) {
						vel[i] = 0;  // Phase 110b: on water, momentum stops (it threw particles)
					} else if (v != 0) {
						// On a rock floor: it keeps sliding, slowing down (water leaving through
						// a hole is still moving when it reaches the edge, and shoots out).
						int sv = v > 0 ? 1 : -1;
						int hx = 0;
						while (hx < std::min(std::abs(v), weight_reach) && empty(x + sv * (hx + 1), y)) hx++;
						if (hx > 0) {
							move(x, y, x + sv * hx, y);
							vel[size_t(y) * w + x + sv * hx] = int8_t(v - sv);
							moved++;
							continue;
						}
						vel[i] = 0;
					}
					// Down: up to `fall` cells, one more now and then (Phase 110: pixels
					// all falling at one speed kept every gap in a stream as a stripe all
					// the way down); salt sinks through fresh.
					int ny = y;
					// (only at a stream's edge, air beside it: a body falling as a block stays
					// a block instead of breaking into noise).
					bool edge = empty(x - 1, y) || empty(x + 1, y);
					int f = fall + (edge ? int((hash(uint32_t(x) * 668265263u ^ uint32_t(y) ^ tick * 374761393u) >> 3) & 1) : 0);
					while (ny - y < f && empty(x, ny + 1)) ny++;
					if (ny != y) {
						// Phase 110b: landing on water, it runs a few cells along the surface
						// (`land_spread`) instead of stopping where it hit: a stream spreads
						// over the pool it falls into.
						int lx = x;
						uint8_t under = at(x, ny + 1);
						if (land_spread > 0 && under >= 1 && under <= 3) {
							for (int s : { d, -d }) {
								int n = 0;
								while (n < land_spread && empty(x + s * (n + 1), ny) && !empty(x + s * (n + 1), ny + 1)) n++;
								if (n > 0) { lx = x + s * n; break; }
							}
						}
						move(x, y, lx, ny);
						fell[size_t(ny) * w + lx] = uint16_t(tick);
						moved++;
						// The water stacked over it falls with it, this step (Phase 110: woken
						// a row a step, a falling body came apart into a cloud of pixels).
						int dy = ny - y;
						for (int yy = y - 1; yy >= 0 && y - yy <= 512; yy--) {
							size_t j = size_t(yy) * w + x;
							uint8_t cj = cells[j];
							if (cj < 1 || cj > 3 || stamp[j] == now || !empty(x, yy + dy)) break;
							move(x, yy, x, yy + dy);
							fell[size_t(yy + dy) * w + x] = uint16_t(tick);
							moved++;
						}
						continue;
					}
					if ((c == 2 || c == 3) && at(x, y + 1) == 1) { move(x, y, x, y + 1); moved++; continue; }
					// Phase 110, depth: water resting on something is pushed sideways by
					// the water stacked over it (or a ceiling over it: water held under rock
					// is under pressure too). Push = depth / `depth_full` of `weight_reach`
					// cells, a little less at random (spray at the edges). Only into cells
					// with nothing wet above them (water above a gap falls into it: gaps
					// rise), never up (shafts stay dry). Surface water (air above) has no
					// push and only flows toward a drop (below), so still water goes still.
					// The pushed cell carries the push as momentum (above).
					int best = 0;
					int bd = 0;
					uint8_t above = at(x, y - 1);
					uint8_t below = at(x, y + 1);
					bool rests = below == 255 || (below >= 1 && below <= 3);
					int depth = 0;
					if (rests && above == 255) {
						depth = depth_full / 2;
					} else if (rests && above >= 1 && above <= 3) {
						// The cell above's depth, plus one (from the last step: counting the
						// column every step cost the whole ocean 16 reads a cell).
						depth = std::min(int(pres[i - size_t(w)]) + 1, depth_full);
					}
					// Pressure passes sideways too: as deep as a wet neighbor, less one
					// (`pres`, kept per cell from earlier steps). The front of water pouring
					// out of a hole has only air over it but the tank behind it.
					if (rests) {
						uint8_t pl = at(x - 1, y), pr = at(x + 1, y);
						int side = 0;
						if (pl >= 1 && pl <= 3) side = std::max(side, int(pres[i - 1]) - 1);
						if (pr >= 1 && pr <= 3) side = std::max(side, int(pres[i + 1]) - 1);
						depth = std::max(depth, side);
					}
					pres[i] = uint8_t(std::min(depth, 255));
					int push = 0;
					if (depth > 0) {
						push = std::max(1, weight_reach * depth / std::max(depth_full, 1));
						uint32_t jr = hash(uint32_t(x) * 2654435761u ^ uint32_t(y) * 40503u ^ tick * 977u);
						push = std::max(1, push * int(7 + (jr % 4)) / 10);
						// Phase 110b: falling water (a stream in the air) doesn't block it: it
						// trades places (a stream used to stand like a wall between a pool and
						// its drain).
						for (int s : { d, -d }) {
							int n = 0;
							while (n < push && passable(x + s * (n + 1), y)) {
								int tx = x + s * (n + 1);
								uint8_t over = at(tx, y - 1);
								if (over >= 1 && over <= 3 && !falling(tx, y - 1)) break;
								n++;
							}
							while (n > 0 && !empty(x + s * n, y) && !falling(x + s * n, y)) n--;
							if (n > 0) { bd = s; best = n; break; }
						}
						if (best > 0) {
							pres[i] = 0;
							move(x, y, x + bd * best, y);
							pres[size_t(y) * w + x + bd * best] = uint8_t(std::max(depth - 1, 0));
							// Momentum only off a rock floor (a hole, a ledge): water spreading
							// over water doesn't fly (landing bodies threw particles).
							vel[size_t(y) * w + x + bd * best] = below == 255 ? int8_t(bd * push) : int8_t(0);
							moved++;
							continue;
						}
					}
					// Diagonal, either way first (after the push: water under pressure at an
					// opening shoots out of it instead of sliding down the edge).
					if (empty(x + d, y + 1)) { move(x, y, x + d, y + 1); moved++; continue; }
					if (empty(x - d, y + 1)) { move(x, y, x - d, y + 1); moved++; continue; }
					// Otherwise sideways only toward a drop (an empty cell below) within
					// `look` cells, moving at most `disperse` a step. No drop in reach: the
					// cell rests, so a flat surface goes still and its chunk sleeps.
					if (best == 0) {
						int bdist = look + 1;
						for (int s : { d, -d }) {
							for (int n = 1; n <= look; n++) {
								if (!passable(x + s * n, y)) break;
								if (empty(x + s * n, y + 1)) {
									if (n < bdist) { bdist = n; bd = s; best = std::min(n, disperse); }
									break;
								}
							}
						}
					}
					if (best > 0) { move(x, y, x + bd * best, y); moved++; }
				}
			}
		}
	}
	moved += sea();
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
			if (c >= 1 && c <= 3) {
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
				// Phase 110: only spots standing on something (pressure levels the
				// surface; spilling out of holes and over edges is depth's, as moving
				// water: pressure dropping batches there made jets).
				if (below == 0) continue;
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
				if (c < 1 || c > 3 || seen[size_t(i)] == pass) continue;
				body(i);
				if (too_big || opens.empty() || tops.empty()) continue;
				// Highest tops first (spread along the row, not left to right: the surface
				// drops evenly), lowest open spots first.
				std::sort(tops.begin(), tops.end(), [this](int a, int b) {
					if (a / w != b / w) return a / w < b / w;
					return hash(uint32_t(a) ^ tick * 2246822519u) < hash(uint32_t(b) ^ tick * 2246822519u);
				});
				std::sort(opens.begin(), opens.end(), [](int a, int b) { return a > b; });
				int n = std::min({ prate, int(tops.size()), int(opens.size()) });
				for (int k = 0; k < n; k++) {
					int t = tops[size_t(k)], o = opens[size_t(k)];
					if (o / w <= t / w) break;  // not lower than this top: level
					if (cells[size_t(o)] != 0 || cells[size_t(t)] == 0) continue;
					cells[size_t(o)] = cells[size_t(t)];
					cells[size_t(t)] = 0;
					touch(t % w, t / w);
					touch(o % w, o / w);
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

// Phase 108c, the sea (cells of value 3, drawn like salt water), near what changed:
// - a sea cell (`source`: the generator's sea) that's empty next to water, or at the
//   window's side, fills with sea water: the sea stays full (endless);
// - other water in a sea cell becomes sea water (fresh water that runs into the sea
//   blends in as it goes);
// - water resting on top of the sea (not a sea cell, on a sea cell full of sea water) is
//   taken in, so the sea stays at its level.
int CellWater::sea() {
	int n = 0;
	for (int ci = 0; ci < cw * chh; ci++) {
		// What changed this step and what was due to be looked at (cells marked at the end
		// of the last step, by pressure or by this: they'd be missed otherwise).
		Rect r = next[size_t(ci)];
		const Rect &c0 = cur[size_t(ci)];
		if (c0.any()) {
			r.add(c0.x0, c0.y0);
			r.add(c0.x1, c0.y1);
		}
		if (!r.any()) continue;
		for (int y = r.y0; y <= r.y1; y++) {
			for (int x = r.x0; x <= r.x1; x++) {
				size_t i = size_t(y) * w + x;
				uint8_t c = cells[i];
				if (source[i]) {
					if (c == 1 || c == 2) {
						cells[i] = 3;
						touch(x, y);
						mark(x, y);
						n++;
					} else if (c == 0) {
						bool wet = false;
						const int nx[4] = { x - 1, x + 1, x, x };
						const int ny[4] = { y, y, y + 1, y - 1 };
						for (int k = 0; k < 4 && !wet; k++) {
							if (!inside(nx[k], ny[k])) { wet = k < 2; continue; }
							uint8_t o = cells[size_t(ny[k]) * w + nx[k]];
							wet = o >= 1 && o <= 3;
						}
						if (wet) {
							cells[i] = 3;
							stamp[i] = uint16_t(tick);
							touch(x, y);
							mark(x, y);
							n++;
						} else {
							mark(x, y);  // look again next step, until water reaches it
						}
					}
				} else if (c == 0) {
					// A gap under a ceiling in sea water (an empty cell with water under
					// it, rock or water over it and sea water beside it) fills: the gaps a
					// flow leaves along a tunnel's ceiling would otherwise wander back and
					// forth. Needs water under it and a ceiling, so the sea never grows a
					// layer on its surface and a shaft never fills this way.
					uint8_t l = at(x - 1, y), rr = at(x + 1, y), b = at(x, y + 1), u = at(x, y - 1);
					if (b >= 1 && b <= 3 && (u == 255 || (u >= 1 && u <= 3)) && (l == 3 || rr == 3)) {
						cells[i] = 3;
						stamp[i] = uint16_t(tick);
						touch(x, y);
						mark(x, y);
						n++;
					}
				} else if (c >= 1 && c <= 3 && inside(x, y + 1)) {
					size_t b = i + size_t(w);
					// Only surface water (air above), so water filling a hole inside the
					// sea (a mined block) isn't taken in and refilled over and over.
					if (source[b] && cells[b] == 3 && at(x, y - 1) == 0) {
						cells[i] = 0;
						touch(x, y);
						mark(x, y);
						n++;
					}
				}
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
				kind = (v & 64) ? 3 : ((v & 32) ? 2 : 1);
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
					vel[idx] = 0;
					source[idx] = sea ? 1 : 0;
					mark(x, y);
				}
			}
		}
	}
}

PackedByteArray CellWater::get_rect(int x, int y, int rw, int rh) const {
	PackedByteArray out;
	out.resize(int64_t(rw) * rh);
	uint8_t *o = out.ptrw();
	for (int j = 0; j < rh; j++) {
		for (int i = 0; i < rw; i++) {
			int px = x + i, py = y + j;
			o[size_t(j) * rw + i] = inside(px, py) ? cells[size_t(py) * w + px] : 255;
		}
	}
	return out;
}

void CellWater::set_rect(int x, int y, int rw, int rh, const PackedByteArray &data) {
	if (data.size() < int64_t(rw) * rh) return;
	const uint8_t *d = data.ptr();
	for (int j = 0; j < rh; j++) {
		for (int i = 0; i < rw; i++) {
			int px = x + i, py = y + j;
			if (!inside(px, py)) continue;
			cells[size_t(py) * w + px] = d[size_t(j) * rw + i];
			vel[size_t(py) * w + px] = 0;
			touch(px, py);  // kept water: keep it again when it leaves
			mark(px, py);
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
	shift_grid<uint8_t>(touched, cw, chh, dx / CH, dy / CH, 0);
	shift_grid<uint8_t>(source, w, h, dx, dy, 0);
	shift_grid<int8_t>(vel, w, h, dx, dy, 0);
	shift_grid<uint8_t>(pres, w, h, dx, dy, 0);
	shift_grid<uint16_t>(fell, w, h, dx, dy, 0);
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

// Marks the sea cells of a world chunk (generator water 2) again, for one restored from
// what was kept (its cells came back, its sea flags didn't).
void CellWater::set_sea_tiles(int tx, int ty, int size, const PackedByteArray &sea_tiles) {
	if (sea_tiles.size() < int64_t(size) * size) return;
	const uint8_t *se = sea_tiles.ptr();
	for (int j = 0; j < size; j++)
		for (int i = 0; i < size; i++) {
			uint8_t v = se[size_t(j) * size + i] == 2 ? 1 : 0;
			for (int cy = 0; cy < 4; cy++)
				for (int cx = 0; cx < 4; cx++) {
					int x = (tx + i) * 4 + cx, y = (ty + j) * 4 + cy;
					if (inside(x, y)) source[size_t(y) * w + x] = v;
				}
		}
}

bool CellWater::touched_in(int x, int y, int rw, int rh) const {
	for (int cy = std::max(y / CH, 0); cy <= std::min((y + rh - 1) / CH, chh - 1); cy++)
		for (int cx = std::max(x / CH, 0); cx <= std::min((x + rw - 1) / CH, cw - 1); cx++)
			if (touched[size_t(cy) * cw + cx]) return true;
	return false;
}

void CellWater::clear_touched(int x, int y, int rw, int rh) {
	for (int cy = std::max(y / CH, 0); cy <= std::min((y + rh - 1) / CH, chh - 1); cy++)
		for (int cx = std::max(x / CH, 0); cx <= std::min((x + rw - 1) / CH, cw - 1); cx++)
			touched[size_t(cy) * cw + cx] = 0;
}

// A world chunk (size x size tiles at tile tx, ty of the window) from its data: block
// ids (solid[id] != 0: solid), the generator's water (2: the sea), the tile water
// (fresh | salt << 9 a tile) and sand (non-zero: solid). Phase 108b: was a GDScript loop.
void CellWater::put_chunk(int tx, int ty, int size, const PackedInt32Array &blocks, const PackedByteArray &solid,
		const PackedByteArray &sea_tiles, const PackedInt32Array &water, const PackedByteArray &sand) {
	int64_t n = int64_t(size) * size;
	if (blocks.size() < n || water.size() < n || sand.size() < n) return;
	PackedByteArray kinds;
	kinds.resize(n);
	uint8_t *k = kinds.ptrw();
	const int32_t *b = blocks.ptr();
	const int32_t *wv = water.ptr();
	const uint8_t *sd = sand.ptr();
	const uint8_t *so = solid.ptr();
	bool has_sea = sea_tiles.size() >= n;
	const uint8_t *se = has_sea ? sea_tiles.ptr() : nullptr;
	for (int64_t i = 0; i < n; i++) {
		int32_t id = b[i];
		if ((id > 0 && id < solid.size() && so[id]) || sd[i]) {
			k[i] = 255;
			continue;
		}
		int fresh = wv[i] & 511, salt = (wv[i] >> 9) & 511;
		int units = fresh + salt;
		int c = std::min((units + 8) / 16, 16);
		uint8_t v = uint8_t(c);
		if (c > 0 && salt * 2 > units) v |= 32;
		if (has_sea && se[i] == 2) v |= 64 | 32 | 16;  // the sea: a full tile, always
		k[i] = v;
	}
	put_tiles(tx, ty, size, size, kinds);
	clear_touched(tx * 4, ty * 4, size * 4, size * 4);
}

PackedByteArray CellWater::bytes() const {
	PackedByteArray out;
	out.resize(int64_t(cells.size()));
	std::copy(cells.begin(), cells.end(), out.ptrw());
	return out;
}

int CellWater::water_count() const {
	int n = 0;
	for (uint8_t c : cells) if (c >= 1 && c <= 3) n++;
	return n;
}

int CellWater::dirty_chunks() const {
	int n = 0;
	for (const Rect &r : next) if (r.any()) n++;
	return n;
}

} // namespace godot
