shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
uniform vec2 torch;
uniform vec2 hearth;
uniform float flame;
uniform float coals;
void vertex(){
    rock_uv = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
void fragment(){
    float a = flame * (1.0-smoothstep(110.0,220.0,distance(rock_uv,torch)));
    float b = coals * (1.0-smoothstep(35.0,230.0,distance(rock_uv,hearth)));
    // Rim paint uses red/blue as an upward/downward normal tag.
    float side = sign(COLOR.r - COLOR.b);
    if (side != 0.0) {
        a *= smoothstep(0.0, 48.0, (rock_uv.y-torch.y)*side);
        b *= smoothstep(0.0, 36.0, (rock_uv.y-hearth.y)*side);
        COLOR.rgb = vec3(COLOR.g);
    }
    float fleck = 0.35 + 0.88 * soot(floor(rock_uv*0.6));
    COLOR.rgb *= max(a,b) * fleck;
}
