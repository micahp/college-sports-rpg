shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
void vertex(){
	float upper = smoothstep(0.45,1.65,VERTEX.y);
	float t = TIME*(1.8+INSTANCE_CUSTOM.y)+INSTANCE_CUSTOM.x*6.283;
	VERTEX.z += upper*0.045*sin(t);
	VERTEX.x += upper*0.038*sin(t*0.7);
	COLOR.rgb *= 0.81+INSTANCE_CUSTOM.z*0.25;
}
void fragment(){
	ALBEDO=COLOR.rgb;
}
