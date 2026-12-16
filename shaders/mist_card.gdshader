// Billboarded soft fog volume used to layer atmospheric depth.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform sampler2D clouds : filter_linear_mipmap, repeat_enable;
uniform vec4 color : source_color = vec4(0.32, 0.37, 0.43, 1.0);
uniform float opacity = 0.35;
uniform float seed = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec2 c = UV - 0.5;
	float r = length(c * vec2(1.0, 1.6)) * 2.0;
	float shape = 1.0 - smoothstep(0.25, 1.0, r);
	float n = texture(clouds, UV * 0.7 + vec2(seed, seed * 0.37) + vec2(TIME * 0.003, 0.0)).r;
	float dist = length(NODE_POSITION_WORLD - CAMERA_POSITION_WORLD);
	float near = smoothstep(6.0, 26.0, dist);
	ALBEDO = color.rgb;
	ALPHA = shape * (0.35 + n * 0.85) * opacity * near;
}
