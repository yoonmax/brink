// The void: desaturated charcoal-blue gradient with drifting soft haze.
shader_type sky;

uniform vec4 top_color : source_color = vec4(0.10, 0.145, 0.185, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.26, 0.31, 0.36, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.067, 0.098, 0.122, 1.0);
uniform vec4 haze_color : source_color = vec4(0.36, 0.41, 0.46, 1.0);
uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec4 sun_glow : source_color = vec4(0.55, 0.52, 0.5, 1.0);
uniform vec3 sun_dir = vec3(0.3, 0.5, 0.8);

void sky() {
	vec3 d = EYEDIR;
	float y = d.y;
	vec3 col = mix(horizon_color.rgb, top_color.rgb, smoothstep(0.0, 0.55, y));
	col = mix(col, bottom_color.rgb, smoothstep(0.0, -0.45, y));
	// Soft cloud banks wrapped around the horizon.
	float az = atan(d.x, d.z) / 6.2831853;
	float t = TIME * 0.0025;
	float c1 = texture(clouds, vec2(az * 2.0 + t, y * 1.6 + 0.3)).r;
	float c2 = texture(clouds, vec2(az * 3.0 - t * 1.7, y * 2.4 + 0.7)).r;
	float band = exp(-pow((y - 0.02) / 0.32, 2.0));
	float c = (c1 * 0.6 + c2 * 0.4) * band;
	col = mix(col, haze_color.rgb, c * 0.55);
	float s = pow(clamp(dot(d, normalize(sun_dir)), 0.0, 1.0), 6.0);
	col += sun_glow.rgb * s * 0.12;
	COLOR = col;
}
