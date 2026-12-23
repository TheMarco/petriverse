shader_type spatial;
render_mode unshaded, blend_mix, depth_prepass_alpha, cull_back;
uniform float reveal=1.;
uniform float light_at=.0;
uniform float gold=0.;
varying vec3 point;
void vertex(){point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
	float grain=.5+.5*sin(point.y*20.+sin(point.x*6.31)*2.+light_at*.38);
	float edge=pow(1.-abs(dot(normalize(NORMAL),normalize(VIEW))),2.);
	float cast=exp(-abs(light_at-point.x-point.y*.68)*1.5);
	float front=clamp(.72+.24*point.y+.07*grain+.11*sin(point.x*1.7+light_at*.21),.0,1.);
	vec3 face=mix(vec3(.62,.91,.91),vec3(1.,.998,.88),front);
	vec3 metal=mix(vec3(.88,.59,.27),vec3(1.,.977,.839),.58+.37*sin(4.*point.y+sin(point.x*.74)+.42*light_at));
	vec3 back=mix(vec3(.076,.22,.26),vec3(.36,.20,.066),gold);
	ALBEDO=mix(mix(face,metal,gold),back,smoothstep(.04,.44,edge))+.18*cast;
	ALPHA=reveal;
}
