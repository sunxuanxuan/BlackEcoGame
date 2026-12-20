shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
uniform vec2 torch;
uniform vec2 hearth;
uniform float flame;
uniform float coals;
// xy = position, z = power, w = reach. Unused slots stay at zero power.
uniform vec4 hall_lights[12];
void vertex(){
    rock_uv = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}
float hall_light(){
    float total = 0.0;
    for (int i = 0; i < 12; i++) {
        vec4 l = hall_lights[i];
        total = max(total, l.z * (1.0-smoothstep(0.0, l.w, distance(rock_uv, l.xy))));
    }
    return total;
}
float hall_lit(float side){
    float total = 0.0;
    for (int i = 0; i < 12; i++) {
        vec4 l = hall_lights[i];
        float c = l.z * (1.0-smoothstep(0.0, l.w, distance(rock_uv, l.xy)));
        c *= smoothstep(0.0, 52.0, (rock_uv.y-l.y)*side);
        total = max(total, c);
    }
    return total;
}
void fragment(){
    float a = flame * (1.0-smoothstep(110.0,220.0,distance(rock_uv,torch)));
    float b = coals * (1.0-smoothstep(35.0,230.0,distance(rock_uv,hearth)));
    float h = hall_light();
    // Rim paint uses red/blue as an upward/downward normal tag.
    float side = sign(COLOR.r - COLOR.b);
    if (side != 0.0) {
        a *= smoothstep(0.0, 48.0, (rock_uv.y-torch.y)*side);
        b *= smoothstep(0.0, 36.0, (rock_uv.y-hearth.y)*side);
        h = hall_lit(side);
        COLOR.rgb = vec3(COLOR.g);
    }
    float fleck = 0.35 + 0.88 * soot(floor(rock_uv*0.6));
    COLOR.rgb *= max(max(a,b), h) * fleck;
}
