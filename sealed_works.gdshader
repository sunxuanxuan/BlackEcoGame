shader_type canvas_item;
#include "res://sealed_light.gdshaderinc"
varying vec2 point;
void vertex() {
    point = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
    COLOR.a *= max(carried_light(point),firelight(point));
}
