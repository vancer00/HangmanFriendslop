shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform bool enabled = true;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float grain_strength : hint_range(0.0, 0.15) = 0.032;
uniform float color_steps : hint_range(8.0, 64.0) = 28.0;

float rand(vec2 co) {
	return fract(sin(dot(co.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 col = texture(screen_texture, SCREEN_UV);
	if (enabled) {
		// Subtle PS1-inspired color quantization
		col.rgb = floor(col.rgb * color_steps + 0.5) / color_steps;
		// Subtle film grain scaled dynamically to actual viewport / Retina pixel resolution
		vec2 screen_px = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);
		float g = (rand(screen_px + fract(TIME * 17.3)) - 0.5) * grain_strength;
		col.rgb += vec3(g);
		// Moody dungeon vignette
		float dist = distance(SCREEN_UV, vec2(0.5));
		float vig = smoothstep(0.32, 0.85, dist) * vignette_strength;
		col.rgb *= (1.0 - vig);
	}
	COLOR = col;
}
