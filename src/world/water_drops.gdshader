shader_type canvas_item;
// Phase 102b: WaterFx's droplets, drawn on the GPU. Each one is a MultiMesh instance
// whose custom data is its speed (x, y, world pixels a second), when it was made and how
// long it flies; its position is worked out here every frame, so the CPU never moves it.

uniform float now = 0.0;
uniform float gravity = 420.0;
// Positions snap to this grid (world pixels; 0.5 = art pixels).
uniform float px = 0.5;

varying float fade;

void vertex() {
	vec4 c = INSTANCE_CUSTOM;
	float age = now - c.z;
	if (age < 0.0 || age > c.w) {
		VERTEX = vec2(-1e7);  // dead: far away
		fade = 0.0;
	} else {
		vec2 off = c.xy * age + vec2(0.0, 0.5 * gravity * age * age);
		VERTEX += floor(off / px) * px;
		fade = clamp((c.w - age) * 8.0, 0.0, 1.0) * 0.85;
	}
}

void fragment() {
	COLOR.a *= fade;
}
