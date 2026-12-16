// Frosted resin / milky acrylic sphere. A mostly-opaque shader that fakes
// light diffusion: wrapped diffuse, back-light leakage near the rim, soft
// broad specular, warm floor bounce and faint internal clouding that makes
// the true physical rotation readable.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 tint : source_color = vec4(0.96, 0.93, 0.885, 1.0);
uniform vec4 inner_tint : source_color = vec4(1.0, 0.86, 0.70, 1.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float wrap = 0.55;
uniform float translucency = 0.55;
uniform float spec_strength = 0.22;
uniform float bounce = 0.30;
uniform float materialize = 1.0;
uniform float glow_boost = 0.0;

varying vec3 opos;
varying vec3 wnrm;

void vertex() {
	opos = VERTEX;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Internal clouding in object space (rotates with the ball).
	vec3 p = opos * 1.6;
	float c1 = texture(noise_tex, p.xy * 0.5 + p.z * 0.31).g;
	float c2 = texture(noise_tex, p.yz * 0.5 + p.x * 0.27).g;
	float cloud = (c1 + c2) * 0.5;
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 col = tint.rgb * (0.965 + (cloud - 0.5) * 0.09);
	// Slightly denser, warmer core seen through the centre.
	col = mix(col, col * vec3(1.0, 0.97, 0.93), (1.0 - fres) * 0.5);
	ALBEDO = col;
	ROUGHNESS = 0.8;
	SPECULAR = 0.12;
	// Warm light bounced up from the stone and a little internal glow.
	float down = clamp(-wnrm.y, 0.0, 1.0);
	vec3 em = inner_tint.rgb * (bounce * down * down + 0.035 + pow(fres, 3.0) * 0.06);
	// Materialisation: brief luminous build-up.
	float m = clamp(materialize, 0.0, 1.0);
	em += inner_tint.rgb * (1.0 - m) * 1.6 + inner_tint.rgb * glow_boost;
	EMISSION = em;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float diff = clamp((ndl + wrap) / (1.0 + wrap), 0.0, 1.0);
	// Light diffuses through the resin: flatten the terminator considerably.
	diff = mix(diff, 0.55, 0.35);
	float nv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float back = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 2.0) * pow(1.0 - nv, 2.0);
	float edge = pow(1.0 - nv, 4.0) * clamp(ndl + 0.6, 0.0, 1.0);
	vec3 lc = LIGHT_COLOR / PI;
	// Shadowing is softened: diffusion lets some light into the shadowed half.
	float att = mix(0.6, 1.0, ATTENUATION);
	DIFFUSE_LIGHT += lc * att * diff;
	DIFFUSE_LIGHT += lc * att * vec3(1.0, 0.88, 0.75) * (back * translucency + edge * 0.35);
	vec3 h = normalize(LIGHT + VIEW);
	float sp = pow(clamp(dot(NORMAL, h), 0.0, 1.0), 28.0);
	float sp2 = pow(clamp(dot(NORMAL, h), 0.0, 1.0), 6.0);
	SPECULAR_LIGHT += lc * ATTENUATION * (sp * spec_strength + sp2 * 0.035) * (0.4 + 0.6 * pow(1.0 - nv, 2.0) + 0.6);
}
