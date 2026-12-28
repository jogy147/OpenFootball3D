shader_type spatial;
uniform vec3 tief : source_color = vec3(0.06, 0.16, 0.20);
uniform vec3 himmel : source_color = vec3(0.6, 0.7, 0.85);
varying vec3 welt;

float wave(vec2 p) {
	return sin(p.x * 0.9 + TIME * 0.9) * 0.5 + sin(p.y * 1.3 - TIME * 0.7 + p.x * 0.4) * 0.5 + sin((p.x + p.y) * 2.3 + TIME * 1.6) * 0.25;
}

void vertex() {
	welt = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = welt.xz * 0.35;
	float e = 0.15;
	vec3 bend = normalize(vec3(wave(p) - wave(p + vec2(e, 0.0)), 5.0, wave(p) - wave(p + vec2(0.0, e))));
	NORMAL = normalize((VIEW_MATRIX * vec4(bend, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(tief, himmel * 0.75, clamp(0.10 + edge * 1.4, 0.0, 0.75)) * (0.92 + 0.10 * wave(welt.xz * 0.06));
	ROUGHNESS = 0.22;
	SPECULAR = 0.35;
}
