shader_type canvas_item;
render_mode blend_add;
#include "res://charcoal.gdshaderinc"
varying vec2 offset;
uniform vec2 sway;
uniform float gust;

void vertex() {
    offset = VERTEX;
    rock_uv = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

void fragment() {
    // A diffuse veil above the scenery, below actors and echoes.
    float d = length(offset - sway * smoothstep(100.0, 365.0, length(offset)));
    d /= 1.0 - 0.44 * gust;
    float haze = 0.105 * (1.0 - smoothstep(45.0, 378.0, d))
        * (1.0 - 0.85*smoothstep(55.0,192.0,offset.y)) * charcoal(rock_uv);
    COLOR = vec4(COLOR.a * vec3(haze * (1.0 - 0.65 * gust)), 1.0);
}
