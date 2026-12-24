shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D loam : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D stones : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_bump : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roads : filter_linear, repeat_disable, hint_default_white;  // 0 = Weg nach Stonefold
uniform vec2 roads_at;
uniform float roads_span = 72.0;
varying vec3 world;
varying float incline;

void vertex(){
	world = VERTEX;
	incline = 1.0 - NORMAL.y;
}

void fragment(){
	vec2 p = world.xz;
	vec2 alt = mat2(vec2(.8,.6),vec2(-.6,.8)) * p;
	vec3 meadow = texture(grass, p * .196).rgb;
	vec3 fine = texture(loam, alt * .31).rgb;
	vec3 road = texture(stones,p * .325).rgb;
	float grain = dot(fine,vec3(.30,.58,.12));
	float lane = 1.0 - texture(roads,(p-roads_at)/roads_span).r;
	float path = smoothstep(.08,.88,max(UV.x,lane) + (grain-.088)*1.6);
	float patches = smoothstep(.05,.24,texture(grass,alt * .048).g + grain*.4);
	vec3 sod = mix(vec3(.045,.089,.024),vec3(.146,.198,.054),patches);
	sod *= .62 + clamp(meadow.g*3.1 + grain*1.25,0.,1.38);
	vec3 soil = vec3(.255,.175,.094) * (.56 + min(1.05,grain*5.0));
	float paving = path * smoothstep(.09,.43,texture(grass,alt*.12).r + grain) * (1.-smoothstep(4.,12.,length(p)));
	vec3 trail = mix(soil,road*vec3(1.07,.97,.86),paving);
	vec3 rock_face = texture(rock, (p+world.y*.31)*.15).rgb;
	vec3 alpine = mix(sod,rock_face * 1.3,smoothstep(.04,.21,incline+grain*.08));
	vec3 fractured = mix(soil*.59,rock_face*.82,smoothstep(.01,.24,incline+grain*.51));
	alpine = mix(alpine,fractured,smoothstep(.16,.88,UV.y + (grain-.1)*.52));
	float snow = smoothstep(35.,53.,world.y + grain*19.0 - 20.0*incline);
	ALBEDO = mix(mix(alpine,vec3(.74,.82,.95),snow),trail,path);
	vec2 bump = mix(texture(ground_bump,alt*.31).rg,texture(road_bump,p*.325).rg,paving) * 2.0 - 1.0;
	vec3 tangent = (VIEW_MATRIX * vec4(bump.x,0.,-bump.y,0.)).xyz;
	NORMAL = normalize(NORMAL+tangent*.36);
	ROUGHNESS = .89;
}
