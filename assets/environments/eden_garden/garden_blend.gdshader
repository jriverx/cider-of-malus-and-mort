shader_type canvas_item;
render_mode unshaded;
uniform sampler2D light_garden : source_color, filter_linear;
uniform sampler2D tainted_garden : source_color, filter_linear;
uniform sampler2D dark_garden : source_color, filter_linear;
uniform float tile_width = 2304.0;
uniform float image_top = -512.0;
uniform float image_height = 1536.0;
uniform vec2 first_transition = vec2(2700.0, 4300.0);
uniform vec2 second_transition = vec2(5600.0, 7300.0);
varying vec2 world_point;
void vertex() { world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	// Mirrored repeats share their edge texels. All three PNGs align in world space.
	float x = 1.0 - abs(mod(world_point.x / tile_width, 2.0) - 1.0);
	vec2 uv = vec2(x, clamp((world_point.y - image_top) / image_height, 0.0, 1.0));
	vec4 a = mix(texture(light_garden, uv), texture(tainted_garden, uv), smoothstep(first_transition.x, first_transition.y, world_point.x));
	COLOR = mix(a, texture(dark_garden, uv), smoothstep(second_transition.x, second_transition.y, world_point.x));
	float height = (world_point.y - image_top) / image_height;
	COLOR.rgb = mix(COLOR.rgb, vec3(0.20, 0.22, 0.21), smoothstep(0.97, 1.08, height));
	COLOR.rgb = mix(COLOR.rgb, vec3(0.34, 0.37, 0.38), 1.0 - smoothstep(-0.08, 0.02, height));
}
