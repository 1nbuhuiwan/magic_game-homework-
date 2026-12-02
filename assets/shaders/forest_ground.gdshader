shader_type spatial;
render_mode cull_disabled;

// 地面着色器：遮罩由 scripts/world/forest_map.gd 随机生成（Image）。
// 遮罩里用纯色标记地形，这里按颜色分辨：
//   (0,1,0) 绿   = 森林（草）
//   (1,1,1) 白   = 主路线（土路）
//   (0,0,1) 蓝   = 河
//   (1,0,1) 品红 = 桥
//   (0,0,0) 黑   = 异形区域之外（密林阴影）
//
// 河/路/桥都画在这一张平面上（不摆 3D 薄板）—— 走人的平面必须 y ≤ 0.01，
// 否则站在桥上脚会被盖掉（2026-11-25 的坑）。

uniform sampler2D map_mask : filter_linear, repeat_disable;
uniform sampler2D grass_tex : filter_nearest, repeat_enable;
uniform sampler2D dirt_tex : filter_nearest, repeat_enable;

// sRGB → 线性：ALBEDO 是线性空间，不转换颜色会白一大截
uniform vec3 water_col = vec3(0.0100, 0.0889, 0.2331);
uniform vec3 bridge_col = vec3(0.1475, 0.0637, 0.0220);

varying vec2 v_uv;

void vertex() {
	v_uv = UV;
}

void fragment() {
	vec3 mask = texture(map_mask, v_uv).rgb;
	vec4 grass = texture(grass_tex, v_uv * vec2(72.0, 34.0));
	vec4 dirt = texture(dirt_tex, v_uv * vec2(44.0, 22.0));
	vec3 grass_col = grass.rgb * vec3(0.42, 0.52, 0.36);
	vec3 dirt_col = dirt.rgb * vec3(0.58, 0.48, 0.34);

	vec3 col;
	if (mask.r > 0.55 && mask.b > 0.55) {
		// 桥：木板（必须先判桥：品红也满足"蓝>绿"，先判水会把桥画成水）
		col = bridge_col * (0.88 + 0.26 * dirt.r);
	} else if (mask.b > 0.55 && mask.b > mask.g + 0.20) {
		// 河：深蓝 + 一点点纹理，别是死板纯色
		col = water_col * (0.92 + 0.20 * dirt.r);
	} else if (mask.r < 0.12 && mask.g < 0.12 && mask.b < 0.12) {
		// 异形区域之外：压暗成"密林下"的地面，配合外圈树墙和雾
		col = grass_col * 0.30;
	} else {
		// 草 / 土路按绿的多少过渡（遮罩是线性过滤的，边缘自带 1~2 像素羽化）
		float green = smoothstep(0.35, 0.75, mask.g);
		col = mix(dirt_col, grass_col, green);
	}

	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
