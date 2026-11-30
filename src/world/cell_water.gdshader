shader_type canvas_item;
// Phase 107 prototype: CellWater's cells (R8: 0 empty, 1 fresh, 2 salt, 255 solid),
// one texel a 2x2-pixel cell, drawn as water with a light top edge.

uniform vec4 fresh : source_color = vec4(0.22, 0.46, 0.86, 0.72);
uniform vec4 salt : source_color = vec4(0.22, 0.6, 0.64, 0.72);
uniform vec2 cells = vec2(1.0);
uniform float surface_light = 0.4;

void fragment() {
	ivec2 p = ivec2(floor(UV * cells));
	int c = int(texelFetch(TEXTURE, p, 0).r * 255.0 + 0.5);
	if (c != 1 && c != 2) {
		discard;
	}
	vec4 col = c == 2 ? salt : fresh;
	int up = p.y > 0 ? int(texelFetch(TEXTURE, p + ivec2(0, -1), 0).r * 255.0 + 0.5) : 0;
	if (up == 0) {
		col.rgb = mix(col.rgb, vec3(1.0), surface_light);
	}
	COLOR = col;
}
