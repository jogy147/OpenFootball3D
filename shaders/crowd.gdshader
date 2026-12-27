shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// One mesh per fan, thousands of fans in one draw call. Sitting, jumping up with raised
// arms and holding choreo cards all happen here, so the CPU does nothing per fan.
// UV.x = body part: 0 body, 1 head, 2 arm, 3 card. INSTANCE_CUSTOM = (u, v, phase, home).

uniform float cheer_home = 0.0;
uniform float cheer_away = 0.0;
uniform float choreo = 0.0;
uniform vec2 card_size = vec2(0.9, 1.0);
uniform sampler2D choreo_tex : source_color, filter_nearest, repeat_disable;
varying vec3 tint;

void vertex() {
	float phase = INSTANCE_CUSTOM.z;
	float mood = mix(cheer_away, cheer_home, INSTANCE_CUSTOM.w);
	float joy = smoothstep(phase * 0.55, phase * 0.55 + 0.22, mood);
	float card = smoothstep(INSTANCE_CUSTOM.x * 0.65, INSTANCE_CUSTOM.x * 0.65 + 0.3, choreo);
	float stand = max(joy, card);
	float hop = joy * abs(sin(TIME * (4.5 + phase * 2.5) + phase * 31.0)) * 0.24;
	float lift = stand * 0.42 + hop;
	int part = int(UV.x + 0.5);
	vec3 p = VERTEX;
	vec3 shirt = COLOR.rgb;
	vec3 skin = mix(vec3(0.72, 0.42, 0.27), vec3(0.20, 0.09, 0.05), step(0.78, fract(phase * 7.31)));
	tint = shirt;
	if (part == 0) {
		p.y += p.y > 0.05 ? lift : 0.0;
		p.x += p.y > 0.05 ? sin(TIME * 1.3 + phase * 40.0) * 0.02 : 0.0;
		tint *= mix(0.55, 1.0, clamp(VERTEX.y * 1.6, 0.0, 1.0));
	} else if (part == 1) {
		p.y += lift;
		p.x += sin(TIME * 1.3 + phase * 40.0) * 0.03;
		tint = VERTEX.y > 0.86 ? skin * 0.35 : skin;
	} else if (part == 2) {
		float side = sign(VERTEX.x);
		vec2 pivot = vec2(side * 0.23, 0.56);
		float wave = sin(TIME * (6.0 + phase * 2.0) + phase * 50.0) * 0.28 * joy;
		float angle = side * (stand * 2.75 + wave);
		vec2 d = p.xy - pivot;
		p.xy = pivot + vec2(d.x * cos(angle) - d.y * sin(angle), d.x * sin(angle) + d.y * cos(angle));
		p.y += lift;
		tint = UV.y > 0.5 ? skin : shirt * 0.85;
	} else {
		p = card < 0.02 ? vec3(0.0) : vec3(VERTEX.x * card_size.x, 1.0 + lift * 0.6 + (VERTEX.y - 0.5) * card_size.y * card, 0.12);
		vec4 c = textureLod(choreo_tex, INSTANCE_CUSTOM.xy, 0.0);
		tint = c.rgb * (0.90 + 0.10 * fract(phase * 13.7));
	}
	VERTEX = p;
}

void fragment() {
	ALBEDO = tint * 0.92;
}
