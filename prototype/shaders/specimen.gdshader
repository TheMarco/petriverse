shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_prepass_alpha;
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 tint : source_color = vec4(1.0);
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
}
