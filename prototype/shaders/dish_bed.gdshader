shader_type spatial;
render_mode ambient_light_disabled, specular_disabled;
#include "res://shaders/dish_optics.gdshaderinc"

void fragment() {
	vec2 px = (UV-.5)*900.+vec2(640.,450.);
	vec3 water = dish_optics(px);
	vec2 p = px - vec2(640.,450.);
	float r = length(p);
	// Focused light falling through the rounded meniscus.
	float band = smoothstep(280.,385.,r)*(1.-smoothstep(381.,395.,r));
	float t = clock*motion;
	float ribbon = .5+.5*sin(r*.145+sin(p.y*.04+t*.53)+sin(p.x*.035-t*.32));
	float glint = pow(ribbon,5.) * band * (.6+.4*sin(p.x*.012+p.y*.011+t*.25));
	ALBEDO = water+vec3(.016,.048,.051)*glint;
}

void light() {
	DIFFUSE_LIGHT += vec3(mix(.76,1.,ATTENUATION));
}
