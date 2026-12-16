shader_type canvas_item;
uniform float amount = 0.32;
uniform float fall = 0.0;
void fragment() {
	vec2 c = UV - 0.5;
	float v = smoothstep(0.35, 0.95, length(c * vec2(1.0, 1.15)));
	COLOR = vec4(0.03, 0.05, 0.07, v * (amount + fall * 0.35));
}
