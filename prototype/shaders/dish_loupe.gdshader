shader_type canvas_item;
render_mode unshaded;

void fragment() {
	vec2 p = (UV-.5)*2.;
	float r = length(p);
	vec3 water = texture(TEXTURE,UV).rgb;
	float rim = smoothstep(.906,.95,r);
	float glint = pow(max(0.,dot(p,vec2(-.64,-.77))),6.);
	vec3 glass = mix(water,water*.75+vec3(.09,.18,.18)*glint,rim);
	glass += vec3(.35,.59,.58)*smoothstep(.94,.96,r);
	COLOR = vec4(glass,1.-smoothstep(.956,.967,r));
}
