shader_type canvas_item;

// Zero-copy mobile post overlay (NO hint_screen_texture = zero GMEM flush / FBO copy stall on Adreno 610).
// Draws subtle animated monochrome film noise/grain + soft clinical vignette + transition glitch flash.
uniform bool enable_noise = true;
uniform bool enable_vignette = true;
uniform float noise_opacity : hint_range(0.0, 0.25) = 0.055;
uniform float vignette_opacity : hint_range(0.0, 1.0) = 0.34;
uniform float glitch_flash : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float alpha = 0.0;
	vec3 col = vec3(0.02, 0.022, 0.028);

	if (enable_noise) {
		float t = floor(TIME * 10.0);
		float n = hash12(floor(FRAGCOORD.xy) + vec2(t * 17.0, t * 31.0));
		// Subtle monochrome salt-and-pepper grain (dark & light specks)
		col = vec3(step(0.5, n) * 0.85);
		alpha = abs(n - 0.5) * 2.0 * noise_opacity;
	}

	if (enable_vignette) {
		vec2 d = UV - vec2(0.5);
		float vig = smoothstep(0.22, 0.78, dot(d, d) * 2.0);
		float vig_a = vig * vignette_opacity;
		col = mix(col, vec3(0.01, 0.012, 0.016), clamp(vig * 1.4, 0.0, 1.0));
		alpha = max(alpha, vig_a);
	}

	if (glitch_flash > 0.001) {
		float bands = step(0.5, fract(UV.y * 28.0 + TIME * 12.0));
		col = mix(col, vec3(bands * 0.94), glitch_flash);
		alpha = max(alpha, glitch_flash * 0.85);
	}

	COLOR = vec4(col, clamp(alpha, 0.0, 0.88));
}
