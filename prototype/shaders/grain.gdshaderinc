uniform float clock = 0.0;
uniform vec3 group_age = vec3(0.0);
varying vec4 grain;
varying vec2 drift;
#ifdef SUSPENDED
uniform float strength = .7;
#endif
void vertex() {
#ifdef SUSPENDED
	VERTEX.z += 1.5*sin(clock*INSTANCE_CUSTOM.w*.62+INSTANCE_CUSTOM.z*6.283185);
#endif
	grain = INSTANCE_CUSTOM;
	drift = COLOR.rg;
	// Each instance's local X axis points along its velocity.
	VERTEX.x += drift.x * 60.0 * group_age[INSTANCE_ID % 3];
}
void fragment() {
	vec2 p = (UV-vec2(0.5))*7.0;
	float speed = drift.x*60.0;
	float glint = pow(max(0.0,sin(clock*grain.w+grain.z*6.283185)),24.0)*drift.y;
	float alpha = (0.43+glint*0.55+smoothstep(5.0,24.0,speed)*0.18)*grain.y;
	float aa = max(0.28,fwidth(p.x)*0.6);
	float point = 1.0-smoothstep(grain.x-aa,grain.x+aa,length(p));
	float tail_length = clamp(speed*0.055,0.0,2.5);
	vec2 tail_at = vec2(clamp(p.x,-tail_length,0.0),0.0);
	float tail = (1.0-smoothstep(0.0,grain.x*0.6+aa,length(p-tail_at)))*smoothstep(0.0,-tail_length-0.01,p.x);
	float halo = exp(-dot(p,p)/1.1)*glint*0.10;
	vec3 tone = mix(vec3(0.76,0.89,0.94),vec3(0.94,0.98,0.98),glint);
	float opacity = clamp(alpha*(point+tail*0.20)+halo,0.0,1.0);
#ifdef SUSPENDED
	ALBEDO = tone;
	ALPHA = opacity*strength;
#else
	COLOR = vec4(tone,opacity);
#endif
}
