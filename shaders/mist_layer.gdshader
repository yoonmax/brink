// A horizontal bank of slowly drifting mist far below the platforms.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.33, 0.38, 0.44, 1.0);
uniform float opacity = 0.5;
uniform float scale = 0.012;
uniform vec2 drift = vec2(0.004, 0.0015);
uniform float near_fade = 18.0;
uniform float far_fade = 260.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * scale;
	float a = texture(clouds, uv + drift * TIME).r;
	float b = texture(clouds, uv * 2.1 - drift * TIME * 1.3 + 0.37).r;
	float m = clamp(a * 0.7 + b * 0.5 - 0.12, 0.0, 1.0);
	float dist = length(wpos - CAMERA_POSITION_WORLD);
	float fade = smoothstep(0.0, near_fade, dist) * (1.0 - smoothstep(far_fade * 0.6, far_fade, dist));
	ALBEDO = color.rgb * (0.9 + b * 0.2);
	ALPHA = m * opacity * fade;
}
