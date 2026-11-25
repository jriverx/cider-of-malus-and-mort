shader_type canvas_item;
render_mode unshaded;
uniform sampler2D dark_garden : source_color, filter_linear;
uniform float image_top = -512.0;
uniform float image_height = 1536.0;
varying vec2 world_point;
void vertex() { world_point = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; }
void fragment() {
	// Repeat the original eye-flower background without changing its aspect ratio.
	vec2 dark_size = vec2(textureSize(dark_garden, 0));
	float dark_width = image_height * dark_size.x / dark_size.y;
	float dark_x = 1.0 - abs(mod(world_point.x / dark_width, 2.0) - 1.0);
	float y = clamp((world_point.y - image_top) / image_height, 0.0, 1.0);
	COLOR = texture(dark_garden, vec2(dark_x, y));
}
