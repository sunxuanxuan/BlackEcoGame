// torch.xy is the hand flame in world space. ignition is negative until
// the returning cage trips the striker. The oil cups use this same clock.
uniform vec3 hand_light = vec3(0.0);
uniform float ignition = -1.0;
uniform vec2 spark;
uniform float speed;

float carried_light(vec2 p) {
    float strength = hand_light.z * (1.0-smoothstep(106.0,226.0,distance(p,hand_light.xy)));
    // The cap is opaque even when the torch is directly against a lip.
    if (p.x>2320.0 && p.x<3020.0) {
        if (hand_light.y < 1000.0 && p.y > 1000.0) strength = 0.0;
        if (hand_light.y > 1088.0 && p.y < 1088.0) strength = 0.0;
    }
    return strength;
}

float firelight(vec2 p) {
    if (ignition<0.0) return 0.0;
    float age = ignition - distance(p,spark)/max(speed,1.0);
    return smoothstep(-0.09,0.67,age);
}
