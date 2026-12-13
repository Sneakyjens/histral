shader_type spatial;
render_mode unshaded, cull_disabled, blend_add;

void fragment() {
	float y = 1.0 - UV.y;
	float x = UV.x * 2.0 - 1.0;
	float t = TIME * 4.5;
	float u = x + y * (0.18*sin(t - 5.0*y) + 0.08*cos(8.0*y - 1.7*t));
	float h = (1.0 - u*u) * (0.56 + 0.18*sin(16.0*u + t) + 0.12*cos(25.0*u - t*1.3));
	float hot = smoothstep(0.0, 0.44, h - y);
	ALBEDO = mix(vec3(1.6,0.12,0.012), vec3(3.0,1.54,0.23), hot);
	ALPHA = smoothstep(-0.12,0.08,h-y) * smoothstep(0.0,0.12,y) * (1.0-smoothstep(0.8,1.0,abs(x)));
}
