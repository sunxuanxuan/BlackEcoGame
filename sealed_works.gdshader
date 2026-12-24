shader_type canvas_item;
#include "res://sealed_light.gdshaderinc"
varying vec2 point;
void vertex() {
    point = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment() {
    float carried = carried_light(point);
    float room = firelight(point);
    // Under the hand torch, keep load-bearing edges and primary strokes
    // firmer than the fine secondary rigging. The wide survey light already
    // has its own depth hierarchy, so leave that reveal unchanged.
    float torch = carried*(1.0-room);
    float pressure = smoothstep(0.08,0.78,COLOR.a);
    float ink_weight = mix(0.77,1.09,pressure);
    float weight = mix(1.0,ink_weight,COLOR.r*smoothstep(0.0,0.35,torch));
    COLOR.a *= max(carried,room)*weight;
}
