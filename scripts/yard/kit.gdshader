shader_type spatial;
render_mode cull_disabled;
uniform int panel;
uniform vec4 base : source_color;
uniform bool away;
uniform int number;
float stroke(vec2 q, vec2 size){
	vec2 d=abs(q)-size;
	return 1.0-smoothstep(-0.048,0.048,max(d.x,d.y));
}
float digit(vec2 p,int d){
	if(d==1) return max(stroke(p,vec2(.23,1.46)),stroke(p-vec2(-.2,1.23),vec2(.37,.23)));
	float a=stroke(vec2(p.x,abs(p.y)-1.25),vec2(.80,.215));
	float b=stroke(p,vec2(.80,.21));
	float c=stroke(vec2(abs(p.x)-.6,p.y),vec2(.205,1.3));
	if(d==2)return max(max(a,b),c*step(0.,p.x*p.y));
	if(d==3)return max(max(a,b),c*step(0.,p.x));
	return max(b,c*step(0.,max(p.x,p.y)));
}
void fragment(){
	vec2 p=UV2;
	float x=abs(p.x), h=p.y;
	vec3 navy=vec3(.009,.026,.074), cream=vec3(1.,.935,.772);
	vec3 trim=away?vec3(.99,.25,.025):vec3(1.,.64,.031);
	vec3 home=away?navy:vec3(.98,.36,.015);
	vec3 ink=away?cream:navy;
	vec3 col=base.rgb;
	if(panel==0){
		col=home;
		if(x>4.4 && h<37.0)col=ink;
		if(x>7.4 || h<26.0)col=ink;
		if(x>7.76 && x<8.22 || h>25.23 && h<25.67)col=trim;
		if(h>38.34 && x<2.35 && h>38.34+x*.77)col=ink;
		vec2 q=vec2(p.x,h-32.45)/1.85;
		float print_ink=number<10?digit(q,number):max(digit(q+vec2(.96,0.),number/10),digit(q-vec2(.96,0.),number%10));
		col=mix(col,ink,print_ink);
		if(abs(h-36.45)<.18 && x<3.1)col=ink;
	}else if(panel==1){
		col=away?vec3(.86,.84,.76):navy;
		if(h<17.65||x>4.36)col=home;
		if(h<16.93||abs(h-18.05)<.14)col=trim;
	}else if(panel==2||panel==3&&h<6.25){
		col=abs(h-5.67)<.24||abs(h-4.94)<.13?home:cream;
	}else if(panel==4&&h<2.0){
		col=h<.38?cream:(h<.55?navy:home);
		if(h>0.55 && (p.x< -4.0 || abs(p.x+2.5-h)<.34))col=ink;
		if(h>1.23 && p.x> -2.4)col=cream;
	}else if(panel==5 && h>44.4 && h<45.34 && (number==11||number==3))col=cream;
	ALBEDO=col;
	ROUGHNESS=.79;
}
