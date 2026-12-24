shader_type spatial;
render_mode cull_disabled;

// Print on the two faces of the chest, following the jersey as it bends.
void fragment() {
	vec2 p = vec2(abs(UV.x),UV.y-1.292);
	float shaft = max(abs(p.x-.051)-.021,abs(p.y)-.108);
	float cap = max(abs(p.x-.041)-.031,abs(p.y-.09)-.018);
	float d = min(shaft,cap);
	vec3 fabric = mix(vec3(1.,.93,.76),COLOR.rgb,smoothstep(.005,.009,d));
	ALBEDO = mix(vec3(.008,.018,.065),fabric,smoothstep(-.002,.002,d));
	ROUGHNESS = .86;
}
