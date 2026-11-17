shader_type canvas_item;
uniform bool cliff_face = false;
void fragment() {
    vec4 earth = COLOR;
    if (cliff_face) {
        earth.a *= smoothstep(0.51, 0.61, UV.x);
    } else {
        earth.a *= 1.0 - smoothstep(0.60, 0.77, UV.y);
    }
    COLOR = earth;
}
