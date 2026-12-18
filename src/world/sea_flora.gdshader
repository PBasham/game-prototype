shader_type canvas_item;
// Phase 109: the sea plants' sway, on the GPU (SeaFlora used to redraw every plant each
// frame to move them). Each piece's vertex color carries how it sways, not its color:
// r = how much of the sway it gets (0 at the root, 1 at the top), g = its phase (0 to 1
// of a turn), b = how far it sways (world pixels / 8), a = speed factor.

uniform float speed = 1.3;

void vertex() {
	float k = COLOR.r;
	float phase = COLOR.g * TAU;
	float amp = COLOR.b * 8.0;
	VERTEX.x += sin(TIME * speed * COLOR.a + phase) * amp * k;
	COLOR = vec4(1.0);
}
