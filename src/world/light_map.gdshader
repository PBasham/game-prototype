shader_type canvas_item;
// The light overlay (multiply), Phase 99. The map (LightJob / LightStep) holds, per tile,
// the torches' colored light (RGB) and the sky light (A, before the sky's color), and is
// recomputed only when blocks change. Each frame this adds the sky's color (day and
// night) and the moving lights (held lights, wisps, glowing enemies, light orbs, the
// mining tool), spread tile by tile like Terraria's every frame (dyn_tex, Phase 99c).
// A new map fades in over the last one (LightMap.fade_seconds).
render_mode blend_mul;

uniform sampler2D prev_tex : filter_linear, repeat_disable;
// Moving lights (Phase 99c), spread tile by tile every frame over the window on screen
// (LightStep.dynamic): RGB, the window's corner and size in tiles from the map's corner.
uniform sampler2D dyn_tex : filter_linear, repeat_disable;
uniform vec2 dyn_origin = vec2(0.0);
uniform vec2 dyn_size = vec2(0.0);
uniform float fade = 1.0;
// Sizes of the new and previous maps (tiles), and where the new one's corner is on the
// previous one (tiles), so they line up when the lit area moved.
uniform vec2 cur_size = vec2(1.0);
uniform vec2 prev_size = vec2(1.0);
uniform vec2 shift = vec2(0.0);
uniform vec3 sky = vec3(1.0);
uniform float ambient = 0.0;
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
	// Moving lights, already spread (they stop fading only a few tiles into blocks).
	if (dyn_size.x > 0.0) {
		vec2 q = (UV * cur_size - dyn_origin) / dyn_size;
		if (q.x >= 0.0 && q.y >= 0.0 && q.x <= 1.0 && q.y <= 1.0) {
			l += texture(dyn_tex, q).rgb;
		}
	}
	l = clamp(l, 0.0, 1.0);
	COLOR = vec4(vec3(ambient) + (1.0 - ambient) * l, 1.0);
}
