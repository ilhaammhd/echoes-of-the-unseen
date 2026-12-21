shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform float distortion_level : hint_range(0.0, 1.0) = 0.08;
uniform float silhouette_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float fracture_amount : hint_range(0.0, 1.0) = 0.0;
uniform vec4 glass_tint : source_color = vec4(0.14, 0.19, 0.21, 1.0);
uniform vec4 anomaly_tint : source_color = vec4(0.36, 0.03, 0.05, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;

	// Subtle ripple warp scaled by distortion_level
	vec2 wave = vec2(
		sin(uv.y * 18.0 + t * 2.1) + cos(uv.x * 11.0 - t * 1.4),
		cos(uv.x * 16.0 + t * 1.8)
	) * (0.018 * distortion_level);
	vec2 wuv = uv + wave;

	// View-parallax faux reflection of Room 404 interior
	vec2 parallax = VIEW.xy * 0.14;
	vec2 ruv = clamp(wuv + parallax, vec2(0.0), vec2(1.0));

	// Reflected ceiling bulb & warm desk lamp glow
	float bulb = smoothstep(0.22, 0.01, length(ruv - vec2(0.5, 0.20)));
	float wall_grad = smoothstep(0.0, 0.65, ruv.y) * (1.0 - smoothstep(0.65, 1.0, ruv.y));
	vec3 room_refl = mix(vec3(0.03, 0.035, 0.045), vec3(0.15, 0.16, 0.17), wall_grad);
	room_refl += vec3(0.45, 0.38, 0.26) * bulb * 0.65;

	// Uncanny silhouette figure standing in the mirror
	vec2 head_pos = vec2(0.5 + sin(t * 0.7) * 0.012 * distortion_level, 0.38);
	vec2 torso_pos = vec2(0.5, 0.66);
	float head = smoothstep(0.095, 0.065, length((wuv - head_pos) * vec2(1.25, 1.0)));
	float shoulders = smoothstep(0.22, 0.13, length((wuv - torso_pos) * vec2(0.95, 0.55)));
	float figure = clamp(head + shoulders, 0.0, 1.0);
	// Faint watcher eyes when distortion is high
	float eye_l = smoothstep(0.014, 0.004, length(wuv - (head_pos + vec2(-0.024, -0.005))));
	float eye_r = smoothstep(0.014, 0.004, length(wuv - (head_pos + vec2(0.024, -0.005))));
	float eyes = (eye_l + eye_r) * silhouette_alpha * distortion_level;

	room_refl = mix(room_refl, vec3(0.01, 0.008, 0.012), figure * (0.32 + 0.62 * silhouette_alpha));

	// Procedural radial + angular fracture cracks
	vec2 center_d = wuv - vec2(0.52, 0.46);
	float rad = length(center_d);
	float ang = atan(center_d.y, center_d.x);
	float spoke = abs(sin(ang * 7.0 + sin(rad * 18.0) * 0.65));
	float ring = abs(sin(rad * 26.0 + hash21(floor(wuv * 14.0)) * 3.1));
	float crack_mask = (1.0 - smoothstep(0.0, 0.045, spoke)) * smoothstep(0.65, 0.05, rad);
	crack_mask += (1.0 - smoothstep(0.0, 0.04, ring)) * 0.45 * smoothstep(0.55, 0.08, rad);
	crack_mask = clamp(crack_mask * fracture_amount, 0.0, 1.0);

	// Tarnish vignette around mirror edges
	float edge = smoothstep(0.0, 0.12, uv.x) * smoothstep(1.0, 0.88, uv.x)
		* smoothstep(0.0, 0.10, uv.y) * smoothstep(1.0, 0.90, uv.y);
	vec3 base_col = mix(glass_tint.rgb, anomaly_tint.rgb, distortion_level * 0.65);
	vec3 col = mix(base_col * 0.35, room_refl + base_col * 0.45, edge);
	col = mix(col, vec3(0.75, 0.82, 0.86), crack_mask * 0.7);

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = col + vec3(0.12) * fresnel;
	METALLIC = 0.82;
	ROUGHNESS = mix(0.08, 0.34, (1.0 - edge) * 0.6 + crack_mask * 0.4);
	EMISSION = anomaly_tint.rgb * (distortion_level * 0.35 + crack_mask * 0.45) + vec3(0.7, 0.08, 0.05) * eyes;
}
