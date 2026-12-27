shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Rain or snow: every quad falls through a box and starts again at the top.
uniform float fall_speed = 17.0;
uniform float sway = 0.0;
uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float base = origin.y - NODE_POSITION_WORLD.y;
	float y = mod(base - TIME * fall_speed * (0.8 + seed * 0.4), 14.0);
	vec3 centre = vec3(origin.x + sin(TIME * (0.8 + seed) + seed * 6.28) * sway, NODE_POSITION_WORLD.y + y, origin.z);
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 world = centre + right * VERTEX.x + vec3(0.0, 1.0, 0.0) * VERTEX.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
