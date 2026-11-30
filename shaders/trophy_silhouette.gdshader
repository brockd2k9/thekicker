// Locked trophy in the Trophy Room: the trophy's own image as a flat dark
// silhouette (its alpha only), with a faint rim so it reads on black.
shader_type canvas_item;

uniform vec4 fill : source_color = vec4(0.11, 0.11, 0.12, 1.0);
uniform vec4 rim : source_color = vec4(0.26, 0.26, 0.28, 1.0);
// Rim width in texels.
uniform float rim_px = 2.0;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	vec2 px = TEXTURE_PIXEL_SIZE * rim_px;
	float around = min(min(texture(TEXTURE, UV + vec2(px.x, 0.0)).a, texture(TEXTURE, UV - vec2(px.x, 0.0)).a),
		min(texture(TEXTURE, UV + vec2(0.0, px.y)).a, texture(TEXTURE, UV - vec2(0.0, px.y)).a));
	float edge = clamp(a - around, 0.0, 1.0);
	COLOR = vec4(mix(fill.rgb, rim.rgb, edge), a * COLOR.a);
}
