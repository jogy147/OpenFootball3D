shader_type spatial;
// Boxes become houses: rows of windows, a ground floor, a ledge; some rooms are lit at night.

uniform sampler2D putz : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 mittel = vec3(0.2);
uniform float nacht = 0.0;
uniform vec3 himmel : source_color = vec3(0.6, 0.7, 0.85);

varying vec3 ort;
varying vec3 masse;
varying flat vec3 seite;
varying flat float zufall;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	masse = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	ort = (VERTEX + 0.5) * masse;
	seite = NORMAL;
	zufall = hash(MODEL_MATRIX[3].xz);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
}

void fragment() {
	vec2 at = abs(seite.x) > 0.5 ? vec2(ort.z, ort.y) : vec2(ort.x, ort.y);
	float width = abs(seite.x) > 0.5 ? masse.z : masse.x;
	bool tower = masse.y > 20.0;
	vec3 wall = COLOR.rgb * mix(vec3(1.0), clamp(texture(putz, at * 0.16 + zufall).rgb / mittel, 0.4, 1.8), 0.55);
	vec3 result = wall;
	float shine = 0.0;
	vec3 light = vec3(0.0);
	if (abs(seite.y) < 0.5) {
		float storey = tower ? 3.4 : 2.9;
		float step_x = tower ? 2.1 : width / max(floor(width / 2.7), 1.0);
		vec2 cell = vec2(at.x / step_x, (at.y - 0.8) / storey);
		vec2 number = floor(cell);
		vec2 inside = fract(cell);
		// Edges of the windows get soft far away instead of flickering.
		vec2 blur = clamp(fwidth(cell) * 1.2, 0.004, 0.5);
		vec2 half_size = tower ? vec2(0.43, 0.36) : vec2(0.23, 0.27);
		vec2 d = abs(inside - vec2(0.5, 0.52)) - half_size;
		float window = (1.0 - smoothstep(-blur.x, blur.x, d.x)) * (1.0 - smoothstep(-blur.y, blur.y, d.y));
		vec2 f = abs(inside - vec2(0.5, 0.52)) - half_size - vec2(0.045, 0.04);
		float frame = (1.0 - smoothstep(-blur.x, blur.x, f.x)) * (1.0 - smoothstep(-blur.y, blur.y, f.y));
		float fits = step(0.0, number.y) * step(at.y, masse.y - 0.9);
		window *= fits;
		frame *= fits;
		float who = hash(number + zufall * 91.0);
		vec3 glass = mix(vec3(0.03, 0.045, 0.06), himmel * 0.55, 0.25 + 0.45 * who);
		result = mix(result, tower ? wall * 0.55 : vec3(0.72, 0.71, 0.68), frame);
		result = mix(result, glass, window);
		shine = window;
		light = vec3(1.0, 0.72, 0.36) * window * step(0.52, who) * nacht * (0.5 + who);
		result *= mix(0.72, 1.0, smoothstep(0.0, 1.6, at.y)); // Dirt and shade at the foot
		result = mix(result, wall * 0.6, step(masse.y - 0.45, at.y) * (tower ? 1.0 : 0.6));
	}
	ALBEDO = result;
	EMISSION = light;
	ROUGHNESS = mix(0.95, 0.15, shine);
	SPECULAR = mix(0.2, 0.6, shine);
}
