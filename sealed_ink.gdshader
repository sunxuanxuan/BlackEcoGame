shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
#include "res://sealed_light.gdshaderinc"
uniform vec2 landmarks[3];
uniform float gate_echo = 0.0;

void vertex() {
    rock_uv = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

void fragment() {
    vec2 p = rock_uv;
    float local = carried_light(p);
    float room = firelight(p);
    if (gate_echo>0.0 && p.y<=landmarks[0].y && COLOR.r<=COLOR.b+0.5) {
        vec2 edge = (p-landmarks[0]+vec2(0.0,393.0))/vec2(610.0,535.0);
        local = max(local,gate_echo*(1.0-smoothstep(0.73,1.12,length(edge))));
    }
    if (max(local,room)<0.002 || p.y>2010.0) discard;
    float dust = soot(floor(p*0.64));
    float stain = wash(p/vec2(19.0,113.0));
    float grit = wash(p/6.0);
    float luma = COLOR.r;
    // The red base is the cave behind the architecture. The shafts of light
    // and the chipped faces share world coordinates as the camera moves.
    if (COLOR.r > COLOR.b+0.5) {
        // Before ignition, the standard occluded torch supplies the entire cave.
        COLOR.a *= room * (1.0-local*0.83);
        luma = 0.006;
        for(int i=0;i<3;i++) {
            vec2 d = p-landmarks[i];
            float ray = d.x - 0.39*d.y;
            float width = max(40.0,310.0 + d.y*0.12);
            float fog = 1.0-smoothstep(0.12,1.0,length((d+vec2(45.0,351.0))/vec2(886.0,758.0)));
            float light = (1.0-smoothstep(0.0,width,abs(ray)))*0.14;
            float veil = wash(vec2(ray*0.026,d.y*0.0006));
            float halo = 1.0-smoothstep(0.0,500.0,abs(d.y+365.0));
            luma += fog*(0.17 + 0.14*halo + light*(0.33+veil));
        }
        luma *= shale(p)*charcoal(p)*(0.76+0.25*wash(p/119.0));
        float vertical = 1.0-smoothstep(800.0,1010.0,p.y);
        float under = smoothstep(1080.0,1370.0,p.y)*(1.0-smoothstep(1680.0,1930.0,p.y));
        luma *= max(vertical,under);
        float shaft = smoothstep(3200.0,3980.0,p.x)*(1.0-smoothstep(4750.0,5180.0,p.x));
        float deep = smoothstep(6100.0,7000.0,p.x)*(1.0-smoothstep(7460.0,7820.0,p.x));
        float haze = 0.035+0.095*wash(p/vec2(85.0,340.0));
        luma += haze*shale(p)*(shaft+deep*1.55+under*0.6);
        luma += 0.12*(1.0-smoothstep(0.0,520.0,abs(p.y-166.0)))*smoothstep(1750.0,2500.0,p.x)*(1.0-smoothstep(3900.0,5000.0,p.x));
    } else {
        COLOR.a *= mix(0.72*local,1.0-0.42*local,room);
        if (COLOR.g > COLOR.b+0.5) {
            COLOR.a *= 1.0-smoothstep(635.0,1010.0,p.y+55.0*(stain-0.5));
            // The far colonnade recedes under the hand torch instead of
            // competing with the rigging drawn in front of it.
            float depth = local*(1.0-room);
            COLOR.a *= 1.0-0.18*depth;
        }
        float chip = smoothstep(0.61,0.84,0.6*stain+grit*0.4);
        float weather = wash(p/vec2(44.0,76.0));
        float worn = smoothstep(0.52,0.8,0.58*weather+0.42*grit);
        float hand = local*(1.0-room)*(1.0-clamp(gate_echo,0.0,1.0));
        float fibre = 1.0+(charcoal(p)-1.0)*(1.0-0.38*hand);
        luma *= (1.13-0.39*chip-0.18*stain)*fibre*(1.0-0.34*worn*(1.0-0.26*hand));
        float under_well = 1.0-smoothstep(345.0,410.0,abs(p.x-landmarks[1].x));
        luma *= 1.0-under_well*smoothstep(1120.0,1490.0,p.y);
    }
    float hand_level = local*(1.0-room)*(COLOR.g<=COLOR.b+0.5 ? 1.0 : 0.0);
    luma *= (0.80+0.37*dust)*(1.0+local*0.72-0.12*hand_level);
    COLOR = vec4(vec3(luma),COLOR.a);
}
