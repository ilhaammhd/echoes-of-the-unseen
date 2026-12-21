shader_type canvas_item;

uniform float scanline_strength : hint_range(0.0, 0.5) = 0.16;
uniform float grain_strength : hint_range(0.0, 0.3) = 0.06;
uniform float glitch_amount : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV;
	float scan = sin(uv.y * 420.0 + time_sec * 4.0) * 0.5 + 0.5;
	float alpha = scan * scanline_strength;
	float n = (hash(floor(uv * vec2(320.0, 180.0)) + floor(time_sec * 18.0)) - 0.5) * grain_strength;

	// Subtle horizontal surveillance tear band when glitch_amount > 0
	float band = step(0.96 - glitch_amount * 0.12, hash(vec2(floor(uv.y * 28.0), floor(time_sec * 9.0))));
	float red_tint = band * glitch_amount * 0.28;

	COLOR = vec4(0.06 + red_tint + max(0.0, n), 0.06 + max(0.0, n), 0.08 + max(0.0, n), clamp(alpha + abs(n) + red_tint, 0.0, 0.55));
}
