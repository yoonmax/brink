// Luminous goal ring: an architectural object made of light.
shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.88, 0.72, 1.0);
uniform float energy = 4.0;
uniform float pulse = 0.0;
varying vec3 opos;

void vertex() { opos = VERTEX; }

void fragment() {
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float a = atan(opos.y, opos.x);
	float travel = 0.5 + 0.5 * sin(a * 1.0 - TIME * 0.8);
	float breathe = 0.92 + 0.08 * sin(TIME * 1.3);
	float e = energy * breathe * (0.85 + travel * 0.3) * (1.0 + pulse * 2.5);
	ALBEDO = color.rgb * e * (0.75 + nv * 0.25);
}
