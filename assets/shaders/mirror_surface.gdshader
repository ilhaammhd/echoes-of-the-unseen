shader_type spatial;
render_mode unshaded;
uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform vec4 crop;
uniform float distortion_level = 0.0;
uniform float silhouette_alpha = 0.0;
uniform float fracture_amount = 0.0;
void fragment(){
	vec2 local = (UV - vec2(0.5)) * crop.xy;
	vec2 sample_uv = vec2(0.5) + vec2(-local.x + crop.z, local.y + crop.w);
	sample_uv.x += 0.003 * distortion_level * sin(TIME + UV.y * 18.0);
	vec3 reflected = texture(reflection, sample_uv).rgb;
	float radius = length(UV - vec2(0.52,0.46));
	float cracks = 1.0 - smoothstep(0.0,0.025,abs(sin(atan(UV.y-0.46, UV.x-0.52)*7.0+radius*2.0)));
	ALBEDO = mix(reflected * vec3(0.93,0.98,0.97) * (1.0 - 0.20 * silhouette_alpha), vec3(0.72), cracks * fracture_amount * 0.6);
}
