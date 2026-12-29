shader_type canvas_item;

// 16-bit GBA/SNES hue-shifted 3-tone pixel-art palette shader.
// Expects crisp un-antialiased grayscale PNG layers:
//   Outline:   luma < 0.25  -> crisp dark-indigo pixel ink
//   Shadow:    0.25..0.70   -> cool-shifted deep shade of tint_color
//   Midtone:   0.70..0.92   -> pure tint_color
//   Highlight: luma >= 0.92 -> warm-shifted 16-bit specular highlight

uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.095, 0.102, 0.18, 1.0);

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.5) {
		discard;
	}

	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	vec3 rgb;

	if (luma < 0.25) {
		rgb = outline_color.rgb;
	} else if (luma < 0.70) {
		// Cool-shifted 16-bit shadow
		rgb = mix(tint_color.rgb * 0.62, vec3(0.08, 0.09, 0.24), 0.18);
	} else if (luma < 0.92) {
		// Pure base midtone
		rgb = tint_color.rgb;
	} else {
		// Warm-shifted 16-bit highlight
		rgb = mix(tint_color.rgb, vec3(1.0, 0.98, 0.86), 0.34);
	}

	COLOR = vec4(rgb, tex.a * tint_color.a) * v_modulate;
}
