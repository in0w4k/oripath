shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.99, 0.96, 1.0);
uniform float intensity : hint_range(0.0, 3.0) = 1.35;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * 2.0;
	float r = length(d);
	float core = pow(clamp(1.0 - r, 0.0, 1.0), 1.55);
	float inner = pow(clamp(1.0 - r * 1.45, 0.0, 1.0), 2.2) * 0.65;
	ALBEDO = glow_color.rgb * intensity;
	ALPHA = clamp((core + inner) * glow_color.a, 0.0, 1.0);
}
