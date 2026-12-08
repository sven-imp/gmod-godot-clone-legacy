shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec4 shallow_color : source_color = vec4(0.18, 0.62, 0.68, 0.58);
uniform vec4 deep_color : source_color = vec4(0.03, 0.20, 0.30, 0.90);
uniform vec4 sky_reflect_color : source_color = vec4(0.60, 0.80, 0.95, 1.0);
uniform vec4 foam_color : source_color = vec4(0.88, 0.95, 0.98, 0.85);

uniform float wave_speed : hint_range(0.1, 3.0) = 1.15;
uniform float wave_height : hint_range(0.0, 0.25) = 0.045;
uniform float refraction_strength : hint_range(0.0, 0.1) = 0.032;
uniform float depth_fade_distance : hint_range(0.2, 8.0) = 2.6;
uniform float foam_distance : hint_range(0.05, 1.2) = 0.32;
uniform bool horrible_mode = false;

uniform sampler2D depth_texture : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

varying vec3 v_world_pos;

float wave_fn(vec2 p, float t) {
	float w = 0.0;
	w += sin(p.x * 1.15 + p.y * 0.65 + t * 1.6) * 0.45;
	w += cos(p.x * 0.85 - p.y * 1.35 + t * 1.25) * 0.35;
	w += sin(p.x * 2.40 + p.y * 1.90 - t * 2.2) * 0.14;
	w += cos(p.x * 3.10 - p.y * 2.70 + t * 2.8) * 0.06;
	return w;
}

vec3 calc_wave_normal(vec2 p, float t) {
	float eps = 0.08;
	float h0 = wave_fn(p, t);
	float hx = wave_fn(p + vec2(eps, 0.0), t);
	float hz = wave_fn(p + vec2(0.0, eps), t);
	// Fine micro-ripples
	float r1 = sin(p.x * 6.5 + t * 3.4) * cos(p.y * 5.8 - t * 2.9) * 0.04;
	float r2 = sin((p.x + p.y) * 9.0 - t * 4.1) * 0.025;
	vec3 n = normalize(vec3((h0 - hx) * 0.32 + r1, 1.0, (h0 - hz) * 0.32 + r2));
	return n;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float disp = wave_fn(wp.xz, TIME * wave_speed) * wave_height;
	if (horrible_mode) {
		disp = floor(wave_fn(wp.xz * 0.35, TIME * 3.0) * 4.0) * 0.08;
	}
	VERTEX.y += disp;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	vec3 world_norm = calc_wave_normal(v_world_pos.xz, t);
	if (horrible_mode) {
		world_norm = normalize(floor(world_norm * 3.0) * 0.5);
	}
	// Convert world-space wave normal into view space for Godot's fragment NORMAL
	NORMAL = normalize((VIEW_MATRIX * vec4(world_norm, 0.0)).xyz);

	// Reconstruct scene depth behind water surface
	float raw_depth = texture(depth_texture, SCREEN_UV).r;
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, raw_depth);
	vec4 view_scene = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	view_scene.xyz /= view_scene.w;
	float water_depth = max(0.0, (-view_scene.z) - (-VERTEX.z));

	// Screen-space refraction with depth check so foreground objects don't bleed
	vec2 refract_uv = clamp(SCREEN_UV + world_norm.xz * refraction_strength * clamp(water_depth * 0.8, 0.0, 1.0), vec2(0.002), vec2(0.998));
	float refr_raw_depth = texture(depth_texture, refract_uv).r;
	vec4 refr_view = INV_PROJECTION_MATRIX * vec4(vec3(refract_uv * 2.0 - 1.0, refr_raw_depth), 1.0);
	refr_view.xyz /= refr_view.w;
	if (-refr_view.z < -VERTEX.z) {
		refract_uv = SCREEN_UV;
	}
	vec3 refracted_bg = texture(screen_texture, refract_uv).rgb;

	// Beer-Lambert depth absorption
	float depth_factor = 1.0 - exp(-water_depth / depth_fade_distance);
	vec3 water_tint = mix(shallow_color.rgb, deep_color.rgb, depth_factor);
	float tint_alpha = mix(shallow_color.a, deep_color.a, depth_factor);

	// Subtle underwater caustic shimmer
	float caustic = sin(v_world_pos.x * 3.8 + t * 2.0) * sin(v_world_pos.z * 3.8 - t * 1.7);
	caustic = smoothstep(0.45, 0.95, caustic) * (1.0 - depth_factor) * 0.16;

	vec3 under_color = mix(refracted_bg, water_tint, tint_alpha) + vec3(0.15, 0.35, 0.40) * caustic;

	// Schlick Fresnel reflection
	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = 0.04 + 0.96 * pow(1.0 - ndotv, 4.2);

	// Shoreline / edge foam where depth is shallow
	float foam_noise = sin(v_world_pos.x * 7.5 + t * 2.5) * cos(v_world_pos.z * 7.5 - t * 2.1) * 0.5 + 0.5;
	float edge = 1.0 - smoothstep(0.0, foam_distance, water_depth);
	float foam_mask = clamp(edge * (0.65 + 0.55 * foam_noise), 0.0, 1.0);

	vec3 final_col = mix(under_color, sky_reflect_color.rgb, fresnel * 0.72);
	final_col = mix(final_col, foam_color.rgb, foam_mask * foam_color.a);

	if (horrible_mode) {
		vec2 block_uv = floor(SCREEN_UV * vec2(32.0, 18.0)) / vec2(32.0, 18.0);
		vec3 block_bg = texture(screen_texture, block_uv).rgb;
		float checker = mod(floor(v_world_pos.x * 2.0) + floor(v_world_pos.z * 2.0), 2.0);
		final_col = mix(block_bg, vec3(0.95, 0.15, 0.72), 0.72);
		final_col = mix(final_col, vec3(0.25, 0.95, 0.08), checker * 0.58);
	}

	ALBEDO = final_col;
	ALPHA = 1.0;
	ROUGHNESS = mix(0.06, 0.35, foam_mask);
	METALLIC = 0.05;
	SPECULAR = 0.85;
}
