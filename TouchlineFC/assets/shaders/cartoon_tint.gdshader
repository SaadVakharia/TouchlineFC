shader_type canvas_item;

uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 outline_color : source_color = vec4(0.11, 0.125, 0.22, 1.0);
uniform float outline_threshold : hint_range(0.0, 0.5) = 0.28;
uniform float tint_strength : hint_range(0.0, 1.0) = 1.0;

varying vec4 v_modulate;

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float luma = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float fill_mask = smoothstep(outline_threshold - 0.08, outline_threshold + 0.12, luma);
	vec3 tinted = mix(tex.rgb, tint_color.rgb * luma, tint_strength);
	vec3 final_rgb = mix(outline_color.rgb, tinted, fill_mask);
	COLOR = vec4(final_rgb, tex.a * tint_color.a) * v_modulate;
}
