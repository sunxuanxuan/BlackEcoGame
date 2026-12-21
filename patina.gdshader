shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
instance uniform vec2 mural_center = vec2(0.0);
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
    float light = max(max(a,b), h);
    // Broad limewash stains leave the painted profiles readable at window scale.
    if (mural_center.x > 0.0) {
        vec2 offset = rock_uv - mural_center;
        float rim = smoothstep(0.62, 1.0, length(offset / vec2(428.0, 246.0)));
        float lime = wash(rock_uv / 38.0) * 0.54 + wash(rock_uv / 11.0) * 0.31 + fleck * 0.15;
        float flaking = smoothstep(0.37, 0.46, rim * 0.43 + 0.55 - lime);
        COLOR.a *= 1.0 - 0.89 * flaking;
        // Dust adheres to the wall across both pigment and plaster. Let the
        // exchange read through thinner deposits around the hands and flame.
        float cloud = wash(rock_uv / vec2(76.0, 54.0));
        float deposit = smoothstep(0.24, 0.78, cloud * 0.55 + lime * 0.45);
        float dust = 0.29 + 0.36 * deposit + 0.08 * rim
                   - 0.13 * (1.0 - smoothstep(52.0, 150.0, length(offset)));
        COLOR.rgb = mix(COLOR.rgb, vec3(0.29 + 0.09 * lime), dust);
        fleck = (0.58 + 0.31 * fleck + 0.22 * lime) * charcoal(rock_uv);
        light = pow(light, 0.60) * (1.0 - 0.28 * rim);
    }
    COLOR.rgb *= light * fleck;
}
