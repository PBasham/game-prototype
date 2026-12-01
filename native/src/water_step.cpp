#include "water_step.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>

#include <algorithm>
#include <chrono>
#include <cmath>

namespace godot {

void WaterStep::_bind_methods() {
	ClassDB::bind_method(D_METHOD("configure", "settings"), &WaterStep::configure);
	ClassDB::bind_method(D_METHOD("set_kind_provider", "fn"), &WaterStep::set_kind_provider);
	ClassDB::bind_method(D_METHOD("forget_kind", "tile"), &WaterStep::forget_kind);
	ClassDB::bind_method(D_METHOD("forget_kinds"), &WaterStep::forget_kinds);
	ClassDB::bind_method(D_METHOD("step", "water", "tiles", "active", "center", "tick"), &WaterStep::step);
	ClassDB::bind_method(D_METHOD("reset_pass"), &WaterStep::reset_pass);
	ClassDB::bind_method(D_METHOD("paint_set", "tile", "d1", "d2"), &WaterStep::paint_set);
	ClassDB::bind_method(D_METHOD("paint_get", "tile"), &WaterStep::paint_get);
	ClassDB::bind_method(D_METHOD("paint_take_dirty"), &WaterStep::paint_take_dirty);
	ClassDB::bind_method(D_METHOD("paint_drop", "tiles"), &WaterStep::paint_drop);
	ClassDB::bind_method(D_METHOD("paint_clear"), &WaterStep::paint_clear);
	ClassDB::bind_method(D_METHOD("encode_tiles", "water", "tiles", "list"), &WaterStep::encode_tiles);
	ClassDB::bind_method(D_METHOD("drops_count"), &WaterStep::drops_count);
	ClassDB::bind_method(D_METHOD("drops_units"), &WaterStep::drops_units);
	ClassDB::bind_method(D_METHOD("busy"), &WaterStep::busy);
	ClassDB::bind_method(D_METHOD("drops_buffer", "capacity", "center_x", "world_w", "fresh", "salt"), &WaterStep::drops_buffer);
	ClassDB::bind_method(D_METHOD("drops_flush", "water", "tiles"), &WaterStep::drops_flush);
}

void WaterStep::configure(const Dictionary &s) {
	width_tiles = int(s.get("width_tiles", 1));
	height_tiles = int(s.get("height_tiles", 1));
	unit = int(s.get("unit", 16));
	sleep_steps = int(s.get("sleep_steps", 20));
	ocean_endless = bool(s.get("ocean_endless", true));
	salt_sink_units = int(s.get("salt_sink_units", 16));
	sim_radius = int(s.get("sim_radius_tiles", 96));
	budget_ms = double(s.get("step_budget_ms", 5.0));
	passes = std::max(1, int(s.get("passes", 4)));
	reach = std::clamp(int(s.get("reach", 3)), 1, 3);
	settle_max_run = int(s.get("settle_max_run", 512));
	momentum_tiles = int(s.get("momentum_tiles", 3));
	fringe_px = int(s.get("fringe_px", 3));
	flow_min_units = int(s.get("flow_min_units", 8));
	max_flow_events = int(s.get("max_flow_events", 400));
	view = Rect2i(s.get("view", Rect2i()));
	drops_on = bool(s.get("drops", false));
	drop_gravity = float(double(s.get("drop_gravity", 0.12)));
	drop_max_speed = float(double(s.get("drop_max_speed", 4.0)));
	drop_launch_speed = float(double(s.get("drop_launch_speed", 1.5)));
	max_drops = int(s.get("max_drops", 20000));
	ease_units = int(s.get("ease_units", 0));
	if (ease_units <= 0) {
		easing.clear();
	}
}

void WaterStep::set_kind_provider(const Callable &fn) { kind_fn = fn; }

void WaterStep::forget_kind(const Vector2i &t) { kinds.erase(key(wrap_x(t.x), t.y)); }

void WaterStep::forget_kinds() { kinds.clear(); }

void WaterStep::reset_pass() {
	pending.clear();
	pending_at = 0;
	pass_count = 0;
	mom.clear();
	drops.clear();  // Phase 111: the water was replaced (load, reset), so nothing is in the air
	easing.clear();
}

int WaterStep::wrap_x(int x) const {
	int r = x % width_tiles;
	return r < 0 ? r + width_tiles : r;
}

int WaterStep::kind(const Vector2i &t) {
	if (t.y < 0 || t.y >= height_tiles) {
		return 1;
	}
	int64_t k = key(t);
	auto it = kinds.find(k);
	if (it != kinds.end()) {
		return it->second;
	}
	int v = kind_fn.is_valid() ? int(kind_fn.call(t)) : 0;
	if (v & 8) {
		return v & ~8;  // not generated yet: solid for now, ask again later
	}
	kinds[k] = v;
	return v;
}

bool WaterStep::sea(const Vector2i &t) { return ocean_endless && (kind(t) & 128) != 0; }

bool WaterStep::in_shape(int s, double x, double y) {
	switch (s) {
		case 1: return y >= 4.0;
		case 2: return y < 4.0;
		case 3: return y >= x;
		case 4: return x + y >= 8.0;
		case 5: return x + y < 8.0;
		case 6: return y < x;
	}
	return true;
}

WaterStep::W &WaterStep::at(const Vector2i &t) {
	int64_t k = key(t);
	auto it = cache.find(k);
	if (it != cache.end()) {
		return it->second;
	}
	W &w = cache[k];
	Variant v = water_->get(t, Variant());
	if (v.get_type() == Variant::INT) {
		int64_t p = v;
		w.f = int(p & 511);
		w.s = int((p >> 9) & 511);
		w.orig = p;
	}
	return w;
}

int WaterStep::capacity(const Vector2i &t) {
	if (t.y < 0 || t.y >= height_tiles) {
		return 0;
	}
	W &w = at(t);
	if (w.open < 0) {
		int k = kind(t) & 127;
		int mask = 0;
		if ((k & 7) != 1) {
			mask = 0xFFFF;
			if ((k & 7) == 2) {
				int s = (k >> 4) & 7;
				for (int i = 0; i < CELLS; i++) {
					if (in_shape(s, (i % N) * 2 + 1.0, (i / N) * 2 + 1.0)) {
						mask &= ~(1 << i);
					}
				}
			} else if ((k & 7) == 3) {
				mask &= ~0xF;
			}
			Variant v = tiles_->get(t, Variant());
			if (v.get_type() == Variant::PACKED_BYTE_ARRAY) {
				PackedByteArray arr = v;
				if (arr.size() == CELLS) {
					const uint8_t *p = arr.ptr();
					for (int i = 0; i < CELLS; i++) {
						if (p[i] != 0) {
							mask &= ~(1 << i);
						}
					}
				}
			}
		}
		w.open = mask;
	}
	int n = 0;
	for (int m = w.open; m != 0; m &= m - 1) {
		n++;
	}
	return n * unit;
}

int WaterStep::units(const Vector2i &t) {
	W &w = at(t);
	return w.f + w.s;
}

bool WaterStep::has_water(const Vector2i &t) { return units(t) > 0; }

void WaterStep::set_water(const Vector2i &t, int f, int s) {
	W &w = at(t);
	f = std::max(f, 0);
	s = std::max(s, 0);
	if (f == w.f && s == w.s && f + s == 0) {
		return;
	}
	w.f = f;
	w.s = s;
	w.dirty = true;
	int64_t k = key(t);
	if (changed_set.insert(k).second) {
		changed_list.push_back(t);
	}
}

void WaterStep::add_water(const Vector2i &t, int f, int s) {
	if (f + s <= 0) {
		return;
	}
	W &w = at(t);
	set_water(t, w.f + f, w.s + s);
}

bool WaterStep::falls(const Vector2i &t) {
	Vector2i below(t.x, t.y + 1);
	return below.y < height_tiles && capacity(below) > units(below);
}

bool WaterStep::on_water(const Vector2i &t) {
	Vector2i below(t.x, t.y + 1);
	return below.y < height_tiles && units(below) > 0 && units(below) >= capacity(below);
}

bool WaterStep::alone(const Vector2i &t) {
	return !has_water(Vector2i(wrap_x(t.x - 1), t.y)) && !has_water(Vector2i(wrap_x(t.x + 1), t.y));
}

void WaterStep::build_pass(Dictionary &active, const Vector2i &center, bool rightward) {
	pending.clear();
	pending_at = 0;
	Array keys = active.keys();
	int64_t n = keys.size();
	pending.reserve(size_t(n));
	int w = width_tiles;
	for (int64_t i = 0; i < n; i++) {
		Vector2i t = keys[i];
		if (sim_radius > 0 && center.y > -(1 << 29)) {
			int dx = ((t.x - center.x + w / 2) % w + w) % w - w / 2;
			if (std::abs(dx) > sim_radius || std::abs(t.y - center.y) > sim_radius) {
				continue;
			}
		}
		pending.push_back(t);
	}
	// Phase 106: water above a falling tile falls in the same pass (no stripes).
	std::unordered_set<int64_t> seen;
	for (const Vector2i &t : pending) {
		seen.insert(key(t));
	}
	size_t base_n = pending.size();
	for (size_t i = 0; i < base_n; i++) {
		Vector2i t = pending[i];
		if (!has_water(t) || !falls(t)) {
			continue;
		}
		Vector2i u(t.x, t.y - 1);
		while (u.y >= 0 && has_water(u) && !seen.count(key(u))) {
			seen.insert(key(u));
			pending.push_back(u);
			active[u] = 0;
			u.y -= 1;
		}
	}
	std::sort(pending.begin(), pending.end(), [rightward](const Vector2i &a, const Vector2i &b) {
		if (a.y != b.y) {
			return a.y > b.y;
		}
		return rightward ? a.x < b.x : a.x > b.x;
	});
}

// VoxelLayer._flow: overflow, the sea, falling, salt sinking, films. True if it changed.
bool WaterStep::flow(const Vector2i &t, bool flip) {
	W &w0 = at(t);
	int f = w0.f;
	int s = w0.s;
	int cap = capacity(t);
	bool changed = false;
	Vector2i above(t.x, t.y - 1);
	Vector2i below(t.x, t.y + 1);
	Vector2i sides[2] = { Vector2i(wrap_x(t.x - 1), t.y), Vector2i(wrap_x(t.x + 1), t.y) };
	if (flip) {
		std::swap(sides[0], sides[1]);
	}
	if (f + s > cap) {
		Vector2i order[3] = { above, sides[0], sides[1] };
		for (const Vector2i &n : order) {
			int extra = f + s - cap;
			if (extra <= 0 || n.y < 0) {
				break;
			}
			int room = capacity(n) - units(n);
			int give = std::min(extra, room);
			if (give > 0) {
				int gf = std::min(f, give);
				add_water(n, gf, give - gf);
				f -= gf;
				s -= give - gf;
			}
		}
		if (f + s > cap) {
			int over = f + s - cap;
			int df = std::min(f, over);
			f -= df;
			s -= over - df;
		}
		changed = true;
	}
	if (f + s < cap && sea(t)) {
		s += cap - f - s;
		changed = true;
	}
	// Phase 106 momentum: still moving sideways, it falls on a slant (if there's room).
	auto mit = mom.find(key(t));
	int mv = mit != mom.end() ? mit->second : 0;
	if (mv != 0 && f + s > 0 && below.y < height_tiles) {
		int d = mv > 0 ? 1 : -1;
		Vector2i side(wrap_x(t.x + d), t.y);
		Vector2i diag(side.x, t.y + 1);
		int droom = capacity(diag) - units(diag);
		if (capacity(side) > 0 && droom > 0) {
			int dm = std::min(f + s, droom);
			int dms = std::min(s, dm);
			Vector2i under(diag.x, diag.y + 1);
			bool open_air = units(diag) == 0 && under.y < height_tiles && capacity(under) > units(under);
			if (!(open_air && launch(t, dm - dms, dms, d, 0.6f + 0.4f * float(std::abs(mv))))) {
				add_water(diag, dm - dms, dms);
			}
			s -= dms;
			f -= dm - dms;
			if (std::abs(mv) > 1) {
				mom[key(diag)] = mv - d;
			}
			changed = true;
		}
	}
	if (below.y < height_tiles && f + s > 0) {
		int room = capacity(below) - units(below);
		if (room > 0) {
			int m = std::min(f + s, room);
			int ms = std::min(s, m);
			// Phase 111: into open air (an empty tile with room under it), it leaves as drops,
			// pushed away from the water beside it (more water there, harder).
			Vector2i under(below.x, below.y + 1);
			bool open_air = units(below) == 0 && under.y < height_tiles && capacity(under) > units(under);
			bool launched = false;
			if (open_air) {
				int ul = units(sides[0]), ur = units(sides[1]);
				if (flip) std::swap(ul, ur);  // sides[0] is the left one again
				int dir = ul > ur ? 1 : (ur > ul ? -1 : 0);
				float push = drop_launch_speed * float(std::max(ul, ur)) / float(16 * unit);
				launched = launch(t, m - ms, ms, dir, push);
			}
			if (!launched) {
				add_water(below, m - ms, ms);
			}
			s -= ms;
			f -= m - ms;
			changed = true;
		} else if (s > 0 && salt_sink_units > 0) {
			W &b = at(below);
			int swap = std::min(std::min(s, b.f), salt_sink_units);
			if (swap > 0) {
				set_water(below, b.f - swap, b.s + swap);
				s -= swap;
				f += swap;
				changed = true;
			}
		}
	}
	if (f + s > 0 && !falls(t)) {
		if (spread(t, f, s)) {
			changed = true;
		}
	}
	if (changed) {
		set_water(t, f, s);
	}
	if (mom.count(key(t)) && (f + s == 0 || !falls(t))) {
		mom.erase(key(t));  // landed (or gone): no more slant
	}
	return changed;
}

// VoxelLayer._spread: Terraria's sideways rule. t (holding f, s) and the open tiles beside
// it, up to `reach` each side, all take the average. Updates f, s; true if anything changed.
bool WaterStep::spread(const Vector2i &t, int &f, int &s) {
	int a = f + s;
	bool thin = a < 2 * unit;
	std::vector<Vector2i> lefts;
	std::vector<Vector2i> rights;
	for (int dir = -1; dir <= 1; dir += 2) {
		for (int k = 1; k <= reach; k++) {
			Vector2i n(wrap_x(t.x + dir * k), t.y);
			if (capacity(n) <= 0) {
				break;
			}
			if (units(n) == 0 && thin && !falls(n) && !on_water(n)) {
				break;
			}
			(dir < 0 ? lefts : rights).push_back(n);
		}
	}
	std::vector<Vector2i> cells(lefts.rbegin(), lefts.rend());
	cells.push_back(t);
	cells.insert(cells.end(), rights.begin(), rights.end());
	int count = int(cells.size());
	if (count < 2) {
		return false;
	}
	std::vector<int> amounts(count), salts(count), caps(count);
	int total = 0;
	int salt_total = 0;
	int lo = 1 << 30;
	int hi = 0;
	for (int i = 0; i < count; i++) {
		int uf, us;
		if (cells[i] == t) {
			uf = f;
			us = s;
		} else {
			W &w = at(cells[i]);
			uf = w.f;
			us = w.s;
		}
		amounts[i] = uf + us;
		salts[i] = us;
		caps[i] = capacity(cells[i]);
		total += amounts[i];
		salt_total += us;
		lo = std::min(lo, amounts[i]);
		hi = std::max(hi, amounts[i]);
	}
	if (hi - lo <= 1) {
		return false;
	}
	std::vector<int> order(count);
	for (int i = 0; i < count; i++) {
		order[i] = i;
	}
	std::sort(order.begin(), order.end(), [&amounts](int x, int y) {
		return amounts[x] != amounts[y] ? amounts[x] > amounts[y] : x < y;
	});
	std::vector<int> targets(count, 0);
	std::vector<char> fixed(count, 0);
	int left = total;
	int open_n = count;
	bool again = true;
	while (again) {
		again = false;
		int share = left / std::max(open_n, 1);
		for (int i = 0; i < count; i++) {
			if (!fixed[i] && caps[i] < share) {
				fixed[i] = 1;
				targets[i] = caps[i];
				left -= caps[i];
				open_n--;
				again = true;
			}
		}
	}
	int base = left / std::max(open_n, 1);
	int extra = left - base * open_n;
	for (int i : order) {
		if (fixed[i]) {
			continue;
		}
		targets[i] = base + (extra > 0 ? 1 : 0);
		if (extra > 0) {
			extra--;
		}
	}
	std::vector<int> new_salt(count);
	int salt_left = salt_total;
	for (int i = 0; i < count; i++) {
		int si = total > 0 ? int((int64_t(targets[i]) * salt_total) / total) : 0;
		new_salt[i] = si;
		salt_left -= si;
	}
	for (int i : order) {
		if (salt_left <= 0) {
			break;
		}
		if (new_salt[i] < targets[i]) {
			new_salt[i]++;
			salt_left--;
		}
	}
	bool any = false;
	for (int i = 0; i < count; i++) {
		int nf = targets[i] - new_salt[i];
		int ns = new_salt[i];
		if (cells[i] == t) {
			if (nf != f || ns != s) {
				any = true;
			}
			f = nf;
			s = ns;
		} else if (amounts[i] != targets[i] || salts[i] != ns) {
			set_water(cells[i], nf, ns);
			any = true;
			// Phase 106: water spilling onto open space keeps going that way.
			if (amounts[i] == 0 && targets[i] > 0 && momentum_tiles > 0) {
				mom[key(cells[i])] = (i < int(lefts.size()) ? -1 : 1) * momentum_tiles;
			}
		}
	}
	return any;
}

// VoxelLayer._rests.
bool WaterStep::rests(const Vector2i &t) {
	return has_water(t) && capacity(t) == 16 * unit && !falls(t);
}

// VoxelLayer._settle_runs: a row of resting water is evened out exactly.
void WaterStep::settle_runs(const std::vector<Vector2i> &done, std::unordered_set<int64_t> &moving) {
	std::unordered_set<int64_t> seen;
	std::vector<Vector2i> left_part;
	std::vector<Vector2i> run;
	for (const Vector2i &t : done) {
		if (seen.count(key(t)) || !rests(t)) {
			continue;
		}
		seen.insert(key(t));
		left_part.clear();
		run.clear();
		int size = 1;
		int x = t.x;
		while (size < settle_max_run) {
			Vector2i n(wrap_x(x - 1), t.y);
			if (seen.count(key(n)) || !rests(n) || std::abs(units(n) - units(Vector2i(wrap_x(n.x + 1), t.y))) > unit) {
				break;
			}
			left_part.push_back(n);
			seen.insert(key(n));
			size++;
			x--;
		}
		for (auto it = left_part.rbegin(); it != left_part.rend(); ++it) {
			run.push_back(*it);
		}
		run.push_back(t);
		x = t.x;
		while (size < settle_max_run) {
			Vector2i n(wrap_x(x + 1), t.y);
			if (seen.count(key(n)) || !rests(n) || std::abs(units(n) - units(Vector2i(wrap_x(n.x - 1), t.y))) > unit) {
				break;
			}
			run.push_back(n);
			seen.insert(key(n));
			size++;
			x++;
		}
		int count = int(run.size());
		if (count < 2) {
			continue;
		}
		int lo = 1 << 30;
		int hi = 0;
		int64_t total = 0;
		int64_t salt = 0;
		for (const Vector2i &n : run) {
			int u = units(n);
			lo = std::min(lo, u);
			hi = std::max(hi, u);
			total += u;
			salt += at(n).s;
		}
		if (hi - lo <= 1) {
			continue;
		}
		int64_t base = total / count;
		int64_t extra = total % count;
		std::vector<int> targets(count);
		std::vector<int> salts(count);
		int64_t salt_left = salt;
		for (int i = 0; i < count; i++) {
			int64_t tu = base + (i < extra ? 1 : 0);
			targets[i] = int(tu);
			int64_t si = (tu * salt) / total;
			salts[i] = int(si);
			salt_left -= si;
		}
		for (int i = 0; i < count && salt_left > 0; i++) {
			if (salts[i] < targets[i]) {
				salts[i]++;
				salt_left--;
			}
		}
		for (int i = 0; i < count; i++) {
			const Vector2i &n = run[i];
			W &w = at(n);
			if (w.s != salts[i] || w.f != targets[i] - salts[i]) {
				set_water(n, targets[i] - salts[i], salts[i]);
				moving.insert(key(n));
			}
		}
	}
}

Dictionary WaterStep::step(Dictionary water, Dictionary tiles, Dictionary active, const Vector2i &center, int64_t tick) {
	Dictionary out;
	water_ = &water;
	tiles_ = &tiles;
	cache.clear();
	changed_list.clear();
	changed_set.clear();
	auto t_start = std::chrono::steady_clock::now();
	auto deadline = t_start + std::chrono::microseconds(int64_t(budget_ms * 1000.0));
	int k = 0;
	int done_passes = 0;
	std::vector<Vector2i> done;
	std::unordered_set<int64_t> seen;
	std::unordered_set<int64_t> moved;
	while (true) {
		if (pending_at >= pending.size()) {
			if (done_passes >= passes) {
				break;
			}
			pass_count++;
			build_pass(active, center, (pass_count & 1) == 0);
			done_passes++;
			if (pending.empty()) {
				break;
			}
		}
		k++;
		if ((k & 63) == 0 && std::chrono::steady_clock::now() > deadline) {
			break;  // the rest of the pass goes next step
		}
		Vector2i t = pending[pending_at++];
		if (!active.has(t)) {
			continue;
		}
		if (!has_water(t)) {
			int room = (sea(t) && (kind(t) & 7) == 0) ? capacity(t) : 0;
			if (room > 0) {
				set_water(t, 0, room);  // the sea doesn't run out
				active[t] = 0;
			} else {
				active.erase(t);
			}
			continue;
		}
		if (seen.insert(key(t)).second) {
			done.push_back(t);
		}
		if (flow(t, (pass_count & 1) == 0)) {
			moved.insert(key(t));
		}
	}
	auto t_loop = std::chrono::steady_clock::now();
	settle_runs(done, moved);
	for (const Vector2i &t : done) {
		if (!active.has(t)) {
			continue;
		}
		int64_t kt = key(t);
		if (moved.count(kt)) {
			active[t] = 0;
			continue;
		}
		int idle = int(active.get(t, 0)) + 1;
		active[t] = idle;
		if (idle >= sleep_steps) {
			active.erase(t);
			if (units(t) < unit && alone(t)) {
				set_water(t, 0, 0);  // a lone drop under a cell dries up
			}
		}
	}
	landed_out = PackedFloat32Array();
	step_drops();
	if (!easing.empty() || ease_units > 0) {
		for (const Vector2i &t : changed_list) {
			active[t] = 0;  // (the write-back below wakes them too)
		}
	}
	auto t_settle = std::chrono::steady_clock::now();
	// Write back, then wake each changed tile and its neighbors (VoxelLayer._wake_water).
	Array changed;
	PackedInt64Array old;
	for (const Vector2i &t : changed_list) {
		W &w = cache[key(t)];
		old.push_back(w.orig);
		if (w.f + w.s > 0) {
			water[t] = int64_t(w.f) | (int64_t(w.s) << 9);
		} else {
			water.erase(t);
		}
		changed.push_back(t);
	}
	static const int D[4][2] = { { 0, -1 }, { -1, 0 }, { 1, 0 }, { 0, 1 } };
	for (const Vector2i &t : changed_list) {
		for (const auto &d : D) {
			Vector2i n(wrap_x(t.x + d[0]), t.y + d[1]);
			if (n.y >= 0 && n.y < height_tiles && has_water(n)) {
				active[n] = 0;
			}
		}
		if (has_water(t) || sea(t)) {
			active[t] = 0;
		}
	}
	auto t_write = std::chrono::steady_clock::now();
	// Phase 106: the picture, the flow pixels and the chunks to save, here (not GDScript).
	std::vector<int64_t> olds(old.size());
	for (int64_t i = 0; i < old.size(); i++) {
		olds[size_t(i)] = old[i];
	}
	Array pours_out;
	paint_after(changed_list, olds, pours_out);
	auto t_paint = std::chrono::steady_clock::now();
	auto us = [](auto a, auto b) { return int64_t(std::chrono::duration_cast<std::chrono::microseconds>(b - a).count()); };
	out["us_loop"] = us(t_start, t_loop);
	out["us_settle"] = us(t_loop, t_settle);
	out["us_write"] = us(t_settle, t_write);
	out["us_paint"] = us(t_write, t_paint);
	PackedInt32Array flow_out;
	if (view.size.x > 0) {
		std::unordered_map<int64_t, int> delta;
		for (size_t i = 0; i < changed_list.size(); i++) {
			const Vector2i &t = changed_list[i];
			int64_t o = olds[i];
			delta[key(t)] = units(t) - int((o & 511) + ((o >> 9) & 511));
		}
		int events = 0;
		for (size_t i = 0; i < changed_list.size() && events < max_flow_events; i++) {
			const Vector2i &t = changed_list[i];
			int gain = delta[key(t)];
			if (gain < flow_min_units) {
				continue;
			}
			int dx = ((t.x - view.position.x) % width_tiles + width_tiles) % width_tiles;
			if (dx >= view.size.x || t.y < view.position.y || t.y >= view.position.y + view.size.y) {
				continue;
			}
			const Vector2i from[3] = { Vector2i(t.x, t.y - 1), Vector2i(wrap_x(t.x - 1), t.y), Vector2i(wrap_x(t.x + 1), t.y) };
			const int dirs[3] = { 0, -1, 1 };
			for (int k = 0; k < 3; k++) {
				auto it = delta.find(key(from[k]));
				int lost = it != delta.end() ? -it->second : 0;
				if (lost >= flow_min_units) {
					flow_out.push_back(t.x);
					flow_out.push_back(t.y);
					flow_out.push_back(dirs[k]);
					flow_out.push_back(std::min(gain, lost));
					events++;
				}
			}
		}
	}
	Array chunks;
	std::unordered_set<int64_t> chunk_seen;
	for (const Vector2i &t : changed_list) {
		Vector2i c(t.x / 32, t.y / 32);
		if (chunk_seen.insert(key(c)).second) {
			chunks.push_back(c);
		}
	}
	water_ = nullptr;
	tiles_ = nullptr;
	cache.clear();
	out["changed"] = changed;
	out["old"] = old;
	out["pours"] = pours_out;
	out["flow"] = flow_out;
	out["chunks"] = chunks;
	out["landed"] = landed_out;
	out["drops"] = int(drops.size());
	return out;
}

// --- the picture (Phase 106) ------------------------------------------------------------

bool WaterStep::generated(const Vector2i &t) {
	kind(t);
	return kinds.count(key(t)) > 0;
}

bool WaterStep::pours(const Vector2i &t) {
	if (!has_water(t)) {
		return false;
	}
	Vector2i below(t.x, t.y + 1);
	return below.y < height_tiles && capacity(below) - units(below) >= 2 * unit;
}

int WaterStep::fill_rows(int open, int amount) {
	int rows = 0;
	int left = amount;
	for (int row = 15; row >= 0; row--) {
		int cells = (open >> ((row / 4) * N)) & 15;
		int px = 0;
		for (int m = cells; m != 0; m &= m - 1) {
			px++;
		}
		px *= 4;
		if (px == 0) {
			continue;
		}
		if (left * 2 < px) {
			break;
		}
		rows |= 1 << row;
		left -= px;
	}
	return rows;
}

void WaterStep::water_shape(const Vector2i &t, int out[5]) {
	W &w = at(t);
	int a = w.f + w.s;
	if (a <= 0) {
		out[0] = out[1] = out[2] = out[3] = out[4] = 0;
		return;
	}
	capacity(t);
	int open = at(t).open;
	int salt = at(t).s;
	Vector2i left(wrap_x(t.x - 1), t.y);
	Vector2i right(wrap_x(t.x + 1), t.y);
	if (pours(t)) {
		int wdt = std::clamp(int(std::lround(a / 16.0)), 2, 16);
		int x0 = (16 - wdt) / 2;
		int x1 = x0 + wdt;
		if (has_water(left)) {
			x0 = 0;
		}
		if (has_water(right)) {
			x1 = 16;
		}
		out[0] = 2;
		out[1] = 0xFFFF;
		out[2] = salt * 2 > a ? 0xFFFF : 0;
		out[3] = x0;
		out[4] = x1;
		return;
	}
	for (const Vector2i &n : { left, right }) {
		int na = units(n);
		if (na == a + 1 && !pours(n)) {
			a = na;
		}
	}
	out[0] = 1;
	out[1] = fill_rows(open, a);
	out[2] = fill_rows(open, salt);
	out[3] = 0;
	out[4] = 16;
}

void WaterStep::put(const Vector2i &t, uint8_t a0, uint8_t a1, uint8_t a2, uint8_t a3, uint8_t b0, uint8_t b1, uint8_t b2, uint8_t b3) {
	int tx = wrap_x(t.x);
	if (t.y < 0 || t.y >= height_tiles) {
		return;
	}
	int rx = tx / 16;
	int ry = t.y / 16;
	int64_t rk = key(rx, ry);
	auto it = regions.find(rk);
	if (it == regions.end()) {
		if (a0 == 0) {
			return;  // no water, no region: nothing to clear
		}
		Region r;
		r.px.assign(32 * 16 * 4, 0);
		it = regions.emplace(rk, std::move(r)).first;
	}
	Region &r = it->second;
	int lx = tx - rx * 16;
	int ly = t.y - ry * 16;
	uint8_t *p1 = &r.px[size_t((ly * 32 + lx) * 4)];
	uint8_t *p2 = &r.px[size_t((ly * 32 + lx + 16) * 4)];
	if (p1[0] == a0 && p1[1] == a1 && p1[2] == a2 && p1[3] == a3 && p2[0] == b0 && p2[1] == b1 && p2[2] == b2 && p2[3] == b3) {
		return;
	}
	p1[0] = a0; p1[1] = a1; p1[2] = a2; p1[3] = a3;
	p2[0] = b0; p2[1] = b1; p2[2] = b2; p2[3] = b3;
	r.dirty = true;
}

void WaterStep::encode(const Vector2i &t) {
	if (t.y < 0 || t.y >= height_tiles) {
		return;
	}
	if (!has_water(t)) {
		encode_fringe(t);
		return;
	}
	W &w = at(t);
	int f = w.f;
	int s = w.s;
	int a = f + s;
	capacity(t);
	int open = at(t).open;
	int sh[5];
	if (a >= 16 * unit && open == 0xFFFF && !pours(t)) {
		sh[0] = 1;
		sh[1] = 0xFFFF;
		sh[2] = fill_rows(open, s);
		sh[3] = 0;
		sh[4] = 16;
	} else {
		water_shape(t, sh);
	}
	int flags = sh[0] | (s * 2 > a ? 4 : 0);
	if (sh[0] == 1) {
		Vector2i above(t.x, t.y - 1);
		bool covered = has_water(above) && (units(above) >= 8 || pours(above));
		if (!covered && (kind(above) & 7) != 1) {
			flags |= 64;
			if (sh[1] & 1) {
				flags |= 8;
			}
		}
	} else if (sh[0] == 2) {
		if (!has_water(Vector2i(wrap_x(t.x - 1), t.y))) {
			flags |= 16;
		}
		if (!has_water(Vector2i(wrap_x(t.x + 1), t.y))) {
			flags |= 32;
		}
		if (!has_water(Vector2i(t.x, t.y - 1))) {
			flags |= 128;
		}
	}
	int span = sh[3] * 17 + sh[4];
	put(t, uint8_t(flags), uint8_t(sh[2] & 255), uint8_t((sh[2] >> 8) & 255), uint8_t(span),
		uint8_t(open & 255), uint8_t((open >> 8) & 255), uint8_t(sh[1] & 255), uint8_t((sh[1] >> 8) & 255));
}

void WaterStep::encode_fringe(const Vector2i &t) {
	bool rock = generated(t) && (kind(t) & 7) != 0;
	if (fringe_px <= 0 || tiles_->has(t) || !rock) {
		put(t, 0, 0, 0, 0, 0, 0, 0, 0);
		return;
	}
	Vector2i left(wrap_x(t.x - 1), t.y);
	Vector2i right(wrap_x(t.x + 1), t.y);
	Vector2i up(t.x, t.y - 1);
	Vector2i down(t.x, t.y + 1);
	int sh[5];
	int lrows = 0;
	int rrows = 0;
	if (has_water(left) && !pours(left)) {
		water_shape(left, sh);
		lrows = sh[1];
	}
	if (has_water(right) && !pours(right)) {
		water_shape(right, sh);
		rrows = sh[1];
	}
	bool u = up.y >= 0 && has_water(up) && units(up) >= 8;
	bool dn = false;
	if (down.y < height_tiles && has_water(down) && !pours(down)) {
		water_shape(down, sh);
		dn = (sh[1] & 1) != 0;
	}
	if (lrows == 0 && rrows == 0 && !u && !dn) {
		put(t, 0, 0, 0, 0, 0, 0, 0, 0);
		return;
	}
	bool salty = false;
	for (const Vector2i &n : { left, right, up, down }) {
		if (n.y >= 0 && n.y < height_tiles && has_water(n) && at(n).s * 2 > units(n)) {
			salty = true;
		}
	}
	int flags = 3 | (salty ? 4 : 0) | (u ? 16 : 0) | (dn ? 32 : 0);
	put(t, uint8_t(flags), uint8_t(fringe_px), 0, 0, uint8_t(lrows & 255), uint8_t((lrows >> 8) & 255),
		uint8_t(rrows & 255), uint8_t((rrows >> 8) & 255));
}

// VoxelLayer._repaint_water and _paint_one: what the changes make look different.
void WaterStep::paint_after(const std::vector<Vector2i> &list, const std::vector<int64_t> &olds, Array &pours_out) {
	std::vector<Vector2i> todo;
	std::unordered_set<int64_t> mark;
	auto add = [&](const Vector2i &t) {
		Vector2i w(wrap_x(t.x), t.y);
		if (w.y >= 0 && w.y < height_tiles && mark.insert(key(w)).second) {
			todo.push_back(w);
		}
	};
	for (size_t i = 0; i < list.size(); i++) {
		const Vector2i &t = list[i];
		Vector2i below(t.x, t.y + 1);
		Vector2i above(t.x, t.y - 1);
		Vector2i left(wrap_x(t.x - 1), t.y);
		Vector2i right(wrap_x(t.x + 1), t.y);
		int64_t o = i < olds.size() ? olds[i] : -1;
		if (o < 0) {
			add(t); add(below); add(above); add(left); add(right);
			continue;
		}
		int of = int(o & 511), os = int((o >> 9) & 511);
		int oa = of + os;
		int na = units(t);
		int ns = at(t).s;
		if (oa == na && os == ns) {
			continue;
		}
		int cap = capacity(t);
		bool emptied = (oa == 0) != (na == 0);
		bool pouring = na > 0 && falls(t);
		if (pouring && pours(t) && pours_out.size() < max_pours) {
			pours_out.push_back(t);
		}
		if (emptied || pouring || (oa + 8) / 16 != (na + 8) / 16 || (oa + 9) / 16 != (na + 9) / 16 ||
				(os + 8) / 16 != (ns + 8) / 16 || (oa == cap) != (na == cap)) {
			add(t);
		}
		if ((oa >= cap) != (na >= cap) || emptied) {
			add(above);
		}
		if ((oa >= 8) != (na >= 8) || emptied || pouring) {
			add(below);
		}
		for (const Vector2i &n : { left, right }) {
			if (emptied || pouring) {
				add(n);
				continue;
			}
			int nu = units(n);
			if (nu > 0 && (nu + 1 == oa || nu + 1 == na) && (nu + 8) / 16 != (nu + 9) / 16) {
				add(n);
			}
		}
	}
	// Phase 111: a tile whose amount changed eases to it (ease_pass) instead of jumping.
	std::unordered_map<int64_t, int> before;
	if (ease_units > 0) {
		for (size_t i = 0; i < list.size() && i < olds.size(); i++) {
			int64_t o = olds[i];
			if (o >= 0) {
				before[key(list[i])] = int((o & 511) + ((o >> 9) & 511));
			}
		}
	}
	std::unordered_set<int64_t> done;
	for (const Vector2i &t : todo) {
		auto bt = before.find(key(t));
		if (bt != before.end() && bt->second != units(t)) {
			if (!easing.count(key(t))) {
				easing[key(t)] = Ease { bt->second, at(t).s * 2 > units(t) };
			}
			done.insert(key(t));
		} else if (done.insert(key(t)).second && !easing.count(key(t))) {
			encode(t);
		}
		if (has_water(t)) {
			static const int D[4][2] = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } };
			for (const auto &d : D) {
				Vector2i n(wrap_x(t.x + d[0]), t.y + d[1]);
				if (n.y >= 0 && n.y < height_tiles && !has_water(n) && done.insert(key(n)).second) {
					encode(n);
				}
			}
		}
	}
	ease_pass();
}

// --- Phase 111: drops and easing ---------------------------------------------------------

static inline uint32_t mix32(uint32_t a) {
	a ^= a >> 16;
	a *= 0x7feb352du;
	a ^= a >> 15;
	a *= 0x846ca68bu;
	a ^= a >> 16;
	return a;
}

bool WaterStep::launch(const Vector2i &from, int f, int s, int dir, float speed) {
	int total = f + s;
	if (!drops_on || total <= 0 || int(drops.size()) + (total + unit - 1) / unit > max_drops) {
		return false;
	}
	int n = (total + unit - 1) / unit;
	int left_f = f, left_s = s;
	for (int i = 0; i < n; i++) {
		int amount = std::min(unit, left_f + left_s);
		int df = std::min(left_f, (amount * f + total / 2) / total);
		df = std::min(df, amount);
		int ds = std::min(left_s, amount - df);
		df = amount - ds;
		left_f -= df;
		left_s -= ds;
		uint32_t r = mix32(uint32_t(from.x) * 73856093u ^ uint32_t(from.y) * 19349663u ^ uint32_t(pass_count) * 83492791u ^ uint32_t(i) * 2654435761u);
		Drop d;
		d.x = float(from.x * 8) + float(r & 255) / 255.0f * 7.5f + 0.25f;
		d.y = float(from.y * 8 + 8) - 0.5f - float((r >> 8) & 255) / 255.0f * 2.0f;
		float jitter = (float((r >> 16) & 255) / 255.0f - 0.5f) * 0.3f;
		d.vx = float(dir) * speed * (0.8f + float((r >> 24) & 63) / 63.0f * 0.4f) + jitter;
		d.vy = 0.2f + float((r >> 12) & 15) / 15.0f * 0.4f;
		d.f = uint16_t(df);
		d.s = uint16_t(ds);
		drops.push_back(d);
	}
	return true;
}

Vector2i WaterStep::tile_at(float x, float y) const {
	return Vector2i(wrap_x(int(std::floor(x / 8.0f))), int(std::floor(y / 8.0f)));
}

void WaterStep::land(Drop &d, const Vector2i &t) {
	if (t.y < 0 || t.y >= height_tiles) {
		return;  // out of the world: gone
	}
	add_water(t, d.f, d.s);
	if (d.vy > 1.5f && units(t) > d.f + d.s && landed_out.size() < 600) {
		landed_out.push_back(d.x);
		landed_out.push_back(d.y);
		landed_out.push_back(d.vy);
	}
}

void WaterStep::step_drops() {
	if (drops.empty()) {
		return;
	}
	size_t keep = 0;
	for (size_t i = 0; i < drops.size(); i++) {
		Drop d = drops[i];
		d.vy = std::min(d.vy + drop_gravity, drop_max_speed);
		Vector2i here = tile_at(d.x, d.y);
		float nx = d.x + d.vx;
		Vector2i side = tile_at(nx, d.y);
		if (side.x != here.x && capacity(side) == 0) {
			nx = d.x;  // hit a wall: drops down it
			d.vx = 0.0f;
		}
		float ny = d.y + d.vy;
		Vector2i to = tile_at(nx, ny);
		bool landed = false;
		if (to.y >= height_tiles) {
			landed = true;  // out of the bottom: gone
		} else if (capacity(to) == 0) {
			Vector2i stay = tile_at(nx, d.y);
			land(d, capacity(stay) > 0 ? stay : here);
			landed = true;
		} else {
			int u = units(to);
			if (u > 0) {
				float surface = float(to.y * 8 + 8) - float(u) * 8.0f / float(16 * unit);
				if (ny >= surface) {
					land(d, to);
					landed = true;
				}
			}
		}
		if (landed) {
			continue;
		}
		d.x = nx;
		d.y = ny;
		drops[keep++] = d;
	}
	drops.resize(keep);
}

void WaterStep::encode_shown(const Vector2i &t, const Ease &e) {
	W &w = at(t);
	int f0 = w.f, s0 = w.s;
	int a = f0 + s0;
	int shown = std::max(e.shown, 0);
	if (a > 0) {
		w.f = int(int64_t(f0) * shown / a);
		w.s = shown - w.f;
	} else {
		w.f = e.salt ? 0 : shown;
		w.s = e.salt ? shown : 0;
	}
	encode(t);
	w.f = f0;
	w.s = s0;
}

void WaterStep::ease_pass() {
	if (easing.empty()) {
		return;
	}
	std::vector<int64_t> done_keys;
	for (auto &kv : easing) {
		Vector2i t(int32_t(uint32_t(uint64_t(kv.first) >> 32)), int32_t(uint32_t(uint64_t(kv.first) & 0xFFFFFFFFu)));
		int real = units(t);
		Ease &e = kv.second;
		if (real > 0) {
			e.salt = at(t).s * 2 > real;
		}
		int diff = real - e.shown;
		if (std::abs(diff) <= ease_units) {
			done_keys.push_back(kv.first);
			encode(t);
		} else {
			e.shown += diff > 0 ? ease_units : -ease_units;
			encode_shown(t, e);
		}
		// The rock beside it shows a fringe only where there's water: keep it right.
		static const int D[4][2] = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } };
		for (const auto &dd : D) {
			Vector2i n(wrap_x(t.x + dd[0]), t.y + dd[1]);
			if (n.y >= 0 && n.y < height_tiles && !has_water(n)) {
				encode(n);
			}
		}
	}
	for (int64_t k : done_keys) {
		easing.erase(k);
	}
}

PackedFloat32Array WaterStep::drops_buffer(int capacity_n, double center_x, double world_w, const Color &fresh, const Color &salt) {
	PackedFloat32Array out;
	capacity_n = std::max(capacity_n, 0);
	out.resize(int64_t(capacity_n) * 12);
	float *o = out.ptrw();
	int n = std::min(capacity_n, int(drops.size()));
	for (int i = 0; i < n; i++) {
		const Drop &d = drops[size_t(i)];
		double x = d.x;
		if (world_w > 0.0) {
			double dx = std::fmod(x - center_x, world_w);
			if (dx > world_w * 0.5) dx -= world_w;
			if (dx < -world_w * 0.5) dx += world_w;
			x = center_x + dx;
		}
		const Color &c = d.s * 2 > d.f + d.s ? salt : fresh;
		float *q = o + size_t(i) * 12;
		q[0] = 1.0f; q[1] = 0.0f; q[2] = 0.0f; q[3] = float(x);
		q[4] = 0.0f; q[5] = 1.0f; q[6] = 0.0f; q[7] = d.y;
		q[8] = c.r; q[9] = c.g; q[10] = c.b; q[11] = c.a;
	}
	for (int i = n; i < capacity_n; i++) {
		float *q = o + size_t(i) * 12;
		for (int k = 0; k < 12; k++) q[k] = 0.0f;
	}
	return out;
}

void WaterStep::drops_flush(Dictionary water, Dictionary tiles) {
	if (drops.empty()) {
		return;
	}
	water_ = &water;
	tiles_ = &tiles;
	cache.clear();
	changed_list.clear();
	changed_set.clear();
	for (Drop &d : drops) {
		Vector2i t = tile_at(d.x, d.y);
		while (t.y > 0 && capacity(t) == 0) {
			t.y -= 1;
		}
		land(d, t);
	}
	drops.clear();
	for (const Vector2i &t : changed_list) {
		W &w = cache[key(t)];
		if (w.f + w.s > 0) {
			water[t] = int64_t(w.f) | (int64_t(w.s) << 9);
		} else {
			water.erase(t);
		}
	}
	water_ = nullptr;
	tiles_ = nullptr;
	cache.clear();
}

void WaterStep::encode_tiles(Dictionary water, Dictionary tiles, const Array &list) {
	water_ = &water;
	tiles_ = &tiles;
	cache.clear();
	std::unordered_set<int64_t> done;
	for (int64_t i = 0; i < list.size(); i++) {
		Vector2i t = list[i];
		t.x = wrap_x(t.x);
		if (t.y < 0 || t.y >= height_tiles) {
			continue;
		}
		if (done.insert(key(t)).second) {
			encode(t);
		}
		if (has_water(t)) {
			static const int D[4][2] = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } };
			for (const auto &d : D) {
				Vector2i n(wrap_x(t.x + d[0]), t.y + d[1]);
				if (n.y >= 0 && n.y < height_tiles && !has_water(n) && done.insert(key(n)).second) {
					encode(n);
				}
			}
		}
	}
	water_ = nullptr;
	tiles_ = nullptr;
	cache.clear();
}

void WaterStep::paint_set(const Vector2i &t, const Color &d1, const Color &d2) {
	put(t, uint8_t(d1.get_r8()), uint8_t(d1.get_g8()), uint8_t(d1.get_b8()), uint8_t(d1.get_a8()),
		uint8_t(d2.get_r8()), uint8_t(d2.get_g8()), uint8_t(d2.get_b8()), uint8_t(d2.get_a8()));
}

Array WaterStep::paint_get(const Vector2i &t) {
	Array out;
	int tx = wrap_x(t.x);
	int rx = tx / 16;
	int ry = t.y / 16;
	auto it = regions.find(key(rx, ry));
	if (it == regions.end() || t.y < 0) {
		out.push_back(Color(0, 0, 0, 0));
		out.push_back(Color(0, 0, 0, 0));
		return out;
	}
	int lx = tx - rx * 16;
	int ly = t.y - ry * 16;
	const uint8_t *p1 = &it->second.px[size_t((ly * 32 + lx) * 4)];
	const uint8_t *p2 = &it->second.px[size_t((ly * 32 + lx + 16) * 4)];
	out.push_back(Color(p1[0] / 255.0f, p1[1] / 255.0f, p1[2] / 255.0f, p1[3] / 255.0f));
	out.push_back(Color(p2[0] / 255.0f, p2[1] / 255.0f, p2[2] / 255.0f, p2[3] / 255.0f));
	return out;
}

Dictionary WaterStep::paint_take_dirty() {
	Dictionary out;
	for (auto &kv : regions) {
		if (!kv.second.dirty) {
			continue;
		}
		kv.second.dirty = false;
		PackedByteArray bytes;
		bytes.resize(int64_t(kv.second.px.size()));
		std::copy(kv.second.px.begin(), kv.second.px.end(), bytes.ptrw());
		Vector2i r(int32_t(uint32_t(uint64_t(kv.first) >> 32)), int32_t(uint32_t(uint64_t(kv.first) & 0xFFFFFFFFu)));
		out[r] = bytes;
	}
	return out;
}

void WaterStep::paint_drop(const Rect2i &r) {
	for (int ry = r.position.y / 16; ry <= (r.position.y + r.size.y - 1) / 16; ry++) {
		for (int rx = r.position.x / 16; rx <= (r.position.x + r.size.x - 1) / 16; rx++) {
			regions.erase(key(rx, ry));
		}
	}
}

void WaterStep::paint_clear() { regions.clear(); }

} // namespace godot
