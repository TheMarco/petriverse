shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled, fog_disabled;
uniform float clock;
uniform vec3 aqua=vec3(.1,.7,.8);
varying vec4 seed;
void vertex() {
	seed=INSTANCE_CUSTOM;
	float w=clock*(.12+seed.g*.5)+seed.r*6.283;
	VERTEX.xy+=vec2(cos(w*1.4+seed.b),sin(w*1.18+seed.a*3.))*.31;
}
void fragment(){
	float r=length(UV-.5)*2.;
	float pulse=.65+.35*sin(clock*(.45+seed.x)+seed.z*51.);
	float shine=exp(-6.*r*r)+.15*exp(-1.7*r*r);
	float lens=1.-smoothstep(.48,.93,r);
	lens+=.35*exp(-pow(abs(r-.72)*7.,2.));
	vec3 tone=mix(mix(aqua,vec3(.65,1.,1.),.54),vec3(1.,.74,.39),step(.82,seed.y));
	ALBEDO=tone;
	ALPHA=pulse*seed.a*mix(shine,lens,step(.76,seed.z))*(1.-smoothstep(.9,1.,r));
}
