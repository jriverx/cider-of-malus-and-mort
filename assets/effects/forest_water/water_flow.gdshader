shader_type canvas_item;
uniform float phase = 0.0;
uniform float flow_speed = 0.025;
void fragment() {
	vec2 uv = UV;
	uv.x += phase * flow_speed;
	uv.y += sin(UV.x * 19.0 + phase * 2.0) * 0.015;
	COLOR *= texture(TEXTURE, uv);
}
