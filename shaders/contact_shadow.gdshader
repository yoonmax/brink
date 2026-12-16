// Soft contact shadow under the ball (multiplicative blob).
shader_type spatial;
render_mode blend_mul, depth_draw_never, cull_disabled, unshaded, shadows_disabled, fog_disabled;

uniform float strength = 0.45;

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float s = pow(clamp(1.0 - r, 0.0, 1.0), 1.6) * strength;
	ALBEDO = vec3(1.0 - s);
}
