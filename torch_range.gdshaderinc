// Direct and reflected light carry terrain detail. The separate haze does not.
uniform vec2 sway;
uniform float gust;
uniform float radius = 188.0;

float detail_distance(vec2 p) {
    vec2 wind = sway * 0.26 * smoothstep(125.0, 245.0, length(p));
    return length(p - wind) / (1.0 - 0.42 * gust);
}

float visibility(float d) {
    return 1.0 - smoothstep(radius - 114.0, radius + 33.0, d);
}
