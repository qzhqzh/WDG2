shader_type canvas_item;

// Image generation occasionally returns a baked near-white checker preview.
// Remove only bright, nearly neutral pixels so timber, stone and cyan energy
// remain untouched. This is deliberately opt-in per rift profile.
void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float high_channel = max(tex.r, max(tex.g, tex.b));
	float low_channel = min(tex.r, min(tex.g, tex.b));
	float chroma = high_channel - low_channel;
	float neutral = 1.0 - smoothstep(0.018, 0.070, chroma);
	float luminance = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// The baked checker clusters around 244/255 and 254/255. Reach full
	// transparency before that range so mipmapped dossier previews do not retain
	// a faint chessboard, while mid-value stone and timber remain opaque.
	float bright = smoothstep(0.900, 0.950, luminance);
	float keyed = neutral * bright;
	tex.a *= 1.0 - keyed;
	COLOR = tex;
}
