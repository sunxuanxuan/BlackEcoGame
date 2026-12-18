shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
void vertex(){
    rock_uv = VERTEX;
}
void fragment(){
    float fiber = wash(rock_uv/vec2(2.2,48.0));
    COLOR.rgb *= charcoal(rock_uv) * (0.62+0.66*fiber);
}
