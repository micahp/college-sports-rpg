shader_type spatial;
varying vec3 local;
void vertex() {
	local = normalize(VERTEX);
}
void fragment() {
	vec3 p = normalize(local);
	float seam = min(abs(p.x), abs(p.y));
	seam = min(seam, abs(abs(p.z) - .36 - .47 * p.x*p.x));
	float aa = clamp(fwidth(seam)*.5,.003,.09);
	float leather = smoothstep(.032-aa,.032+aa,seam);
	ALBEDO = mix(vec3(.016,.008,.005),vec3(.94,.15,.018),leather);
	ROUGHNESS = .84;
}
