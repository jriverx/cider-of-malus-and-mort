shader_type canvas_item;
uniform float bank_width = 1024.0;
uniform bool erode_left = false;
uniform bool erode_right = false;
varying vec2 bank_position;
void vertex() { bank_position = VERTEX; }
void fragment() {
    vec4 earth = COLOR;
    float strata = sin(bank_position.y * 0.071) + 0.5 * sin(bank_position.y * 0.19 + 0.7);
    float cut = (20.0 + strata * 9.0) * smoothstep(0.0, 32.0, bank_position.y);
    if (erode_left) earth.a *= smoothstep(cut - 1.0, cut + 1.0, bank_position.x);
    if (erode_right) earth.a *= smoothstep(cut - 1.0, cut + 1.0, bank_width - bank_position.x);
    COLOR = earth;
}
