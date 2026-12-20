shader_type canvas_item;
varying vec2 offset;
#include "res://torch_range.gdshaderinc"
void vertex() {
    offset = VERTEX;
}
void fragment() {
    float d = detail_distance(offset);
    // Low indirect light in empty space only. Keep the far field black.
    float fill = 0.17 * exp(-d/230.0) * visibility(d);
    COLOR = vec4(COLOR.a * vec3(fill * (1.0 - 0.55 * gust)), 1.0);
}
