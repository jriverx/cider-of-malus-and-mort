shader_type canvas_item;

// One palette for every original frame, including the unarmed and water sets.
uniform vec4 ink : source_color = vec4(0.18, 0.025, 0.045, 1.0);
uniform vec4 shadow : source_color = vec4(0.39, 0.035, 0.085, 1.0);
uniform vec4 crimson : source_color = vec4(0.66, 0.075, 0.13, 1.0);
uniform vec4 highlight : source_color = vec4(0.84, 0.23, 0.18, 1.0);
uniform sampler2D paint_texture : repeat_enable, filter_linear;
uniform float paint_strength : hint_range(0.0, 0.3) = 0.24;
varying vec4 canvas_tint;

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	float maximum = max(source.r, max(source.g, source.b));
	float minimum = min(source.r, min(source.g, source.b));
	float chroma = maximum - minimum;
	float luminance = dot(source.rgb, vec3(0.299, 0.587, 0.114));
	// Black hair, ink, eyes and neutral metal retain their original drawing.
	float red_material = smoothstep(0.055, 0.18, chroma)
		* smoothstep(0.025, 0.15, source.r - source.b)
		* smoothstep(0.06, 0.20, maximum);
	vec3 red = mix(ink.rgb, shadow.rgb, smoothstep(0.06, 0.22, luminance));
	red = mix(red, crimson.rgb, smoothstep(0.16, 0.42, luminance));
	red = mix(red, highlight.rgb, smoothstep(0.40, 0.76, luminance));
	float paint = dot(texture(paint_texture, UV * 5.0).rgb, vec3(0.333333));
	red *= 1.0 + (paint - 0.32) * paint_strength;
	COLOR = vec4(mix(source.rgb, red, red_material), source.a) * canvas_tint;
}
