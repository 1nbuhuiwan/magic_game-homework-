shader_type spatial;
render_mode cull_disabled;

uniform sampler2D map_mask : filter_nearest, repeat_disable;
uniform sampler2D grass_tex : filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : filter_nearest, repeat_enable;

// 河面 / 桥面**画在地面这一张四边形上**，不再单独摆 3D 薄板。
// 3D 薄板（桥顶 0.10 高）会把站在桥上的人脚下那截挡住 —— 人站在 y=0，桥面在 y>0，
// 桥面在镜头里比人的脚更"近"，深度测试就把它盖住了（用户 2026-11-25 报的穿模）。
// 这些 uniform 由 forest_level.gd 按 RIVER_* / BRIDGE_* 常量算成 uv 传进来。
uniform vec2 river_x = vec2(0.464, 0.551);
uniform vec2 river_z = vec2(0.09, 1.0);
uniform vec4 bridge_z = vec4(0.587, 0.669, 0.692, 0.774);
// ALBEDO 是**线性**空间；关卡那边传进来的是 srgb_to_linear() 过的值，
// 和原来 3D 薄板的 albedo_color 观感一致（不然水面会白白亮一大截）。
uniform vec3 water_col = vec3(0.0100, 0.0889, 0.2331);
uniform vec3 bridge_col = vec3(0.1475, 0.0637, 0.0220);

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

// uv 落在 [r.x, r.y] 区间里就是 1
float band(float v, vec2 r) {
	return step(r.x, v) * step(v, r.y);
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

	vec3 col = mix(dirt_col, grass_col, green);

	// 河道 + 两座桥（桥跨在河上，和地图遮罩里那两条蓝条位置一致）
	float in_river = band(v_uv.x, river_x) * band(v_uv.y, river_z);
	float on_bridge = in_river * max(band(v_uv.y, bridge_z.xy), band(v_uv.y, bridge_z.zw));
	// 水面给一点点贴图起伏，别是一块死板的纯色
	vec3 water = water_col * (0.92 + 0.20 * dirt.r);
	vec3 plank = bridge_col * (0.88 + 0.26 * dirt.r);
	col = mix(col, water, in_river);
	col = mix(col, plank, on_bridge);

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
