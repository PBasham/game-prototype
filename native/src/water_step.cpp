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
	ClassDB::bind_method(D_METHOD("pressure_at", "tile"), &WaterStep::pressure_at);
}

void WaterStep::configure(const Dictionary &s) {
	width_tiles = int(s.get("width_tiles", 1));
	height_tiles = int(s.get("height_tiles", 1));
	unit = int(s.get("unit", 16));
	full = 16 * unit;
	sleep_steps = int(s.get("sleep_steps", 20));
	ocean_endless = bool(s.get("ocean_endless", true));
	salt_sink_units = int(s.get("salt_sink_units", 16));
	salt_heavier = double(s.get("salt_density", 1.025)) >= double(s.get("fresh_density", 1.0));
	sim_radius = int(s.get("sim_radius_tiles", 96));
	max_cells = std::max(1, int(s.get("max_cells", 40000)));
	fringe_px = int(s.get("fringe_px", 3));
	flow_min_units = int(s.get("flow_min_units", 8));
	max_flow_events = int(s.get("max_flow_events", 400));
	view = Rect2i(s.get("view", Rect2i()));
	auto f = [&s](const char *name, float def) { return float(double(s.get(name, def))); };
	lateral = std::clamp(f("lateral", 0.4f), 0.0f, 0.5f);
	pressure_spread = std::clamp(f("pressure_spread", 0.3f), 0.0f, 0.5f);
	pressure_push = std::max(f("pressure_push", 0.2f), 0.0f);
	overfill = std::clamp(f("overfill", 0.25f), 0.0f, 0.9f);
	overfill_up = std::clamp(f("overfill_up", 0.1f), 0.0f, 1.0f);
	overfill_side = std::clamp(f("overfill_side", 0.5f), 0.0f, 1.0f);
	overfill_down = std::clamp(f("overfill_down", 0.5f), 0.0f, 1.0f);
	pressure_liven = std::max(f("pressure_liven", 0.02f), 0.0001f);
	lateral_passes = std::clamp(int(s.get("lateral_passes", 3)), 1, 8);
}

void WaterStep::set_kind_provider(const Callable &fn) { kind_fn = fn; }

void WaterStep::forget_kind(const Vector2i &t) { kinds.erase(key(wrap_x(t.x), t.y)); }

void WaterStep::forget_kinds() { kinds.clear(); }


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


void WaterStep::reset_pass() {
	pressure.clear();
}

double WaterStep::pressure_at(const Vector2i &t) const {
	auto it = pressure.find(key(wrap_x(t.x), t.y));
	return it != pressure.end() ? double(it->second) : -1.0;
}

// --- Phase 112: Starbound's rules -----------------------------------------------------
// Each tile has an amount (units, a full tile = `full`) and a pressure (in full tiles).
// Pressure comes from the water above and spreads through a connected body; it pushes
// water sideways inside the body, which can squeeze a tile past full; squeezed water
// leaks out, slowly upward too (so water climbs a U-tube or a shaft over time). Then water
// falls and levels sideways a share of the difference a step, so surfaces move smoothly.

float WaterStep::level(const Vector2i &t) { return float(units(t)) / float(full); }

float &WaterStep::pres(const Vector2i &t) {
	W &w = at(t);
	if (!w.p_set) {
		w.p_set = true;
		auto it = pressure.find(key(t));
		if (it != pressure.end()) {
			w.p = it->second;
		} else {
			// Not known yet (a load, new water): the weight of the column above it.
			float p = 0.0f;
			Vector2i u(t.x, t.y - 1);
			for (int i = 0; i < 256 && u.y >= 0 && has_water(u); i++, u.y--) {
				p += std::min(level(u), 1.0f);
			}
			w.p = std::max(p, std::min(level(t), 1.0f));
		}
		w.p_orig = w.p;
	}
	return w.p;
}

void WaterStep::set_pres(const Vector2i &t, float p) {
	if (!has_water(t)) {
		return;
	}
	pres(t) = std::max(p, 0.0f);
}

bool WaterStep::coin(const Vector2i &t) const {
	uint32_t a = uint32_t(t.x) * 73856093u ^ uint32_t(t.y) * 19349663u ^ uint32_t(step_count) * 83492791u;
	a ^= a >> 16;
	a *= 0x7feb352du;
	a ^= a >> 15;
	return (a & 1u) != 0;
}

int WaterStep::move(const Vector2i &from, const Vector2i &to, int amount, int dir_y) {
	W &a = at(from);
	amount = std::min(amount, a.f + a.s);
	if (amount <= 0) {
		return 0;
	}
	// Never blends: down takes the heavier layer (the bottom), up and sideways the lighter.
	bool salt_first = (dir_y > 0) == salt_heavier;
	int ms = salt_first ? std::min(a.s, amount) : amount - std::min(a.f, amount);
	int mf = amount - ms;
	set_water(from, a.f - mf, a.s - ms);
	add_water(to, mf, ms);
	if (!at(to).p_set) {
		pres(to);
	}
	return amount;
}

void WaterStep::sink(const Vector2i &t) {
	if (salt_sink_units <= 0) {
		return;
	}
	// Sideways: between two full tiles the heavier liquid spreads along the row (it slides
	// under the lighter one; sinking below sorts each column into layers again).
	for (int dir : { -1, 1 }) {
		Vector2i n = side(t, dir);
		if (units(t) < capacity(t) || capacity(n) <= 0 || units(n) < capacity(n)) {
			continue;
		}
		W &a = at(t);
		W &c = at(n);
		int heavy_a = salt_heavier ? a.s : a.f;
		int heavy_c = salt_heavier ? c.s : c.f;
		int light_c = salt_heavier ? c.f : c.s;
		int swap = std::min(std::min((heavy_a - heavy_c) / 2, light_c), salt_sink_units);
		if (swap <= 0) {
			continue;
		}
		if (salt_heavier) {
			set_water(t, a.f + swap, a.s - swap);
			set_water(n, c.f - swap, c.s + swap);
		} else {
			set_water(t, a.f - swap, a.s + swap);
			set_water(n, c.f + swap, c.s - swap);
		}
	}
	Vector2i below(t.x, t.y + 1);
	if (below.y >= height_tiles || units(below) < capacity(below)) {
		return;
	}
	W &w = at(t);
	W &b = at(below);
	// The heavier liquid on top of the lighter one swaps places with it.
	int swap = salt_heavier ? std::min(std::min(w.s, b.f), salt_sink_units) : std::min(std::min(w.f, b.s), salt_sink_units);
	if (swap <= 0) {
		return;
	}
	if (salt_heavier) {
		set_water(t, w.f + swap, w.s - swap);
		set_water(below, b.f - swap, b.s + swap);
	} else {
		set_water(t, w.f - swap, w.s + swap);
		set_water(below, b.f + swap, b.s - swap);
	}
}

// A block or sand came into the tile (or it holds far too much): the extra goes out.
void WaterStep::squeeze_out(const Vector2i &t) {
	int top = capacity(t) + int(float(capacity(t)) * overfill);
	int extra = units(t) - top;
	if (extra <= 0) {
		return;
	}
	const Vector2i order[4] = { Vector2i(t.x, t.y - 1), side(t, -1), side(t, 1), Vector2i(t.x, t.y + 1) };
	const int dy[4] = { -1, 0, 0, 1 };
	for (int i = 0; i < 4 && extra > 0; i++) {
		const Vector2i &n = order[i];
		if (n.y < 0 || n.y >= height_tiles) {
			continue;
		}
		int room = capacity(n) - units(n);
		if (room > 0) {
			extra -= move(t, n, std::min(extra, room), dy[i]);
		}
	}
	if (extra > 0) {
		W &w = at(t);  // no room anywhere: the extra is lost, the lighter layer first
		int lose_light = std::min(salt_heavier ? w.f : w.s, extra);
		int lose_heavy = extra - lose_light;
		if (salt_heavier) {
			set_water(t, w.f - lose_light, w.s - lose_heavy);
		} else {
			set_water(t, w.f - lose_heavy, w.s - lose_light);
		}
	}
}

// Falls into the tile below (up to full), and the water above follows in the same step
// (a body whose floor opens falls as one, no stripes).
void WaterStep::fall(const Vector2i &t) {
	Vector2i u = t;
	for (int i = 0; i < 256 && u.y >= 0 && has_water(u); i++, u.y--) {
		Vector2i below(u.x, u.y + 1);
		if (below.y >= height_tiles) {
			return;
		}
		int room = capacity(below) - units(below);
		if (room <= 0) {
			return;
		}
		move(u, below, std::min(room, units(u)), 1);
	}
}

Dictionary WaterStep::step(Dictionary water, Dictionary tiles, Dictionary active, const Vector2i &center, int64_t tick) {
	Dictionary out;
	water_ = &water;
	tiles_ = &tiles;
	cache.clear();
	changed_list.clear();
	changed_set.clear();
	woken.clear();
	step_count++;
	auto t_start = std::chrono::steady_clock::now();
	// The moving tiles near the player, bottom row first.
	std::vector<Vector2i> list;
	{
		Array keys = active.keys();
		int64_t n = keys.size();
		int64_t start = n > max_cells ? (tick * 7919) % n : 0;
		int w = width_tiles;
		for (int64_t i = 0; i < n && int64_t(list.size()) < max_cells; i++) {
			Vector2i t = keys[(start + i) % n];
			if (sim_radius > 0 && center.y > -(1 << 29)) {
				int dx = ((t.x - center.x + w / 2) % w + w) % w - w / 2;
				if (std::abs(dx) > sim_radius || std::abs(t.y - center.y) > sim_radius) {
					continue;
				}
			}
			if (!has_water(t)) {
				int room = (sea(t) && (kind(t) & 7) == 0) ? capacity(t) : 0;
				if (room > 0) {
					set_water(t, 0, room);  // the sea doesn't run out
				} else {
					active.erase(t);
					continue;
				}
			}
			list.push_back(t);
		}
	}
	std::sort(list.begin(), list.end(), [](const Vector2i &a, const Vector2i &b) {
		return a.y != b.y ? a.y > b.y : a.x < b.x;
	});
	for (const Vector2i &t : list) {
		if (sea(t) && units(t) < capacity(t)) {
			W &w = at(t);
			set_water(t, w.f, w.s + capacity(t) - units(t));
		}
		squeeze_out(t);
		pres(t);
	}
	// 1. Weight: at least the pressure above plus the water above (top row first).
	for (auto it = list.rbegin(); it != list.rend(); ++it) {
		const Vector2i &t = *it;
		Vector2i up(t.x, t.y - 1);
		if (has_water(t) && up.y >= 0 && has_water(up)) {
			set_pres(t, std::max(pres(t), pres(up) + std::min(level(up), 1.0f)));
		}
	}
	// 2. Pressure spreads through the body (down adds a tile's weight, up takes one).
	for (const Vector2i &t : list) {
		if (!has_water(t)) {
			continue;
		}
		auto even = [&](const Vector2i &n, float bias) {
			if (n.y < 0 || n.y >= height_tiles || !has_water(n)) {
				return;
			}
			float d = (pres(t) + bias - pres(n)) * pressure_spread;
			if (d > 0.0f) {
				d = std::min(d, pres(t));
				set_pres(t, pres(t) - d);
				set_pres(n, pres(n) + d);
			} else if (d < 0.0f) {
				d = std::min(-d, pres(n));
				set_pres(n, pres(n) - d);
				set_pres(t, pres(t) + d);
			}
		};
		int first = coin(t) ? -1 : 1;
		even(side(t, first), 0.0f);
		even(side(t, -first), 0.0f);
		even(Vector2i(t.x, t.y + 1), 1.0f);
		even(Vector2i(t.x, t.y - 1), -1.0f);
	}
	// 3. Open air above: the pressure is just the tile's own water; otherwise at least that.
	for (const Vector2i &t : list) {
		if (!has_water(t)) {
			continue;
		}
		Vector2i up(t.x, t.y - 1);
		float l = std::min(level(t), 1.0f);
		bool open_above = up.y >= 0 && capacity(up) > 0 && !has_water(up);
		set_pres(t, open_above ? l : std::max(pres(t), l));
	}
	// 4. Pressure pushes water sideways inside the body (into neighbors at least as full),
	// squeezing them past full.
	for (const Vector2i &t : list) {
		if (!has_water(t)) {
			continue;
		}
		auto push = [&](const Vector2i &n) {
			int cap_n = capacity(n);
			if (cap_n <= 0 || units(n) < units(t)) {
				return;
			}
			float amount = (pres(t) - pres(n)) * pressure_push;
			amount = std::min(amount, level(t) - (1.0f - overfill) * float(capacity(t)) / float(full));
			amount = std::min(amount, (1.0f + overfill) * float(cap_n) / float(full) - level(n));
			int u = int(amount * float(full));
			if (u > 0) {
				move(t, n, u, 0);
			}
		};
		int first = coin(t) ? -1 : 1;
		push(side(t, first));
		push(side(t, -first));
	}
	// 5. Squeezed water leaks out: up (slowly: climbing), sideways and down.
	for (const Vector2i &t : list) {
		int cap = capacity(t);
		if (units(t) <= cap) {
			continue;
		}
		auto leak = [&](const Vector2i &n, float factor, int dy) {
			int over = units(t) - cap;
			if (over <= 0 || n.y < 0 || n.y >= height_tiles || capacity(n) <= 0) {
				return;
			}
			int room = capacity(n) + int(float(capacity(n)) * overfill) - units(n);
			int u = std::min(int(float(std::min(over, units(t) - units(n))) * factor), room);
			if (u <= 0 && factor > 0.0f && over > 0 && room > 0 && units(t) - units(n) > 0 && coin(n)) {
				u = 1;  // a trickle, so a tiny squeeze still gets out eventually
			}
			if (u > 0) {
				move(t, n, u, dy);
			}
		};
		leak(Vector2i(t.x, t.y - 1), overfill_up, -1);
		int first = coin(t) ? -1 : 1;
		leak(side(t, first), overfill_side, 0);
		leak(side(t, -first), overfill_side, 0);
		leak(Vector2i(t.x, t.y + 1), overfill_down, 1);
	}
	// 6. Falling and the heavier liquid sinking, then leveling sideways (a few passes, so
	// shallow water spreads in seconds: it's pressure that drives deep water).
	for (const Vector2i &t : list) {
		if (has_water(t)) {
			fall(t);
			sink(t);
		}
	}
	for (int pass = 0; pass < lateral_passes; pass++) {
		for (size_t i = 0; i < list.size(); i++) {
			const Vector2i &t = (pass & 1) ? list[list.size() - 1 - i] : list[i];
			if (!has_water(t) || falls(t)) {
				continue;  // falling water doesn't spread sideways in the air
			}
			auto even = [&](const Vector2i &n) {
				int cap_n = capacity(n);
				int d = units(t) - units(n);
				if (cap_n <= 0 || d < 2) {
					return;
				}
				int u = std::max(1, int(float(d) * lateral));
				u = std::min(u, cap_n - units(n));
				if (u > 0) {
					move(t, n, u, 0);
				}
			};
			int first = coin(t) != bool(pass & 1) ? -1 : 1;
			even(side(t, first));
			even(side(t, -first));
		}
	}
	auto t_loop = std::chrono::steady_clock::now();
	// Sleep: tiles that didn't change (amount or pressure) for a while stop being stepped.
	for (const Vector2i &t : list) {
		if (!active.has(t)) {
			continue;
		}
		W &w = at(t);
		bool moved = changed_set.count(key(t)) > 0 || std::fabs(w.p - w.p_orig) > pressure_liven;
		if (moved) {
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
	// Pressure that changed enough wakes its tile and neighbors; remember every pressure.
	for (auto &kv : cache) {
		W &w = kv.second;
		if (!w.p_set) {
			continue;
		}
		if (w.f + w.s > 0) {
			pressure[kv.first] = w.p;
			if (std::fabs(w.p - w.p_orig) > pressure_liven) {
				woken.push_back(Vector2i(int(int32_t(uint32_t(kv.first >> 32))), int(int32_t(uint32_t(kv.first & 0xffffffff)))));
			}
		} else {
			pressure.erase(kv.first);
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
			pressure.erase(key(t));
		}
		changed.push_back(t);
	}
	static const int D[4][2] = { { 0, -1 }, { -1, 0 }, { 1, 0 }, { 0, 1 } };
	auto wake = [&](const Vector2i &t) {
		for (const auto &d : D) {
			Vector2i n(wrap_x(t.x + d[0]), t.y + d[1]);
			if (n.y >= 0 && n.y < height_tiles && has_water(n)) {
				active[n] = 0;
			}
		}
		if (has_water(t) || sea(t)) {
			active[t] = 0;
		}
	};
	for (const Vector2i &t : changed_list) {
		wake(t);
	}
	for (const Vector2i &t : woken) {
		wake(t);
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
	out["cells"] = int64_t(list.size());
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
	std::unordered_set<int64_t> done;
	for (const Vector2i &t : todo) {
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
