shader_type spatial;
render_mode cull_disabled;
// Vertex colour gives the tone, the photograph gives the surface.

uniform sampler2D farbe : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D struktur : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 mittel = vec3(0.2);
uniform float anteil = 0.9;
uniform float tiefe = 1.0;
uniform float rauheit = 0.9;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	COLOR.rgb = mix(vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))), COLOR.rgb, 0.86) * 0.82; // Paint out of doors is never that pure
}

void fragment() {
	vec3 photo = texture(farbe, UV).rgb / mittel;
	// A second, much larger layer hides the repetition.
	float large = texture(farbe, UV * 0.137 + 0.31).g / mittel.g;
	ALBEDO = COLOR.rgb * mix(vec3(1.0), clamp(photo, 0.0, 3.0), anteil) * mix(1.0, clamp(large, 0.4, 1.8), 0.28);
	NORMAL_MAP = texture(struktur, UV).rgb;
	NORMAL_MAP_DEPTH = tiefe;
	ROUGHNESS = rauheit;
	SPECULAR = 0.25;
}
