shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(0.08, 0.36, 0.46, 0.42);
uniform float wave_amp : hint_range(0.0, 0.02) = 0.0055;

void fragment() {
	vec2 uv = SCREEN_UV;
	uv.x += sin(uv.y * 18.0 + TIME * 2.8) * wave_amp;
	uv.y += cos(uv.x * 14.0 + TIME * 2.3) * wave_amp * 0.7;
	uv = clamp(uv, vec2(0.002), vec2(0.998));

	vec3 scene_col = texture(screen_texture, uv).rgb;
	float dist = distance(SCREEN_UV, vec2(0.5));
	float vignette = smoothstep(0.25, 0.85, dist);

	vec3 tinted = mix(scene_col, tint_color.rgb, tint_color.a + vignette * 0.28);
	COLOR = vec4(tinted, 1.0);
}
