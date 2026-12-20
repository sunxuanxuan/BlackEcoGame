// Film grain and long wet mineral stains are fixed to the mine, not the camera.
varying vec2 rock_uv;
float soot(vec2 p) {
    vec3 v = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
    v += dot(v, v.yzx + 33.33);
    return fract((v.x + v.y) * v.z);
}
float wash(vec2 p) {
    vec2 i = floor(p);
    vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
    return mix(mix(soot(i),soot(i+vec2(1,0)),f.x),
               mix(soot(i+vec2(0,1)),soot(i+vec2(1)),f.x),f.y);
}
float charcoal(vec2 p) {
    float cloud = wash(p / 67.0);
    vec2 streaks = vec2(p.x + 7.0 * cloud, p.y);
    float veins = wash(streaks / vec2(5.0,92.0));
    float rough = wash(p / 8.0);
    float grain = soot(floor(p * 0.67));
    return 1.0 + 0.14*(cloud-0.5) + 0.09*(rough-0.5) + 0.10*(grain-0.5)
        - smoothstep(0.56,0.87,veins) * (0.06+0.15*rough) * smoothstep(0.27,0.67,cloud);
}

// Slanted strata. Interpolate on triangles so the edge of each break is
// angular, while the charcoal grain stays anchored in mine coordinates.
float fracture(vec2 p) {
    vec2 a = floor(p);
    vec2 f = fract(p);
    float side = f.x > f.y ? soot(a+vec2(1,0)) : soot(a+vec2(0,1));
    return (1.0-max(f.x,f.y))*soot(a) + abs(f.x-f.y)*side + min(f.x,f.y)*soot(a+1.0);
}

float shale(vec2 p) {
    vec2 layers = vec2(p.x - 0.38*p.y, p.y + 0.48*p.x);
    float block = fracture(layers/vec2(145.0,78.0));
    float ledge = fracture(layers/vec2(86.0,22.0)+block*2.7);
    float edge = block + 0.16*(ledge-0.5) + 0.025*(soot(floor(p))-0.5);
    float face = smoothstep(0.43,0.47,edge) + smoothstep(0.64,0.67,edge);
    float cut = smoothstep(0.45,0.48,edge) * (1.0-smoothstep(0.48,0.57,edge));
    return 0.84 + 0.12*face + 0.13*cut + 0.15*(ledge-0.5);
}
