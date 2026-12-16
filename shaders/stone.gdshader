// Architectural stone: fine-grained warm plaster / ceramic with restrained
// luminous inlay lines. Web-friendly: one texture, three triplanar taps.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo : source_color = vec4(0.86, 0.82, 0.765, 1.0);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float tex_scale = 0.22;
uniform float roughness_base = 0.78;
uniform float specular_amt = 0.38;
uniform vec4 glow_color : source_color = vec4(1.0, 0.86, 0.68, 1.0);
uniform float glow_energy = 2.4;
uniform float glow_inset = 0.13;
uniform float glow_width = 0.04;
uniform float groove_inset = 0.30;
uniform float groove_amt = 0.12;
// Surface variants: polished (low friction) and rough (high drag).
uniform float polish = 0.0;
uniform float rough = 0.0;
// Fade toward the void colour as geometry descends into the abyss.
uniform vec4 void_color : source_color = vec4(0.13, 0.165, 0.2, 1.0);
uniform float base_y = 0.0;
uniform float fade_depth = 26.0;
uniform float glow_pulse = 0.0;
uniform float near_fade = 2.6;   // stone this close to the lens dissolves (screen-door)

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 tri_noise(vec3 p, vec3 n, float sc) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= (w.x + w.y + w.z);
	vec3 a = texture(noise_tex, p.zy * sc).rgb;
	vec3 b = texture(noise_tex, p.xz * sc).rgb;
	vec3 c = texture(noise_tex, p.xy * sc).rgb;
	return a * w.x + b * w.y + c * w.z;
}

void fragment() {
	// Dissolve anything right in front of the lens so the camera never shows
	// a wall of stone when it brushes past architecture.
	float vd = length(VERTEX);
	if (vd < near_fade) {
		const float bayer[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
		ivec2 fc = ivec2(FRAGCOORD.xy) % 4;
		float th = (bayer[fc.y * 4 + fc.x] + 0.5) / 16.0;
		if (smoothstep(near_fade * 0.45, near_fade, vd) < th) {
			discard;
		}
	}
	vec3 nz = tri_noise(wpos, wnrm, tex_scale);
	float big = texture(noise_tex, wpos.xz * 0.021 + vec2(wpos.y * 0.013)).b;
	float mott = (nz.g - 0.5) * 0.07 + (big - 0.5) * 0.09;
	float grain = (nz.r - 0.5) * (0.035 + rough * 0.09);
	vec3 col = albedo.rgb * (1.0 + mott + grain);

	float top = step(0.99, COLOR.r);
	float ed = UV2.x;
	float aa = max(fwidth(ed) * 1.25, 0.0015);

	// Recessed groove: a dark hairline with a lit lip beside it.
	float g0 = smoothstep(groove_inset - 0.014 - aa, groove_inset - 0.014, ed) * (1.0 - smoothstep(groove_inset - aa, groove_inset, ed));
	float g1 = smoothstep(groove_inset, groove_inset + aa, ed) * (1.0 - smoothstep(groove_inset + 0.01, groove_inset + 0.01 + aa, ed));
	col *= 1.0 - g0 * groove_amt * top;
	col *= 1.0 + g1 * groove_amt * 0.35 * top;

	// Luminous inlay.
	float gs = (UV.x < 0.0) ? COLOR.b : COLOR.a;
	float line = smoothstep(glow_inset - aa, glow_inset, ed) * (1.0 - smoothstep(glow_inset + glow_width, glow_inset + glow_width + aa, ed));
	float halo = exp(-abs(ed - (glow_inset + glow_width * 0.5)) * 11.0);
	float glow = gs * top;

	// Polished stone: darker, glossy, with faint lengthwise streaks.
	float streak = texture(noise_tex, vec2(UV.x * 0.35, UV.y * 0.02)).g;
	col = mix(col, col * vec3(0.80, 0.83, 0.88) * (0.96 + streak * 0.08), polish);
	// Rough stone: warmer, sandier.
	col = mix(col, col * vec3(1.02, 0.93, 0.82), rough);

	float d = clamp((base_y - wpos.y) / fade_depth, 0.0, 1.0);
	col = mix(col, void_color.rgb, d * 0.92);

	ALBEDO = col + glow_color.rgb * halo * glow * 0.06;
	ROUGHNESS = mix(roughness_base - nz.r * 0.12, 0.18, polish) + rough * 0.15;
	SPECULAR = mix(specular_amt, 0.6, polish);
	float e = glow_energy * (1.0 + glow_pulse);
	EMISSION = glow_color.rgb * glow * (line * e + halo * 0.09 * e);
}
