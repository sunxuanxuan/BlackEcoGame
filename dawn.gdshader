shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
uniform float elapsed;
float ridge(float x, float seed){
    return wash(vec2(x*6.,seed))*.085+wash(vec2(x*20.,seed))*.025
        +wash(vec2(x*63.,seed))*.011+wash(vec2(x*191.,seed))*.005;
}
void fragment(){
    vec2 p = UV;
    vec2 sky = p*vec2(1.77778,1.);
    float d = distance(sky,vec2(0.63,0.321));
    float mist = wash(vec2(p.x*5.+elapsed*0.012,p.y*32.))-.5;
    float light = .68+.23*smoothstep(.0,.63,p.y)+.18*exp(-d*3.)+.031*mist;
    light = mix(light,1.,1.-smoothstep(.055,.057,d));
    for(int i=0;i<4;i++){
        float f = float(i);
        float v = p.x-(.43+.14*sin(f*4.));
        float edge = .565+.119*f-abs(v)*(.26+.082*f)+ridge(p.x,f*13.3+1.4);
        float depth = p.y-edge;
        float tone = .77-.143*f+.14*smoothstep(0.,.18,depth+mist*.048)+.028*mist;
        light = mix(light,tone,smoothstep(-.002,.002,depth));
    }
    light += .11*exp(-length((sky-vec2(.62,.635))*vec2(3.6,8.)));
    light += (soot(floor(p*vec2(1920.,1080.)))-.5)*.036;
    COLOR = vec4(vec3(light),1.);
}
