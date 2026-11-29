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
	ClassDB::bind_method(D_METHOD("flow_at", "tile"), &WaterStep::flow_at);
	ClassDB::bind_method(D_METHOD("flow_count"), &WaterStep::flow_count);
}

void WaterStep::configure(const Dictionary &s) {
	width_tiles = int(s.get("width_tiles", 1));
	height_tiles = int(s.get("height_tiles", 1));
	unit = int(s.get("unit", 16));
	sleep_steps = int(s.get("sleep_steps", 20));
	level_units = int(s.get("level_units", 2));
	ocean_endless = bool(s.get("ocean_endless", true));
	salt_sink_units = int(s.get("salt_sink_units", 16));
	sim_radius = int(s.get("sim_radius_tiles", 96));
	budget_ms = double(s.get("step_budget_ms", 5.0));
	push = double(s.get("push", 0.6));
	momentum = double(s.get("momentum", 0.9));
	settle_max_run = int(s.get("settle_max_run", 512));
}

void WaterStep::set_kind_provider(const Callable &fn) { kind_fn = fn; }

void WaterStep::forget_kind(const Vector2i &t) { kinds.erase(key(wrap_x(t.x), t.y)); }

void WaterStep::forget_kinds() { kinds.clear(); }

void WaterStep::reset_pass() {
	pending.clear();
	pending_at = 0;
	hflow.clear();
}

double WaterStep::flow_at(const Vector2i &t) const {
	auto it = hflow.find(key(t));
	return it == hflow.end() ? 0.0 : it->second;
}

int64_t WaterStep::flow_count() const { return int64_t(hflow.size()); }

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

bool WaterStep::alone(const Vector2i &t) {
	return !has_water(Vector2i(wrap_x(t.x - 1), t.y)) && !has_water(Vector2i(wrap_x(t.x + 1), t.y));
}

void WaterStep::build_pass(Dictionary &active, const Vector2i &center, int64_t tick) {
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
	bool rightward = (tick & 1) == 0;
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
	if (below.y < height_tiles && f + s > 0) {
		int room = capacity(below) - units(below);
		if (room > 0) {
			int m = std::min(f + s, room);
			int ms = std::min(s, m);
			add_water(below, m - ms, ms);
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
	if (f + s > 0 && f + s < unit && !falls(t)) {
		for (const Vector2i &n : sides) {
			int nu = units(n);
			if (nu > 0 && (nu > f + s || (nu == f + s && n.x == wrap_x(t.x - 1)))) {
				int room = capacity(n) - nu;
				if (room >= f + s) {
					add_water(n, f, s);
					f = 0;
					s = 0;
					changed = true;
					break;
				}
			}
		}
	}
	if (changed) {
		set_water(t, f, s);
	}
	return changed;
}

// VoxelLayer._edge_flow.
void WaterStep::edge_flow(const Vector2i &a, const Vector2i &b, std::vector<std::pair<Vector2i, double>> &edges,
		std::unordered_set<int64_t> &in_edges) {
	int64_t ka = key(a);
	if (capacity(a) <= 0 || capacity(b) <= 0) {
		hflow.erase(ka);
		return;
	}
	int na = units(a);
	int nb = units(b);
	if (na == 0 && nb == 0) {
		hflow.erase(ka);
		return;
	}
	if ((nb == 0 && na < 2 * unit && !falls(b)) || (na == 0 && nb < 2 * unit && !falls(a))) {
		hflow.erase(ka);
		return;
	}
	auto it = hflow.find(ka);
	double fl = (it == hflow.end() ? 0.0 : it->second) * momentum + push * double(na - nb);
	if (std::abs(na - nb) <= level_units && std::abs(fl) < 4.0) {
		hflow.erase(ka);
		return;
	}
	edges.emplace_back(a, fl);
	in_edges.insert(ka);
}

// VoxelLayer._flow_sideways: the pipe model, every flow from the same amounts, then moved.
void WaterStep::flow_sideways(const std::vector<Vector2i> &done, std::unordered_set<int64_t> &moving) {
	std::vector<std::pair<Vector2i, double>> edges;
	std::unordered_set<int64_t> in_edges;
	for (const Vector2i &t : done) {
		if (!has_water(t)) {
			continue;
		}
		Vector2i left(wrap_x(t.x - 1), t.y);
		Vector2i right(wrap_x(t.x + 1), t.y);
		if (!in_edges.count(key(t))) {
			edge_flow(t, right, edges, in_edges);
		}
		if (!in_edges.count(key(left)) && !has_water(left)) {
			edge_flow(left, t, edges, in_edges);
		}
	}
	std::unordered_map<int64_t, double> out;
	for (const auto &e : edges) {
		Vector2i src = e.second > 0.0 ? e.first : Vector2i(wrap_x(e.first.x + 1), e.first.y);
		out[key(src)] += std::abs(e.second);
	}
	for (const auto &e : edges) {
		Vector2i a = e.first;
		double fl = e.second;
		Vector2i b(wrap_x(a.x + 1), a.y);
		Vector2i src = fl > 0.0 ? a : b;
		Vector2i dst = fl > 0.0 ? b : a;
		int have = units(src);
		double total = out[key(src)];
		if (total > have && total > 0.0) {
			fl *= double(have) / total;
		}
		int room = capacity(dst) - units(dst);
		int want = int(std::abs(fl));
		int mv = std::min(std::min(want, room), have);
		if (mv < want) {
			fl = (fl > 0.0 ? 1.0 : (fl < 0.0 ? -1.0 : 0.0)) * mv;
		}
		if (std::abs(fl) < 0.5) {
			hflow.erase(key(a));
		} else {
			hflow[key(a)] = fl;
			moving.insert(key(a));
			moving.insert(key(b));
		}
		if (mv > 0) {
			W &sw = at(src);
			int sf = sw.f;
			int ss = sw.s;
			int ms = (mv * ss) / (sf + ss);
			set_water(src, sf - (mv - ms), ss - ms);
			add_water(dst, mv - ms, ms);
			moving.insert(key(a));
			moving.insert(key(b));
		}
	}
	settle_runs(done, moving);
}

double WaterStep::flow_of(const Vector2i &t) const {
	auto it = hflow.find(key(t));
	return it == hflow.end() ? 0.0 : it->second;
}

// VoxelLayer._rests.
bool WaterStep::rests(const Vector2i &t) {
	if (!has_water(t) || capacity(t) != 16 * unit || falls(t)) {
		return false;
	}
	return std::abs(flow_of(t)) < 4.0 && std::abs(flow_of(Vector2i(wrap_x(t.x - 1), t.y))) < 4.0;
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
			hflow.erase(key(n));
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
	if (pending_at >= pending.size()) {
		build_pass(active, center, tick);
	}
	bool flip = (tick & 1) == 0;
	auto deadline = std::chrono::steady_clock::now() + std::chrono::microseconds(int64_t(budget_ms * 1000.0));
	int k = 0;
	std::vector<Vector2i> done;
	std::unordered_set<int64_t> moved;
	while (pending_at < pending.size()) {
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
				hflow.erase(key(t));
			}
			continue;
		}
		done.push_back(t);
		if (flow(t, flip)) {
			moved.insert(key(t));
		}
	}
	std::unordered_set<int64_t> flowing;
	flow_sideways(done, flowing);
	for (const Vector2i &t : done) {
		if (!active.has(t)) {
			continue;
		}
		int64_t kt = key(t);
		if (moved.count(kt) || flowing.count(kt)) {
			active[t] = 0;
			continue;
		}
		int idle = int(active.get(t, 0)) + 1;
		active[t] = idle;
		if (idle >= sleep_steps) {
			active.erase(t);
			hflow.erase(kt);
			if (units(t) < unit && alone(t)) {
				set_water(t, 0, 0);  // a lone drop under a cell dries up
			}
		}
	}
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
	water_ = nullptr;
	tiles_ = nullptr;
	cache.clear();
	out["changed"] = changed;
	out["old"] = old;
	return out;
}

} // namespace godot
