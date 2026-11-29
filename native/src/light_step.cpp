#include "light_step.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float32_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/rect2i.hpp>

#include <algorithm>
#include <cmath>
#include <vector>

namespace godot {

void LightStep::_bind_methods() {
	ClassDB::bind_method(D_METHOD("run", "inputs"), &LightStep::run);
}

namespace {

constexpr int SIZE = 32;

struct Group {
	float r, g, b, radius;
	std::vector<int> tiles;
	std::vector<float> weights;
};

// Two-pass multiplicative sweep, twice (LightJob._sweep).
void sweep(std::vector<float> &v, const std::vector<float> &mult, int w, int h) {
	for (int round = 0; round < 2; round++) {
		for (int y = 0; y < h; y++) {
			int row = y * w;
			for (int x = 0; x < w; x++) {
				int i = row + x;
				double m = mult[i];
				double best = v[i];
				if (x > 0) {
					best = std::max(best, double(v[i - 1]) * m);
				}
				if (y > 0) {
					best = std::max(best, double(v[i - w]) * m);
				}
				v[i] = float(best);
			}
		}
		for (int y = h - 1; y >= 0; y--) {
			int row = y * w;
			for (int x = w - 1; x >= 0; x--) {
				int i = row + x;
				double m = mult[i];
				double best = v[i];
				if (x < w - 1) {
					best = std::max(best, double(v[i + 1]) * m);
				}
				if (y < h - 1) {
					best = std::max(best, double(v[i + w]) * m);
				}
				v[i] = float(best);
			}
		}
	}
}

} // namespace

Dictionary LightStep::run(const Dictionary &in) {
	Rect2i rect = in["rect"];
	Array blocks = in["blocks"];
	Array walls = in["walls"];
	Array objects = in["objects"];
	PackedFloat32Array emitters = in["emitters"];
	double source_solid_factor = in["source_solid_factor"];
	double walled_sky = in["walled_sky"];
	double source_curve = in["source_curve"];
	PackedByteArray solid = in["solid"];
	PackedByteArray clear_walls = in["clear_walls"];
	double air_decay = in["air_decay"];
	double cave_air_decay = in["cave_air_decay"];
	int cave_air_below = in["cave_air_below"];
	double solid_decay = in["solid_decay"];
	double indoors_factor = in["indoors_factor"];
	PackedInt32Array sky_floor = in["sky_floor"];
	PackedFloat32Array sky_scale = in["sky_scale"];
	PackedByteArray object_solid = in["object_solid"];
	PackedByteArray object_h = in["object_h"];

	int w = rect.size.x;
	int h = rect.size.y;
	int cols = w / SIZE;
	int n = w * h;
	std::vector<float> light(n, 0.0f);
	std::vector<uint8_t> solid_at(n, 1);  // not generated yet: dark
	std::vector<uint8_t> walled(n, 0);
	std::vector<uint8_t> blocked(n, 0);
	bool have_floor = sky_floor.size() > 0;
	bool have_scale = sky_scale.size() > 0;

	for (int64_t k = 0; k < blocks.size(); k++) {
		PackedInt32Array cb = blocks[k];
		if (cb.is_empty()) {
			continue;
		}
		PackedInt32Array cw = walls[k];
		PackedInt32Array co = k < objects.size() ? PackedInt32Array(objects[k]) : PackedInt32Array();
		int kx = int(k % cols);
		int ky = int(k / cols);
		int base = ky * SIZE * w + kx * SIZE;
		for (int ly = 0; ly < SIZE; ly++) {
			int row = base + ly * w;
			int src = ly * SIZE;
			for (int lx = 0; lx < SIZE; lx++) {
				int b = cb[src + lx];
				int o = co.is_empty() ? 0 : co[src + lx];
				bool is_solid = b < 0 || (b > 0 && b < solid.size() && solid[b] == 1);
				solid_at[row + lx] = is_solid ? 1 : 0;
				if (o > 0 && o < object_solid.size() && object_solid[o] > 0) {
					for (int dy = 0; dy < object_h[o]; dy++) {
						for (int dx = 0; dx < object_solid[o]; dx++) {
							int tx = kx * SIZE + lx + dx;
							int ty = ky * SIZE + ly - dy;
							if (tx < w && ty >= 0) {
								blocked[ty * w + tx] = 1;
							}
						}
					}
				}
				int wid = cw[src + lx];
				int tx = kx * SIZE + lx;
				int ty = ky * SIZE + ly;
				if (wid != 0 && (wid >= clear_walls.size() || clear_walls[wid] == 0)) {
					walled[row + lx] = 1;
					if (!is_solid && walled_sky > 0.0) {
						if (!have_floor || ty < sky_floor[tx]) {
							light[row + lx] = float(walled_sky * (have_scale ? double(sky_scale[tx]) : 1.0));
						}
					}
				} else if (!is_solid) {
					if (!have_floor || ty < sky_floor[tx]) {
						light[row + lx] = have_scale ? sky_scale[tx] : 1.0f;
					}
				}
			}
		}
	}
	for (int i = 0; i < n; i++) {
		if (blocked[i] == 1) {
			solid_at[i] = 1;
			if (walled[i] == 0) {
				light[i] = 0.0f;
			}
		}
	}

	std::vector<float> mult(n);
	for (int i = 0; i < n; i++) {
		if (solid_at[i] == 1) {
			mult[i] = float(solid_decay);
		} else if (have_floor && i / w >= sky_floor[i % w] + cave_air_below) {
			mult[i] = float(cave_air_decay);
		} else {
			mult[i] = float(air_decay);
		}
	}
	auto step = [&](int to, int from) -> double {
		if (walled[to] == 1 && solid_at[to] == 0 && solid_at[from] == 1) {
			return indoors_factor * double(mult[to]);
		}
		return double(mult[to]);
	};
	for (int round = 0; round < 2; round++) {
		for (int y = 0; y < h; y++) {
			int row = y * w;
			for (int x = 0; x < w; x++) {
				int i = row + x;
				double v = light[i];
				if (x > 0) {
					v = std::max(v, double(light[i - 1]) * step(i, i - 1));
				}
				if (y > 0) {
					v = std::max(v, double(light[i - w]) * step(i, i - w));
				}
				light[i] = float(v);
			}
		}
		for (int y = h - 1; y >= 0; y--) {
			int row = y * w;
			for (int x = w - 1; x >= 0; x--) {
				int i = row + x;
				double v = light[i];
				if (x < w - 1) {
					v = std::max(v, double(light[i + 1]) * step(i, i + 1));
				}
				if (y < h - 1) {
					v = std::max(v, double(light[i + w]) * step(i, i + w));
				}
				light[i] = float(v);
			}
		}
	}

	// Torches: grouped by color and radius in the order first seen (LightJob._sources).
	std::vector<Group> groups;
	for (int64_t k = 0; k < objects.size(); k++) {
		PackedInt32Array co = objects[k];
		if (co.is_empty()) {
			continue;
		}
		int bx = int(k % cols) * SIZE;
		int by = int(k / cols) * SIZE;
		for (int li = 0; li < co.size(); li++) {
			int id = co[li];
			if (id > 0 && id * 4 + 3 < emitters.size() && emitters[id * 4 + 3] > 0.0f) {
				float kr = emitters[id * 4], kg = emitters[id * 4 + 1], kb = emitters[id * 4 + 2], krad = emitters[id * 4 + 3];
				Group *g = nullptr;
				for (Group &e : groups) {
					if (e.r == kr && e.g == kg && e.b == kb && e.radius == krad) {
						g = &e;
						break;
					}
				}
				if (g == nullptr) {
					groups.push_back(Group{ kr, kg, kb, krad, {}, {} });
					g = &groups.back();
				}
				g->tiles.push_back((by + li / SIZE) * w + bx + li % SIZE);
				g->weights.push_back(1.0f);
			}
		}
	}
	std::vector<float> cr, cg, cbl;
	if (!groups.empty()) {
		cr.assign(n, 0.0f);
		cg.assign(n, 0.0f);
		cbl.assign(n, 0.0f);
		std::vector<float> gm(n);
		std::vector<float> v(n);
		for (const Group &g : groups) {
			double air = std::pow(0.1, 1.0 / std::max(double(g.radius), 1.0));
			double solid_m = std::pow(air, source_solid_factor);
			for (int i = 0; i < n; i++) {
				gm[i] = float(solid_at[i] == 1 ? solid_m : air);
			}
			std::fill(v.begin(), v.end(), 0.0f);
			for (size_t e = 0; e < g.tiles.size(); e++) {
				int t = g.tiles[e];
				v[t] = std::max(v[t], g.weights[e]);
			}
			sweep(v, gm, w, h);
			for (int i = 0; i < n; i++) {
				double bright = v[i];
				if (bright <= 0.01) {
					continue;
				}
				bright = std::pow(bright, source_curve);
				cr[i] = float(double(cr[i]) + bright * g.r);
				cg[i] = float(double(cg[i]) + bright * g.g);
				cbl[i] = float(double(cbl[i]) + bright * g.b);
			}
		}
	}

	PackedByteArray bytes;
	bytes.resize(n * 4);
	PackedByteArray solid_out;
	solid_out.resize(n);
	uint8_t *pb = bytes.ptrw();
	uint8_t *ps = solid_out.ptrw();
	auto byte_of = [](double l) -> uint8_t {
		l = std::clamp(l, 0.0, 1.0);
		return uint8_t(int(l * 255.0 + 0.5));
	};
	for (int i = 0; i < n; i++) {
		if (!groups.empty()) {
			pb[i * 4] = byte_of(cr[i]);
			pb[i * 4 + 1] = byte_of(cg[i]);
			pb[i * 4 + 2] = byte_of(cbl[i]);
		} else {
			pb[i * 4] = pb[i * 4 + 1] = pb[i * 4 + 2] = 0;
		}
		pb[i * 4 + 3] = byte_of(light[i]);
		ps[i] = solid_at[i] == 1 ? 255 : 0;
	}
	Dictionary out;
	out["bytes"] = bytes;
	out["solid"] = solid_out;
	return out;
}

} // namespace godot
