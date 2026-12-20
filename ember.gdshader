shader_type canvas_item;
render_mode blend_add;
#include "res://charcoal.gdshaderinc"
void vertex(){
    rock_uv = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment(){
    vec2 v = (UV - 0.5) * 2.0;
    float r = length(v);
    float halo = (0.49*exp(-r*2.95)+0.34*exp(-r*12.0))*(1.0-smoothstep(0.51,1.0,r));
    COLOR = vec4(vec3(halo * charcoal(rock_uv) * shale(rock_uv)),COLOR.a);
}
