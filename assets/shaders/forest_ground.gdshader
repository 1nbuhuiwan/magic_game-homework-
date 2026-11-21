shader_type spatial;
render_mode cull_disabled;

uniform sampler2D map_mask : filter_nearest, repeat_disable;
uniform sampler2D grass_tex : filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : filter_nearest, repeat_enable;

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	vec4 mask = texture(map_mask, v_uv);
	// 绿色森林 → 草地；白色路径/其它 → 土路。0.06..0.30 做柔和过渡。
	float green = smoothstep(0.06, 0.30, mask.g - max(mask.r, mask.b));
	vec4 grass = texture(grass_tex, v_uv * vec2(56.0, 28.0));
	vec4 dirt = texture(dirt_tex, v_uv * vec2(36.0, 18.0));
	// 旧森林的草地更深；土路压成深棕，不要发白。
	vec3 grass_col = grass.rgb * vec3(0.42, 0.52, 0.36);
	vec3 dirt_col = dirt.rgb * vec3(0.58, 0.48, 0.34);
	ALBEDO = mix(dirt_col, grass_col, green);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
