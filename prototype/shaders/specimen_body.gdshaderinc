uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
// A negative first component selects the isolated inspection lens.
uniform vec3 immersion = vec3(-1.0,1.0,0.0);
#ifdef SHALLOW
uniform bool colony = false;
#endif
#ifdef REFRACTIVE
uniform sampler2D refracted_bed : hint_screen_texture, filter_linear, repeat_disable;
#endif
varying vec3 water_position;
varying vec3 local;
varying float face_on;
uniform bool rod = false;
uniform bool cortex = false;
uniform bool valve = false;
uniform bool flowing = false;
uniform bool swimmer = false;
uniform bool armored = false;
uniform bool virion = false;
uniform bool capsid = false;
uniform float dock = 0.;
uniform float bridge = 0.;
uniform bool wall = false;
uniform bool comb = false;
uniform bool pigmented = false;
uniform float aperture = 0.;
uniform float breathing = 0.;
uniform float flutter = 0.;
uniform float clock = 0.;

uniform bool skinned = false;
uniform vec4 joints[72];
uniform float shape_a = 0.;
uniform float shape_b = 0.;

void vertex() {
	// glTF is Y-up, with the specimen's optical axis along +Y.
	local = VERTEX;
	if (skinned) {
		vec3 source = VERTEX + CUSTOM2.xyz * shape_a + CUSTOM3.xyz * shape_b;
		vec4 x = vec4(0.), y = vec4(0.), z = vec4(0.);
		for (int j=0; j<4; j++) {
			int slot = int(CUSTOM0[j]+.5)*3;
			x += CUSTOM1[j]*joints[slot];
			y += CUSTOM1[j]*joints[slot+1];
			z += CUSTOM1[j]*joints[slot+2];
		}
		mat3 deformation = transpose(mat3(x.xyz,y.xyz,z.xyz));
		VERTEX = deformation * source + vec3(x.w,y.w,z.w);
		NORMAL = normalize(deformation * NORMAL);
	}
	face_on = abs(normalize(MODELVIEW_MATRIX[1].xyz).z);
	if (bridge>0.) {
		float angle = VERTEX.y*6.+bridge*2.+clock;
		float girth = .97+.19*sin(angle);
		VERTEX.xz = VERTEX.xz*girth+vec2(sin(angle),cos(angle))*.077*bridge;
	}
	if (swimmer) {
		VERTEX.xz += vec2(sin(clock*4.+local.y*6.+local.z*3.),cos(clock*3.7+local.x*4.))*.048;
	}
	if (flowing && !skinned) {
		// Vary the reach and thickness of each lobe independently in 3D.
		float arm = smoothstep(.36,2.43,length(local.xz));
		VERTEX.x += (.16*sin(clock*1.8+local.z*2.)-.09*cos(clock*2.+local.x))*arm;
		VERTEX.z += .17*cos(clock*1.3+local.x*1.7)*arm;
		VERTEX.y *= 1.+.21*arm*sin(clock*1.5+local.x);
	}
	if (virion && !skinned) {
		float leg = smoothstep(.55,2.3,length(VERTEX.xy));
		// Contract the sleeve towards the baseplate while keeping the head rigid.
		VERTEX.z += .76*dock*clamp((1.75-VERTEX.z)/2.83,0.,1.);
		float free = (1.-dock)*smoothstep(1.,3.4,VERTEX.z)*leg;
		VERTEX.xy *= 1.+.12*sin(clock*2.7+VERTEX.x+VERTEX.y)*free;
		VERTEX.z += .18*sin(clock*2.7+VERTEX.x+VERTEX.y)*free;
	}
	// Slide the lateral shield ridges apart while leaving the gold core fixed.
	float lateral = smoothstep(.42,.84,abs(VERTEX.x)) * (skinned ? .45 : 1.);
	VERTEX.x += sign(VERTEX.x)*aperture*lateral*.32;
	VERTEX.y += aperture*lateral*.19;
	if (comb) {
		float open = smoothstep(1.8,2.6,length(VERTEX.xz)) * sin(clock * 2.7 + VERTEX.x * .85);
		VERTEX.y += open * .27;
		VERTEX.x *= 1.0 + open * .052;
	}
	float mask = smoothstep(.56, 2.65, length(VERTEX.xz)) * (skinned ? .58 : 1.);
	VERTEX.xz *= 1.0 + breathing * mask;
	VERTEX.y += breathing * mask * .7;
	VERTEX.z += sin(clock * 3.3 + VERTEX.x * 5.0) * flutter * smoothstep(.85, 2.9, -VERTEX.x);
	water_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	if (immersion.x>=0.) {
		// Rounded shoulders near the slide and coverslip keep even the
		// largest appendages inside the 36-unit water column.
		float excess=max(0.,abs(water_position.z)-10.);
		float z=sign(water_position.z)*(min(abs(water_position.z),10.)+7.9*excess/(7.9+excess));
		VERTEX+=(inverse(MODEL_MATRIX)*vec4(0.,0.,z-water_position.z,0.)).xyz;
		water_position.z=z;
	}
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float edge = pow(1.0 - abs(dot(n, VIEW)), 2.8);
	vec3 key = normalize(vec3(-.62, .8, .64));
	float gloss = pow(max(0.,dot(normalize(key + VIEW),n)),38.);
	float cool = pow(max(0.,dot(normalize(vec3(.74,-.44,.5)),n)),6.);
	vec4 texel = pigmented ? texture(surface,UV) : tint;
	if (cortex) {
		vec4 stain = texture(surface,UV);
		vec3 cells = mix(vec3(.36,.44,.51),stain.rgb,smoothstep(.03,.48,stain.a));
		texel = vec4(cells * (.76+.21*abs(n.z)) + vec3(.012,.022,.032),1.);
	}
	if (virion) texel.rgb *= .72;
	if (armored) texel.a *= 1.-.67*aperture;
	if (capsid) {
		vec2 coord = vec2(.502,.195) + vec2(.104*(local.x+local.y*.38),.064*(local.z+2.88));
		texel.rgb = mix(texel.rgb, texture(surface,coord).rgb,.8);
	}
	// Carry the same cellular grain over the rounded equator. Sample in
	// object space so the pattern stays anchored as the animal turns.
	if (wall) {
		// Project across the wall's side plane. Its long axis is X on
		// Copper and Z on the round shells. Keep within opaque tissue.
		vec2 coord = .5 + local.yz * vec2(.21,.30) + local.x * vec2(.09,.03);
		if (rod) {
			coord = vec2(.62,.50) + local.xy * vec2(.245,.104) + local.z * vec2(.007,.012);
		}
		vec3 pigment = texture(surface,coord).rgb;
		texel.rgb = mix(texel.rgb,pigment,.83) * (.72+.35*abs(n.z));
	}
	if (pigmented && !valve) {
		// At grazing angles the photographed hairs would split into two
		// thin parallel strips. Let the physical filaments take over here.
		float fringe = rod ? 1.-smoothstep(.29,.32,UV.x) : smoothstep(.37,.44,length(UV-.5));
		texel.a *= mix(1.,smoothstep(.16,.65,face_on),fringe);
	}
	if(texel.a < .015) discard;
	vec3 light = vec3(.62,.84,1.) * (edge * .39 + cool * .21);
	light += vec3(1.,.91,.72) * gloss * .26;
	ALBEDO = texel.rgb * (.87 + .32*max(0.,dot(key,n))) + light;
	ALPHA = clamp(texel.a * (1.0 + edge * .35),0.,1.);
	if (immersion.x>=0.) {
#ifdef SHALLOW
		float fresnel = pow(1.-abs(dot(n,VIEW)),2.);
		float height = (water_position.z+18.)/36.;
		float t = clock;
		vec2 xy = water_position.xy;
		float wave = sin(dot(xy,vec2(.028,.041))+.72*t)
			+ .6*cos(.044*xy.y-.55*t+sin(.019*xy.x));
		// Preserve the blue/green staining that identifies the colony.
		ALBEDO = texel.rgb*(.73+.31*max(0.,dot(key,n))) + light*.48;
		float value = dot(ALBEDO,vec3(.2126,.7152,.0722));
		ALBEDO = max(vec3(0.),mix(vec3(value),ALBEDO,1.34));
		if (!pigmented && !cortex && !capsid && !wall) ALPHA *= .74;
#ifdef REFRACTIVE
		// Refract the lit bed through the thin outer glass.
		float clear = (1.-texel.a)*.43 + .035;
		vec3 bed = texture(refracted_bed,SCREEN_UV+n.xy*(.001+.004*height)*fresnel).rgb;
		ALBEDO = mix(ALBEDO,bed,clear*(1.-.5*fresnel));
#endif
		ALBEDO *= .87+.04*wave+.09*height;
		if (colony) {
			ALBEDO *= vec3(.63,.95,1.12);
			ALBEDO += vec3(.04,.18,.19)*fresnel;
		}
		ALBEDO += vec3(.01,.16,.22)*fresnel;
		ALBEDO = ALBEDO / (1.+max(ALBEDO-.22,vec3(0.))*.55);
#endif
		float luma=dot(ALBEDO,vec3(.2126,.7152,.0722));
		ALBEDO=mix(vec3(luma)*vec3(.55,.8,.95),ALBEDO,immersion.y);
		if (immersion.z>.5) {
			ALBEDO=mix(vec3(.17,.49,.54),ALBEDO,.34);
			ALPHA*=1.-smoothstep(350.,389.,length(water_position.xy));
		}
		ALPHA*=immersion.x;
	}
}

#ifdef SHALLOW
void light() {
	float cosine = max(.0,dot(NORMAL,LIGHT));
	float wrap = .69+.48*cosine;
	DIFFUSE_LIGHT += vec3(wrap*mix(.65,1.,ATTENUATION));
	SPECULAR_LIGHT += vec3(.062,.10,.11)*ATTENUATION*pow(max(0.,dot(NORMAL,normalize(LIGHT+VIEW))),45.);
}
#endif
