shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
varying vec4 paper;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float y = mod(origin.y - TIME * (0.9 + seed * 0.7), 11.0);
	float spin = TIME * (2.0 + seed * 4.0) + seed * 6.28;
	vec3 p = vec3(VERTEX.x * cos(spin), VERTEX.y * cos(spin * 0.7), VERTEX.x * sin(spin) + VERTEX.y * sin(spin * 0.7));
	vec3 world = vec3(origin.x + sin(TIME + seed * 6.28) * 0.5, y, origin.z + cos(TIME * 0.8 + seed * 6.28) * 0.5) + p;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	paper = COLOR;
}

void fragment() { ALBEDO = paper.rgb; }
