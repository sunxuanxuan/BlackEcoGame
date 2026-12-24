shader_type canvas_item;
render_mode unshaded;

// The CPU clips the polygon against the rock face once per impact.
// All three treatments share the game's wavefront and acoustic range.
uniform vec2 front;
uniform vec2 strength;
uniform int style;
uniform float age;
varying vec2 point;

void vertex() {
	point = VERTEX;
}

float grain(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.11369, 0.13787));
	q += dot(q, q.yzx + 19.19);
	return fract((q.x + q.y) * q.z);
}

float cloud(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain(cell), grain(cell + vec2(1.0,0.0)), f.x),
		mix(grain(cell + vec2(0.0,1.0)), grain(cell + 1.0), f.x), f.y);
}

float band(float distance_from_front, float width) {
	float x = distance_from_front / width;
	return exp(-x*x);
}

void fragment() {
	float r = length(point);
	vec2 d = vec2(r) - front;
	float alpha;
	if (style == 0) {
		// Dust disturbed by the first pressure wave. Specks drift with
		// the air and persist briefly behind the continuous soft edge.
		vec2 air = point * (1.0 - age * 0.13) + vec2(age*3.0, -age*9.0);
		float haze = cloud(air*0.058) * 0.65 + cloud(air*0.16) * 0.35;
		float fleck = smoothstep(0.81,0.99,cloud(air*0.38));
		float edge = d.x + (haze-0.5) * 6.0;
		float veil = band(edge + 5.0, 12.0+age*14.0);
		alpha = strength.x * (band(edge,3.2+age*6.0) * (0.19+0.32*haze)
			+ veil * (0.19*haze + 0.75*fleck));
		alpha += strength.y * band(d.y,9.0) * (0.08+0.26*haze);
	} else if (style == 1) {
		// Two clean pulses with a broad trailing penumbra.
		alpha = strength.x * (0.61*band(d.x,1.9+age*3.0)+0.19*band(d.x+3.0,8.0))
			+ strength.y * (0.33*band(d.y,2.8+age*3.5)+0.15*band(d.y+3.0,9.0));
	} else {
		// Rubbed charcoal. Low pressure drags along the arc while the tooth
		// catches only parts of the stroke. A quiet continuous core survives
		// the dry breaks so the wavefront still reads at a glance.
		float drag = cloud(point*0.072);
		float tooth = grain(floor(point*0.64));
		float angle = atan(point.y,point.x);
		float arc = angle*max(r,18.0);
		float fibre = cloud(vec2(arc*0.095,r*0.58));
		float edge = d.x+(drag-0.5)*8.0+(fibre-0.5)*2.4;
		float pressure = drag*0.48+fibre*0.38+tooth*0.14;
		float ink = smoothstep(0.27,0.78,pressure);
		float core = (2.0+age*3.0)*(0.82+0.36*drag);
		float trail = 6.2+age*2.0;
		alpha = strength.x * (band(edge,core)*(0.20+0.73*ink)
			+ band(edge+3.8,trail)*0.29*ink);
		alpha += strength.y * band(d.y+2.0*tooth,trail*0.76)*0.25*(0.18+0.82*ink);
	}
	COLOR = vec4(1.0,1.0,1.0,alpha);
}
