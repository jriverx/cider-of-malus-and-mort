shader_type canvas_item;

void fragment() {
	vec4 ink = texture(TEXTURE, UV) * COLOR;
	float green = max(ink.g - max(ink.r, ink.b), 0.0);
	vec3 violet = vec3(ink.g * 0.88, ink.r * 0.55 + ink.b * 0.2, ink.g * 1.15);
	COLOR = vec4(mix(ink.rgb, violet, smoothstep(0.015, 0.09, green)), ink.a);
}
