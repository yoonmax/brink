// Mist dissolve used for transitions: drifting fog closes in, not a fade to black.
shader_type canvas_item;

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 color : source_color = vec4(0.13, 0.17, 0.21, 1.0);
uniform vec4 color_light : source_color = vec4(0.30, 0.35, 0.41, 1.0);

void fragment() {
	vec2 uv = UV;
	float n = texture(clouds, uv * vec2(1.2, 0.8) + vec2(TIME * 0.01, 0.0)).r;
	float n2 = texture(clouds, uv * 2.3 - vec2(0.0, TIME * 0.008)).r;
	float edge = length(uv - 0.5) * 0.9;
	float v = n * 0.55 + n2 * 0.25 + edge * 0.35;
	float p = progress * 1.6 - 0.3;
	float a = smoothstep(v - 0.25, v + 0.05, p);
	vec3 c = mix(color.rgb, color_light.rgb, n2 * 0.6 * (1.0 - progress * 0.5));
	COLOR = vec4(c, a);
}
