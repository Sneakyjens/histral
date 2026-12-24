shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap, specular_disabled;

// Ein Büschel je Instanz. Höhe, Dichte, Farbe und Wind entstehen hier aus dem Ort.
uniform sampler2D heights : filter_linear, repeat_disable;  // Bodenhöhe, 2-m-Raster
uniform sampler2D clearing : filter_linear, repeat_disable;  // 0 = Weg oder Haus, 1 = Wiese
uniform sampler2D roads : filter_linear, repeat_disable, hint_default_white;  // Weg nach Stonefold und Hof
uniform vec2 roads_at;
uniform float roads_span = 72.0;
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;  // wie im Boden
uniform float height_span = 256.0;
uniform float clearing_span = 40.0;
uniform float reach = 44.0;
uniform vec3 treads[6];
varying vec3 tint;
varying float tip;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ground(vec2 p) {
	return textureLod(heights, (p + 1.0) / height_span + 0.5, 0.0).r;
}

void vertex() {
	vec2 root = MODEL_MATRIX[3].xz;
	vec3 local = VERTEX - MODEL_MATRIX[3].xyz;
	float a = hash(root * 7.13);
	float b = hash(root * 3.71 + 19.0);
	float turn = a * 6.2832;
	mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	tip = UV.y;

	// Dichte: nach Entfernung, Weg und Steilheit
	float far = distance(root, CAMERA_POSITION_WORLD.xz);
	float share = mix(1.0, 0.36, smoothstep(6.0, 17.0, far)) * mix(1.0, 0.45, smoothstep(18.0, 34.0, far));
	vec2 p = root + spin * local.xz;
	float here = ground(root);
	vec2 rise = vec2(ground(root + vec2(1.0, 0.0)) - here, ground(root + vec2(0.0, 1.0)) - here);
	float steep = 1.0 - 1.0 / sqrt(1.0 + dot(rise, rise));
	float open = textureLod(clearing, root / clearing_span + 0.5, 0.0).r;
	open = min(open, textureLod(roads, (root - roads_at) / roads_span, 0.0).r);
	float patches_raw = textureLod(grass, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * root * 0.048, 3.0).g;
	float lush = smoothstep(0.05, 0.24, patches_raw + 0.035);
	float grow = clamp((share - INSTANCE_CUSTOM.x) * 9.0, 0.0, 1.0);
	grow *= smoothstep(0.05 + b * 0.35, 0.5 + b * 0.35, open);
	grow *= 1.0 - smoothstep(0.035, 0.11, steep + (b - 0.5) * 0.05);
	grow *= 1.0 - smoothstep(reach - 12.0, reach - 2.0, far);

	// Kurz am Weg, höher auf der freien Wiese, in weichen Inseln
	float isle = 0.5 + 0.5 * sin(root.x * 0.42 + sin(root.y * 0.31) * 1.9) * cos(root.y * 0.37 + root.x * 0.11);
	float wild = smoothstep(9.0, 24.0, length(root));
	float tall = mix(0.13, 0.23, isle) * mix(1.0, 1.45, wild) * mix(0.5, 1.28, a) * mix(0.55, 1.0, open);
	tall *= grow;

	// Böen laufen über die Wiese, einzelne Halme zittern
	float gust = sin(dot(root, vec2(0.23, 0.16)) - TIME * 1.15 + sin(root.y * 0.21) * 1.3);
	gust = 0.35 + 0.65 * gust * gust * gust;
	float sway = gust * 0.34 + sin(TIME * 3.1 + a * 40.0) * 0.07;
	vec2 bend = vec2(0.82, 0.57) * sway * tip * tip * tall;

	float press = 0.0;
	for (int i = 0; i < 6; i++) {
		vec2 away = p - treads[i].xz;
		float near = (1.0 - smoothstep(0.14, 0.5, length(away))) * (1.0 - smoothstep(0.1, 0.45, abs(treads[i].y - here)));
		bend += normalize(away + vec2(0.001)) * 0.15 * near * tip;
		press = max(press, near);
	}
	float width = UV.x * mix(0.0095, 0.034, smoothstep(5.0, 34.0, far)) * step(0.001, grow);
	vec2 side = spin * NORMAL.xz;
	p = mix(root, p, step(0.001, grow)) + spin * CUSTOM0.xy * tall + bend + side * width;
	VERTEX = vec3(p.x, ground(p) - 0.012 + local.y * tall * (1.0 - 0.72 * press), p.y);

	vec3 sod = mix(vec3(0.045, 0.089, 0.024), vec3(0.146, 0.198, 0.054), lush);
	tint = sod * 1.42 * mix(0.86, 1.14, b) * mix(vec3(1.0), vec3(1.24, 1.06, 0.72), step(0.86, a) * 0.75);
	NORMAL = normalize(vec3(-rise.x, 1.0, -rise.y));
}

void fragment() {
	ALBEDO = tint * mix(vec3(0.70), vec3(1.62, 1.55, 1.30), tip * tip * 0.75 + tip * 0.25);
	BACKLIGHT = tint * tip * 0.55;
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
