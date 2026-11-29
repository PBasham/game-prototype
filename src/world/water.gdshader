shader_type canvas_item;
// Phase 97e: water drawn on the GPU every frame from data, the way Terraria draws it
// (nothing is pre-drawn). WaterView gives each region of 16x16 tiles a 32x16 data
// texture: the left half one pixel a tile (kind, flags, salt rows, pour columns), the
// right half the tile's open cells and the art rows its water fills. A tile is 16x16
// art pixels; see VoxelLayer._water_shape for what the rows mean.

uniform vec4 fresh_color : source_color = vec4(0.22, 0.46, 0.86, 1.0);
uniform vec4 salt_color : source_color = vec4(0.22, 0.6, 0.64, 1.0);
uniform float alpha = 0.72;
uniform float surface_light = 0.4;
// Phase 100: a gentle shimmer in 2 pixel cells (the old voxel water's detail), drifting
// over time, and streaks running down pouring water so it reads as rushing.
uniform float shimmer = 0.05;
uniform float shimmer_speed = 1.3;
uniform float flow_streaks = 0.09;
uniform float flow_speed = 26.0;
// Phase 102: the old voxel water's look, drawn (the water underneath is tile amounts).
// Pouring streams break into falling pixels at their edges, thin ones into drips:
uniform float pour_ragged = 0.45;
uniform float pour_gaps = 0.3;
// Surface ripples from WaterRipples: one byte a column (half a tile) and tile row, 128
// flat, 1 = one art pixel down (into the water) or up (a crest); blended between
// columns, so the surface moves a pixel at a time.
uniform sampler2D ripple_tex : filter_linear;
uniform vec2 ripple_origin = vec2(0.0);
uniform vec2 ripple_size = vec2(0.0);

varying vec2 world_px;

void vertex() {
	world_px = VERTEX;  // WaterView sits at the world's origin: local is world pixels
}

float cell_hash(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 detail(vec3 col, bool pouring) {
	vec2 cell = floor(world_px / 2.0);
	float h = cell_hash(cell);
	float s = 1.0 + shimmer * sin(TIME * shimmer_speed + h * 6.2831);
	if (pouring) {
		s += flow_streaks * sin((world_px.y - TIME * flow_speed) * 0.55 + h * 2.5);
	}
	return col * s;
}

int byte_of(float v) {
	return int(v * 255.0 + 0.5);
}

int ripple_at(float x, float row) {
	vec2 q = vec2(x / 4.0, row) - ripple_origin;
	if (q.x < 0.5 || q.y < 0.0 || q.x >= ripple_size.x - 0.5 || q.y >= ripple_size.y) {
		return 0;
	}
	vec2 uv = vec2(q.x / ripple_size.x, (floor(q.y) + 0.5) / ripple_size.y);
	return int(round(texture(ripple_tex, uv).r * 255.0)) - 128;
}

// The top filled art row of a resting tile (16 when none).
int top_row_of(int rows) {
	for (int i = 0; i < 16; i++) {
		if (((rows >> i) & 1) == 1) {
			return i;
		}
	}
	return 16;
}

void fragment() {
	vec2 p = UV * vec2(32.0, 16.0);
	ivec2 tile = ivec2(floor(p));
	ivec2 a = ivec2(floor(fract(p) * 16.0));
	vec4 d1 = texelFetch(TEXTURE, tile, 0);
	vec4 d2 = texelFetch(TEXTURE, tile + ivec2(16, 0), 0);
	int flags = byte_of(d1.r);
	int kind = flags & 3;
	int open = byte_of(d2.r) | (byte_of(d2.g) << 8);
	int cell = (a.y / 4) * 4 + a.x / 4;
	float col_x = floor(world_px.x * 2.0) * 0.5 + 0.25;  // the art pixel's middle
	float tile_row = floor(world_px.y / 8.0);
	if (kind == 0) {
		// Air over a surface: a ripple's crest can rise into it (within this region).
		if (tile.y % 16 == 15) {
			discard;
		}
		vec4 b1 = texelFetch(TEXTURE, tile + ivec2(0, 1), 0);
		vec4 b2 = texelFetch(TEXTURE, tile + ivec2(16, 1), 0);
		int bf = byte_of(b1.r);
		if ((bf & 3) != 1 || ((bf >> 6) & 1) == 0) {
			discard;
		}
		int top_b = top_row_of(byte_of(b2.b) | (byte_of(b2.a) << 8));
		int crest = top_b + ripple_at(col_x, tile_row + 1.0);
		if (crest >= 0 || a.y < 16 + crest) {
			discard;
		}
		vec4 cc = ((bf >> 2) & 1) == 1 ? salt_color : fresh_color;
		vec3 c3 = detail(cc.rgb, false);
		if (a.y == 16 + crest) {
			c3 = mix(c3, vec3(1.0), surface_light);
		}
		COLOR = vec4(c3, alpha);
	} else {
	if (kind != 3 && ((open >> cell) & 1) == 0) {
		discard;
	}
	bool salty = ((flags >> 2) & 1) == 1;
	bool top_open = ((flags >> 3) & 1) == 1;
	bool surface = ((flags >> 6) & 1) == 1;
	vec4 col = salty ? salt_color : fresh_color;
	if (kind == 3) {
		// Rock beside water: its edges filled where the water touches, f deep.
		int f = byte_of(d1.g);
		int lrows = byte_of(d2.r) | (byte_of(d2.g) << 8);
		int rrows = byte_of(d2.b) | (byte_of(d2.a) << 8);
		bool hit = (a.x < f && ((lrows >> a.y) & 1) == 1)
			|| (a.x >= 16 - f && ((rrows >> a.y) & 1) == 1)
			|| (a.y < f && ((flags >> 4) & 1) == 1)
			|| (a.y >= 16 - f && ((flags >> 5) & 1) == 1);
		if (!hit) {
			discard;
		}
		COLOR = vec4(col.rgb, alpha);
	} else if (kind == 2) {
		int span = byte_of(d1.a);
		int x0 = span / 17;
		int x1 = span - x0 * 17;
		if (a.x < x0 || a.x >= x1) {
			discard;
		}
		// Ragged, falling edges; thin streams break into drips.
		float n = cell_hash(vec2(floor(world_px.x * 2.0), floor(world_px.y * 2.0 - TIME * flow_speed * 2.0)));
		bool open_l = ((flags >> 4) & 1) == 1;
		bool open_r = ((flags >> 5) & 1) == 1;
		bool open_top = ((flags >> 7) & 1) == 1;
		bool edge = (a.x == x0 && (x0 > 0 || open_l)) || (a.x == x1 - 1 && (x1 < 16 || open_r));
		if (edge && n < pour_ragged) {
			discard;
		}
		// The top of a falling sheet breaks up too (it isn't a square block).
		if (open_top && a.y < 3 && n < pour_ragged * (1.0 - float(a.y) / 3.0) + 0.15) {
			discard;
		}
		if (x1 - x0 <= 4 && n > 1.0 - pour_gaps) {
			discard;
		}
		COLOR = vec4(detail(col.rgb, true), alpha);
	} else {
		int rows = byte_of(d2.b) | (byte_of(d2.a) << 8);
		int top_at = -1;
		if (surface) {
			// The surface tile: its top moves with the ripples.
			top_at = top_row_of(rows) + ripple_at(col_x, tile_row);
			if (a.y < top_at) {
				discard;
			}
		} else if (((rows >> a.y) & 1) == 0) {
			discard;
		}
		int srows = byte_of(d1.g) | (byte_of(d1.b) << 8);
		col = ((srows >> a.y) & 1) == 1 ? salt_color : fresh_color;
		// The surface: nothing filled above this row and open air there.
		bool top;
		if (surface) {
			top = a.y == top_at;
		} else if (a.y == 0) {
			top = top_open;
		} else {
			int up_cell = ((a.y - 1) / 4) * 4 + a.x / 4;
			top = ((rows >> (a.y - 1)) & 1) == 0 && ((open >> up_cell) & 1) == 1;
		}
		col.rgb = detail(col.rgb, false);
		if (top) {
			col.rgb = mix(col.rgb, vec3(1.0), surface_light);
		}
		COLOR = vec4(col.rgb, alpha);
	}
	}  // kind != 0
}
