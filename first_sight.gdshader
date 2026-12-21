shader_type canvas_item;
#include "res://charcoal.gdshaderinc"

uniform vec2 origin;
uniform vec2 surface[73];
uniform vec3 torch;
uniform float drain;
uniform float clock;

void vertex(){
    rock_uv = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

void fragment(){
    vec2 p = rock_uv - origin;
    float column = clamp((rock_uv.x-surface[0].x)/(surface[72].x-surface[0].x)*72.0,0.0,72.0);
    int i = min(int(column),71);
    float level = mix(surface[i].y,surface[i+1].y,column-float(i));
    if (rock_uv.y > level) discard;

    float grit = soot(floor(rock_uv*0.64));
    float stain = wash(p/39.0)*0.48 + wash(p/10.0)*0.34 + grit*0.18;
    float rim = smoothstep(0.71,1.0,length((p-vec2(470.0,222.0))/vec2(482.0,225.0)));
    float salt = wash(p/vec2(8.0,94.0));
    float tide = p.y-146.0+6.0*wash(p/18.0)+3.0*sin(p.x*0.013);
    float erosion = rim*0.34 + smoothstep(321.0,430.0,p.y)*0.22;
    float intact = smoothstep(0.08,0.20,stain-erosion);
    float wear = smoothstep(0.64,0.89,0.62*salt+0.38*stain);
    float chalk = mix(COLOR.r,0.34,0.19+0.24*salt+0.28*wear);
    chalk *= charcoal(rock_uv)*(0.59+0.33*grit+0.33*stain);
    chalk += 0.14*(1.0-smoothstep(1.0,8.0,abs(tide))) + 0.09*smoothstep(0.71,0.91,salt);
    // Thin runnels catch the light below the old high-water mark.
    float bead = fract(clock*0.38 + wash(vec2(floor(p.x/26.0),1.0))*4.0);
    float runnel = smoothstep(0.78,0.96,wash(vec2(p.x*0.27,0.1)));
    chalk += 0.25*runnel*smoothstep(0.0,18.0,tide)*(1.0-smoothstep(0.0,48.0,abs(tide-bead*300.0)));

    // A faint reflection rides the receding water. Only the carried torch
    // brings back the pigment once the flood has gone.
    float reflection = (0.15+0.29*sin(drain*3.14159))*(1.0-drain*drain);
    float light = 0.92*torch.z*(1.0-smoothstep(125.0,580.0,length((rock_uv-torch.xy)*vec2(0.92,1.18))));
    COLOR.rgb = vec3(chalk*max(light,reflection));
    COLOR.a *= intact;
}
