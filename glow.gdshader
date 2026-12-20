shader_type canvas_item;
#include "res://charcoal.gdshaderinc"
varying vec2 offset;
#include "res://torch_range.gdshaderinc"
uniform vec2 edges[16];
uniform int edge_count;


void vertex() {
    offset = VERTEX;
    rock_uv = (MODEL_MATRIX * vec4(VERTEX,0.0,1.0)).xy;
}

void fragment() {
    float d = detail_distance(offset);
    float light = 0.48 * exp(-d/182.0)
                + 0.20 * exp(-d/55.0) + 0.12 * exp(-d/18.0);
    // Fade direct light into the indirect layer along each shadow ray.
    float alpha = visibility(d);
    for (int i = 0; i < edge_count; i++) {
        vec2 axis = edges[i] / max(length(edges[i]), 0.001);
        vec2 delta = offset - edges[i];
        float depth = dot(delta, axis);
        float width = clamp(0.55 * depth, 0.5, 92.0);
        float lateral = abs(dot(delta, vec2(-axis.y, axis.x)));
        if (depth > 0.0) {
            alpha *= smoothstep(0.0, width, lateral);
        }
    }
    COLOR = vec4(COLOR.a * vec3(light * charcoal(rock_uv) * shale(rock_uv) * (1.0 - 0.52 * gust)), alpha);
}
