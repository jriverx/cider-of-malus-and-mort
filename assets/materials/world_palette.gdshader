shader_type canvas_item;

// Art keeps its original ink, alpha and proportions. Each family has an
// editable color grade, independent of hit flashes and opacity animations.
uniform float saturation : hint_range(0.0, 1.0) = 0.6;
uniform float hue_offset : hint_range(-0.1, 0.1) = 0.025;
uniform float brightness : hint_range(0.5, 1.2) = 0.9;
uniform float warmth : hint_range(0.0, 0.3) = 0.05;
varying vec4 canvas_tint;

vec3 rgb_to_hsv(vec3 c) {
	vec4 k = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, k.wz), vec4(c.gb, k.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 0.00001)), d / (q.x + 0.00001), q.x);
}

vec3 hsv_to_rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(0.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

void vertex() {
	canvas_tint = COLOR;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV);
	vec3 hsv = rgb_to_hsv(source.rgb);
	hsv.x = fract(hsv.x + hue_offset);
	hsv.y *= saturation;
	hsv.z *= brightness;
	vec3 graded = hsv_to_rgb(hsv);
	float value = dot(graded, vec3(0.299, 0.587, 0.114));
	graded = mix(graded, value * vec3(1.04, 1.0, 0.94), warmth);
	COLOR = vec4(graded, source.a) * canvas_tint;
}
