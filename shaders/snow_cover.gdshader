shader_type spatial;
render_mode diffuse_lambert, specular_disabled, shadows_disabled;
// Thin, patchy snow on the grass
varying vec2 at;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() { at = VERTEX.xz; }

void fragment() {
	ALBEDO = vec3(0.93, 0.95, 0.99);
	ALPHA = clamp(0.24 + 0.38 * noise(at * 0.55) + 0.14 * noise(at * 2.3), 0.0, 0.72);
}
