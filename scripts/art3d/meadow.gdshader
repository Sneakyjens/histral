shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;

varying float tip;

void vertex() {
	vec3 pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wind = sin(pos.x * 0.95 + pos.z * 1.15 + TIME * 1.9);
	tip = clamp(VERTEX.y * 5.0, 0.0, 1.0);
	VERTEX.x += (wind * 0.04 + sin(pos.z * 4.0 + TIME * 3.0) * 0.012) * tip;
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = paint * mix(0.45, 1.36, tip);
	ROUGHNESS = 1.0;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}
