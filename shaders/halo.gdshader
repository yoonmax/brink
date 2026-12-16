// Soft additive glow (billboard halo around rings, light pools on floors).
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.85, 0.66, 1.0);
uniform float intensity = 0.6;
uniform float ring_radius = 0.0; // 0 = disc glow, >0 = ring glow (in UV units)
uniform float ring_width = 0.08;
uniform bool billboard = false;
uniform float pulse = 0.0;

void vertex() {
	if (billboard) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	}
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float g;
	if (ring_radius > 0.0) {
		g = exp(-pow((r - ring_radius) / ring_width, 2.0));
		g += exp(-pow((r - ring_radius) / (ring_width * 4.0), 2.0)) * 0.25;
	} else {
		g = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	}
	g *= smoothstep(1.0, 0.85, r);
	ALBEDO = color.rgb * g * intensity * (1.0 + pulse);
}
