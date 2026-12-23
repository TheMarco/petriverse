shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform vec3 aqua=vec3(.035,.49,.53);
uniform vec3 accent=vec3(.16,.46,.64);
uniform float clock=0.;
uniform float offset=0.;
uniform float flare=0.;
uniform float mood=1.;
float h(vec2 p) {
	vec3 k=fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	k+=dot(k,k.yzx+33.33);
	return fract((k.x+k.y)*k.z);
}
float noise(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.-2.*f);
	return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1)),f.x),f.y);
}
float fog(vec2 p) {
	mat2 oct=mat2(vec2(1.57,1.14),vec2(-1.14,1.57));
	float m=0.,s=.51;
	for(int i=0;i<5;i++){m+=s*noise(p);p=oct*p+3.7;s*=.49;}
	return m;
}
void fragment(){
	vec2 p=(SCREEN_UV-.5)*vec2(1.77778,1.);
	float t=clock;
	vec2 q=p+vec2(offset*.07,t*.029);
	float veil=fog(q*3.+.7*fog(q*2.-t*.043));
	float rays=fog(vec2(q.x+q.y*.41+.008*sin(q.y*19.+t),.07*q.y)*11.+t*.081);
	float stream=exp(-abs(p.x+.40*p.y+.19+.05*sin(t*.6))*.96);
	float bright=pow(max(.0,.5-p.y),1.65)*stream;
	vec3 c=mix(vec3(.004,.011,.027),aqua,.036+.16*veil*veil+.12*bright);
	c+=aqua*(.08+.63*bright)*pow(rays,2.)*(.55+.8*veil);
	c+=accent*(.28*pow(veil,3.)+.105*exp(-length((p-vec2(.23,-.06))*1.94)));
	c*=1.-.59*smoothstep(.35,1.07,length(p));
	c+=accent*flare*exp(-length(p)*3.);
	c+=vec3(.004,.007,.013);
	ALBEDO=c*mood;
}
