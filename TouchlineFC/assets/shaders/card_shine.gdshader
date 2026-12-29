shader_type canvas_item;

// Diagonal collectible trading-card foil shine sweep (WebGL 2 / GL Compatibility friendly).
uniform vec4 shine_color : source_color = vec4(1.0, 0.9, 0.45, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.28;
uniform float speed : hint_range(0.05, 2.0) = 0.35;
uniform float phase_offset : hint_range(0.0, 10.0) = 0.0;
uniform float band_width : hint_range(0.05, 0.5) = 0.18;
uniform bool double_band = false;

void fragment() {
	// Diagonal coordinate across the card (top-left to bottom-right)
	float diag = UV.x * 0.72 + UV.y * 0.45;
	// Sweep repeats with a long calm pause between passes
	float cycle = fract(TIME * speed + phase_offset) * 4.2 - 0.8;

	float dist = abs(diag - cycle);
	float primary = smoothstep(band_width, 0.0, dist);
	// Soft inner specular highlight
	float core = smoothstep(band_width * 0.30, 0.0, dist) * 0.25;

	float secondary = 0.0;
	if (double_band) {
		float dist2 = abs(diag - (cycle - band_width * 1.15));
		secondary = smoothstep(band_width * 0.50, 0.0, dist2) * 0.22;
	}

	float mask = clamp(primary + core + secondary, 0.0, 1.0);

	// Exact rounded-rect clip matching the card's 12px corner radius so shine runs edge-to-edge cleanly
	vec2 card_size = vec2(236.0, 324.0);
	vec2 p = (UV - 0.5) * card_size;
	vec2 b = card_size * 0.5 - vec2(12.0);
	vec2 q = abs(p) - b;
	float sdf = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 11.0;
	float inside_card = 1.0 - smoothstep(-1.0, 0.5, sdf);

	float alpha = mask * intensity * inside_card;
	vec3 rgb = mix(shine_color.rgb, vec3(1.0, 0.99, 0.95), core);
	COLOR = vec4(rgb, alpha);
}
