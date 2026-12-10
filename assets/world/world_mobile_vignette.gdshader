shader_type canvas_item;

// Fast 540p RGBA8 mobile PSX shader: true clinical monochrome + subtle 4x4 Bayer ordered dithering + vignette + glitch.
// Because JuiceManager sets mobile viewport to 960x540 Linear RGBA8, hint_screen_texture is only ~2 MB (10x lighter than 1080p HDR).
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;

uniform float saturation : hint_range(0.0, 1.0) = 0.08;
uniform float contrast : hint_range(0.5, 2.0) = 1.12;
uniform bool enable_dithering = true;
uniform float color_depth : hint_range(8.0, 64.0, 1.0) = 28.0;
uniform float dither_intensity : hint_range(0.0, 0.35) = 0.06;
uniform float dither_scale : hint_range(1.0, 4.0, 1.0) = 1.0;
uniform bool enable_vignette = true;
uniform float vignette_opacity : hint_range(0.0, 1.0) = 0.38;
uniform bool enable_scanlines = false;
uniform float scanline_opacity : hint_range(0.0, 0.15) = 0.02;
uniform float glitch_flash : hint_range(0.0, 1.0) = 0.0;

const float bayer4[16] = float[](
	 0.0 / 16.0,  8.0 / 16.0,  2.0 / 16.0, 10.0 / 16.0,
	12.0 / 16.0,  4.0 / 16.0, 14.0 / 16.0,  6.0 / 16.0,
	 3.0 / 16.0, 11.0 / 16.0,  1.0 / 16.0,  9.0 / 16.0,
	15.0 / 16.0,  7.0 / 16.0, 13.0 / 16.0,  5.0 / 16.0
);

void fragment() {
	vec3 src = texture(screen_texture, SCREEN_UV).rgb;
	float lum = dot(src, vec3(0.299, 0.587, 0.114));
	lum = clamp((lum - 0.5) * contrast + 0.5, 0.0, 1.0);

	if (enable_dithering) {
		float s = max(1.0, dither_scale);
		vec2 p = floor(FRAGCOORD.xy / s);
		int x = int(mod(p.x, 4.0));
		int y = int(mod(p.y, 4.0));
		int idx = clamp(x + y * 4, 0, 15);
		float mask = smoothstep(0.02, 0.10, lum) * (1.0 - smoothstep(0.90, 0.98, lum));
		lum = clamp(lum + (bayer4[idx] - 0.5) * dither_intensity * mask, 0.0, 1.0);
		lum = floor(lum * color_depth + 0.5) / color_depth;
	}

	// Clinical cold monochrome with tiny original tint bleed (preserves red damage/blood hints subtly)
	vec3 mono = mix(vec3(0.02, 0.025, 0.035), vec3(0.96, 0.97, 0.99), lum);
	vec3 col = mix(mono, src, saturation);

	if (enable_scanlines) {
		float line = step(1.0, mod(FRAGCOORD.y, 2.0));
		col -= vec3(line * scanline_opacity);
	}

	if (enable_vignette) {
		vec2 d = UV - vec2(0.5);
		float vig = smoothstep(0.22, 0.78, dot(d, d) * 2.0);
		col = mix(col, vec3(0.01, 0.012, 0.018), vig * vignette_opacity);
	}

	if (glitch_flash > 0.001) {
		float bands = step(0.5, fract(UV.y * 28.0 + TIME * 12.0));
		col = mix(col, vec3(bands * 0.94), glitch_flash * 0.85);
	}

	COLOR = vec4(clamp(col, 0.0, 1.0), 1.0);
}
