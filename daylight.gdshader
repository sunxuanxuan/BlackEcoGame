shader_type canvas_item;
uniform vec2 origin;
uniform float exposure;
void fragment() {
    vec2 delta = (SCREEN_UV-origin)*vec2(1.77778,1.0);
    float dist = length(delta);
    float soft = exp(-dist/(0.045 + 0.61*exposure*exposure));
    float veil = smoothstep(0.28,1.,exposure);
    COLOR = vec4(vec3(1.),mix(soft * smoothstep(0.,0.65,exposure),1.,veil));
}
