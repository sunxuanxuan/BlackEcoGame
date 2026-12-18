shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
uniform vec2 flame;
uniform vec2 center;
uniform float strength;
uniform float opening;
varying vec2 local;
void vertex(){
    local = VERTEX;
    rock_uv = (MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy;
}
void fragment(){
    vec2 p = rock_uv-center;
    float light = strength*(1.0-smoothstep(45.,275.,distance(rock_uv,flame)));
    float grain = wash(local/vec2(3.1,57.));
    float rough = wash(rock_uv/12.);
    float rim = length(vec2(p.x, min(p.y+133.,0.)*0.87));
    float mask = 1.-smoothstep(89.,146.,rim+30.*(rough-0.5)+13.*(grain-0.5));
    float value = COLOR.r*(0.56+0.74*grain)*light;
    // White underpainting is exposed only in the cracks and open doorway.
    if(COLOR.r>0.95){
        float core = length((p+vec2(0.,98.))/vec2(98.,157.));
        value = (0.25+0.43*opening)*(1.-smoothstep(0.14,1.32,core));
    }
    COLOR = vec4(vec3(value*charcoal(rock_uv)),COLOR.a*mask);
}
