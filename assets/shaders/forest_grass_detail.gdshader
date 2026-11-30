shader_type spatial;
render_mode cull_disabled, depth_draw_never, blend_mix;

uniform sampler2D map_mask : filter_nearest, repeat_disable;
uniform sampler2D grass_tex : filter_nearest, repeat_enable;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	vec4 mask = texture(map_mask, v_uv);
	float green = smoothstep(0.06, 0.30, mask.g - max(mask.r, mask.b));
	vec2 uv = v_uv * vec2(112.0, 56.0);
	vec3 d1 = texture(grass_tex, uv + vec2(0.37, 0.61)).rgb;
	vec3 d2 = texture(grass_tex, uv * 0.5 + vec2(0.71, 0.23)).rgb;
	vec3 detail = mix(d1, d2, 0.35);
	ALBEDO = detail * vec3(0.42, 0.52, 0.36);
	ALPHA = green * 0.30;
}
