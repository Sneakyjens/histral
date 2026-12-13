shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

uniform vec3 treads[6];
varying float tip;

void vertex() {
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wind = sin(pos.x * 0.95 + pos.z * 1.15 + TIME * 1.9);
	tip = clamp(VERTEX.y * 5.0, 0.0, 1.0);
	VERTEX.x += (wind * 0.04 + sin(pos.z * 4.0 + TIME * 3.0) * 0.012) * tip;
	// Figuren drücken die Halme nach außen und nach unten
	vec3 push = vec3(0.0);
	for (int i = 0; i < 6; i++) {
		vec2 away = pos.xz - treads[i].xz;
		float near = (1.0 - smoothstep(0.12, 0.5, length(away))) * (1.0 - smoothstep(0.1, 0.45, abs(treads[i].y)));
		push += vec3(normalize(away + vec2(0.001)) * 0.16, -0.5 * pos.y).xzy * near;
	}
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push * tip;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = paint * mix(0.45, 1.36, tip);
	ROUGHNESS = 1.0;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
