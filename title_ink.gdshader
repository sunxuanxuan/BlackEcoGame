shader_type canvas_item;
#include "res://charcoal.gdshaderinc"

// A dry, uneven print. Keep the scratches in the lettering as it fades in.
void vertex() {
    rock_uv = VERTEX;
}

void fragment() {
    vec2 p = rock_uv;
    float fibers = wash(vec2(p.x*0.74, (p.y+0.19*p.x)*0.047));
    float chalk = soot(floor(p*0.63));
    float pits = smoothstep(0.68,0.92,0.56*fibers+0.44*chalk);
    COLOR.rgb *= 0.90 + 0.15*chalk - 0.58*pits - 0.14*wash(p/17.0);
}
