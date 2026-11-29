shader_type canvas_item;
// The light overlay (multiply), Phase 99. The map (LightJob / LightStep) holds, per tile,
// the torches' colored light (RGB) and the sky light (A, before the sky's color), and is
// recomputed only when blocks change. Each frame this adds the sky's color (day and
// night) and the moving lights (held lights, wisps, glowing enemies, light orbs) at
// their exact positions, dimmed by the blocks between them and each pixel (solid_tex).
// A new map fades in over the last one (LightMap.fade_seconds).
render_mode blend_mul;

const int MAX_LIGHTS = 32;
const int STEPS = 10;

uniform sampler2D prev_tex : filter_linear, repeat_disable;
uniform sampler2D solid_tex : filter_linear, repeat_disable;
uniform float fade = 1.0;
// Sizes of the new and previous maps (tiles), and where the new one's corner is on the
// previous one (tiles), so they line up when the lit area moved.
uniform vec2 cur_size = vec2(1.0);
uniform vec2 prev_size = vec2(1.0);
uniform vec2 shift = vec2(0.0);
uniform vec3 sky = vec3(1.0);
uniform float ambient = 0.0;
uniform float source_curve = 0.6;
uniform float source_solid_factor = 6.0;
uniform int light_count = 0;
// xy: position (tiles from the map's corner), z: radius (tiles), w: brightness.
uniform vec4 light_pos[MAX_LIGHTS];
uniform vec4 light_col[MAX_LIGHTS];

vec3 lit(vec4 m) {
	return m.a * sky + m.rgb;
}

void fragment() {
	vec4 cur = texture(TEXTURE, UV);
	vec3 l = lit(cur);
	if (fade < 1.0) {
		vec2 pp = (UV * cur_size + shift) / prev_size;
		if (pp.x >= 0.0 && pp.y >= 0.0 && pp.x <= 1.0 && pp.y <= 1.0) {
			l = mix(lit(texture(prev_tex, pp)), l, fade);
		}
	}
	// Moving lights: a tenth of their brightness at their radius through air, blocks
	// dimming them source_solid_factor times faster (as torches in the map).
	vec2 p = UV * cur_size;
	for (int i = 0; i < light_count; i++) {
		vec4 lp = light_pos[i];
		vec2 d = lp.xy - p;
		float dist = length(d);
		if (dist > lp.z * 2.2) {
			continue;
		}
		float solid = 0.0;
		for (int s = 0; s < STEPS; s++) {
			vec2 q = p + d * ((float(s) + 0.5) / float(STEPS));
			solid += texture(solid_tex, q / cur_size).r;
		}
		solid /= float(STEPS);
		float eff = dist * (1.0 - solid) + dist * solid * source_solid_factor;
		float v = pow(0.1, eff / max(lp.z, 1.0)) * lp.w;
		if (v > 0.01) {
			l += pow(v, source_curve) * light_col[i].rgb;
		}
	}
	l = clamp(l, 0.0, 1.0);
	COLOR = vec4(vec3(ambient) + (1.0 - ambient) * l, 1.0);
}
