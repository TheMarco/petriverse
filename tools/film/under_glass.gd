extends "res://tests/petriverse_trailer_capture.gd"
## Capture-only director for the Blender rigs and the live shallow dish.
const Body = preload("res://scripts/specimen_rig.gd")
const W := 1920
const H := 1080
const RATE := 60
var out := ""
var scene: Node3D
var lens: Camera3D
var deep: ShaderMaterial
var frost: ShaderMaterial
var hero: Body
var shader: Shader
var cast := []
var job := ""
var temp: Control
var preview := false
var sprites := {}
var intro: Node3D
var typography: Node3D
var clock := 0.
var width := W
var height := H

func _initialize() -> void:
	root.unfocusable=true
	root.gui_disable_input=true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out=a.substr(6)
		if a.begins_with("--take="): job=a.substr(7)
		if a=="--preview": preview=true
		if a=="--draft":
			width=960
			height=540
	call_deferred("shoot")

func optics() -> Shader:
	var src := FileAccess.get_file_as_string("res://shaders/specimen_body.gdshaderinc")
	var replace := """vec3 to_light = normalize(vec3(-.8+.34*sin(clock*.87),.64,.36));
	float lobe = max(0.,dot(n,to_light));
	float rim = pow(max(0.,1.-abs(dot(n,normalize(VIEW)))),2.4);
	float glint = pow(max(.0,dot(n,normalize(to_light+VIEW))),62.);
	float warm = pow(max(0.,dot(n,normalize(vec3(.84,-.31,-.33)))),2.);
	float lum = dot(texel.rgb,vec3(.2126,.7152,.0722));
	vec3 base = mix(vec3(lum),texel.rgb,1.27);
	vec3 back = mix(vec3(.25,.94,1.),vec3(1.,.69,.27),warm);
	float wave=.5+.5*sin(local.x*3.+local.y*2.+local.z*4.-clock*.89+sin(local.z*3.+clock*.21));
	vec3 diffuse = base*(vec3(.39,.57,.67)+vec3(.81,.69,.54)*lobe+vec3(.45,.22,.08)*warm);
	diffuse*=.92+.11*wave+.07*pow(wave,8.);
	vec3 film = back*(rim*(.42+.36*wave)+cool*.14)+vec3(1.,.97,.73)*glint*.66;
	if(cortex || pigmented) diffuse += base*vec3(.045,.07,.093);
	ALBEDO = max(vec3(.0),diffuse+film);
	ALBEDO = ALBEDO/(1.+max(vec3(.0),ALBEDO-.72)*.80);"""
	src=src.replace("ALBEDO = texel.rgb * (.87 + .32*max(0.,dot(key,n))) + light;",replace)
	var glass:=Shader.new()
	glass.code="shader_type spatial;\nrender_mode unshaded, blend_mix, depth_prepass_alpha, cull_back;\n"+src
	return glass

func make_world() -> void:
	scene=Node3D.new()
	root.add_child(scene)
	lens=Camera3D.new()
	lens.position=Vector3(0.,0.,12.)
	lens.near=.02
	lens.far=95.
	scene.add_child(lens)
	lens.current=true
	var bed:=MeshInstance3D.new()
	var plane:=QuadMesh.new()
	plane.size=Vector2(180.,110.)
	bed.mesh=plane
	bed.position.z=-38.
	deep=ShaderMaterial.new()
	deep.shader=preload("res://tests/film/water.gdshader")
	bed.material_override=deep
	scene.add_child(bed)
	var dust:=MultiMeshInstance3D.new()
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.use_custom_data=true
	var grain:=QuadMesh.new()
	mm.mesh=grain
	mm.instance_count=2900
	var rng:=RandomNumberGenerator.new()
	rng.seed=637225
	for i in mm.instance_count:
		var z:=rng.randf_range(-14.,6.2)
		var s:=rng.randf_range(.01,.056)
		var a:=rng.randf_range(.18,.96)
		var b:=rng.randf_range(.0,.74)
		if i%5==0:
			s=rng.randf_range(.1,.84)
			a=rng.randf_range(.009,.095)
			b=.8
		if i%8==0: s*=.41
		var xyz:=Vector3(rng.randf_range(-11.,11.),rng.randf_range(-7.,7.),z)
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*s),xyz))
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),b,a))
	dust.multimesh=mm
	frost=ShaderMaterial.new()
	frost.shader=preload("res://tests/film/specks.gdshader")
	dust.material_override=frost
	scene.add_child(dust)
	shader=optics()

func actor(id: String) -> Body:
	var rig:=Body.new()
	scene.add_child(rig)
	rig.build(id)
	for dye in rig.dyes:
		dye.shader=shader
	rig.set_skin(Body.pigment(id))
	cast.append(rig)
	return rig

func breathe(rig: Body, clip: String, phase: float, t: float) -> void:
	var action:=rig.motion.special if clip=="Special" else clip
	rig.motion.sample(action,clampf(phase,0.,1.))
	for dye in rig.dyes:
		dye.set_shader_parameter("clock",t)
		match rig.subject:
			"bellwether": dye.set_shader_parameter("breathing",-.154*phase)
			"regent": dye.set_shader_parameter("aperture",phase)
			"phage": dye.set_shader_parameter("dock",phase)
			"copper": dye.set_shader_parameter("flutter",.075)

func dive(t: float, span: float) -> void:
	deep.set_shader_parameter("clock",t)
	frost.set_shader_parameter("clock",t)
	lens.fov=rad_to_deg(2.*atan(span/24.))

func photograph_frame(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var still := temp.get_viewport().get_texture().get_image()
	if still.save_jpg(out.path_join(path+".jpg"),.975)!=OK:
		push_error("Film write failed")
		quit(1)

func shoot() -> void:
	if out.is_empty() or DisplayServer.get_name()=="headless":
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(out)
	root.size=Vector2i(width,height)
	root.content_scale_size=root.size
	root.msaa_3d=Viewport.MSAA_4X
	temp=Control.new()
	root.add_child(temp)
	if job=="cover":
		await cover()
	elif job in ["game","rescue"]:
		await games()
	else:
		await macros()
	print("UNDER GLASS COMPLETE ",job," ",failures)
	quit(0 if failures.is_empty() else 1)

const BEAT := 3600./88.
func mark(beat: int) -> int: return roundi(beat*BEAT)

func games() -> void:
	for take in ["loop","amoeba"]:
		if job=="rescue" and take=="loop":continue
		shot=take
		var first:=mark(12 if shot=="loop" else 32)
		var count:=mark(20 if shot=="loop" else 42)-first
		game=Main.new()
		game.audio_enabled=false
		game.save_records=false
		game.preferences_enabled=false
		game.pause_on_focus_loss=false
		game.visual_options.models=true
		game.journey_path=out.path_join("film.cfg")
		game.journey_profile.path=out.path_join("film-profile.cfg")
		root.add_child(game)
		game.set_process(false)
		game.set_physics_process(false)
		game.set_process_unhandled_input(false)
		game.journey_profile.residents.clear()
		game.hud.hide()
		game.optics.visible=false
		game.optics.backbuffer.visible=false
		gesture_segment=-1
		events=[]
		released=false
		pointer_down=false
		setup()
		game.feel.reset()
		var anchor:=focus
		var center: Vector2=game.run.board.center
		if shot=="loop":
			game.run.enemies[0].form="sundial_alga"
			food(anchor+Vector2(132.,14.),"cyst","crown_cyst",1.2)
			food(center+Vector2(115.,-50.),"spore","glasswing_spore",.9)
		print(take," ",anchor," path ",rescue_path)
		for j in count:
			var t:=float(j)/RATE
			var u:=j/float(count-1)
			var dt:=1./RATE
			if shot=="loop":
				drag_loop(t,.34,[0,8,9],60./88.,.344)
				zoom=lerp(4.45,3.9,u)+.2*sin(u*PI)
				focus=anchor.lerp(center,smoothstep(.46,.89,u)*.94)
			else:
				if subject.captive_node>=0: witnessed_swallow=true
				if t>2.1: drag_loop(t,2.55,rescue_path,.61,.38)
				zoom=lerp(5.15,3.41,smoothstep(.05,.48,u))+.44*smoothstep(.66,1.,u)
				focus=anchor.lerp(pocket(rescue_path),smoothstep(.06,.45,u)*.83)
				focus=focus.lerp(game.run.board.anchors[rescued_node],smoothstep(.76,1.,u)*.45)
			game.run.step(dt)
			game.feel.last_discovery=game.run.discovery_serial
			game.feel.pending_discovery=""
			game._process(dt)
			if game.readable_ui!=null: game.readable_ui.hide()
			game.hud.hide()
			game.hovered=-1
			game.toast_time=0.
			var mult:float=zoom*float(width)/1920./game.dish_scale()
			root.canvas_transform=Transform2D(0.,Vector2.ONE*mult,0.,Vector2(width,height)*.5-(focus*game.dish_scale()+game.dish_offset())*mult)
			if not preview or j%40==12 or j==count-1:
				await photograph_frame("%05d"%(first+j))
		print("EVENTS ",shot," ",events)
		if not released or (shot=="amoeba" and not witnessed_swallow): failures.append("Missing rescue or closure in "+shot)
		game.queue_free()
		await process_frame
		root.canvas_transform=Transform2D.IDENTITY
		print("SHOT ",take," ",count)

func macros() -> void:
	make_world()
	for i in SETS.size():
		var entry:Array=SETS[i]
		if job.begins_with("pick") and not str(entry[0]) in job.trim_prefix("pick").split(","):continue
		var first:=mark(entry[0])
		var count:=mark(entry[1])-first
		build_cast(entry)
		for j in count:
			if preview and not j in [0,count/3,count*2/3,count-1]:continue
			var u:=j/float(count-1)
			direct(entry,u,j/60.)
			await photograph_frame("%05d"%(first+j))
		print("SHOT ",entry[0]," ",entry[2]," ",count)
		for object in cast:
			scene.remove_child(object)
			object.free()
		cast.clear()
		sprites.clear()
		intro=null
		typography=null
		hero=null

# All shot boundaries are counted in beats of Blue Deep.
const SETS: Array=[
	[0,4,"bellwether","0f8786","f89752"],
	[4,6,"glowdrift","145093","77daff"],
	[6,8,"sundial_alga","147666","d0fb53"],
	[8,12,"mother","126374","45cbc1"],
	[20,22,"amber_nautilus","215654","fd9b31"],
	[22,24,"copper","1b3b57","e75b16"],
	[24,28,"phage","1d4479","8977d1"],
	[28,32,"ribbon_hunter","662547","dc4418"],
	[42,44,"cell","12878d","58aeed"],
	[44,45,"glasswing_spore","244968","9fe4f8"],
	[45,46,"lantern_grazer","21657a","eeaf41"],
	[46,47,"hourglass_divider","103169","199fe2"],
	[47,48,"crown_rotifer","403457","d3734f"],
	[48,52,"regent","1f524d","d09b17"],
	[52,56,"mother","116e89","edad47"],
	[56,64,"title","104b5e","369a95"]]

func type_mesh(text: String, w: float, gold: float, face: String, raised: float=.07) -> Node3D:
	var word:=Node3D.new()
	scene.add_child(word)
	cast.append(word)
	var family:=SystemFont.new()
	family.font_names=PackedStringArray([face,"Palatino","Times New Roman"])
	var shape:=TextMesh.new()
	shape.font=family
	shape.font_size=170
	shape.pixel_size=.01
	shape.depth=raised
	shape.curve_step=.175
	shape.text=text
	var letters:=MeshInstance3D.new()
	letters.mesh=shape
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://tests/film/type.gdshader")
	mat.set_shader_parameter("gold",gold)
	letters.material_override=mat
	word.add_child(letters)
	var box:=shape.get_aabb()
	letters.position=-box.get_center()
	word.scale=Vector3.ONE*w/maxf(.1,box.size.x)
	return word

func ink(node:Node3D,p:Vector3,reveal:float,turn:float) -> void:
	if node==null:return
	node.position=p
	node.rotation.y=turn
	node.get_child(0).material_override.set_shader_parameter("reveal",reveal)
	node.get_child(0).material_override.set_shader_parameter("light_at",clock*4.-6.)

func satellite(name_tag:String,id:String,size:float) -> void:
	var extra:=actor(id)
	extra.scale=Vector3.ONE*size
	sprites[name_tag]=extra

func swim(tag:String,point:Vector3,angle:Vector3,offset:=.0) -> void:
	var other:Body=sprites[tag]
	other.position=point
	other.rotation=angle
	breathe(other,"Swim",fposmod(clock*.37+offset,1.),clock+offset*4.)

func build_cast(entry:Array) -> void:
	var id:String=entry[2]
	var key:int=entry[0]
	deep.set_shader_parameter("aqua",Vector3(Color(entry[3]).r,Color(entry[3]).g,Color(entry[3]).b))
	var c:=Color(entry[4])
	deep.set_shader_parameter("accent",Vector3(c.r,c.g,c.b))
	deep.set_shader_parameter("offset",float(key)*2.6)
	frost.set_shader_parameter("aqua",Vector3(c.r,c.g,c.b))
	if id!="title":hero=actor(id)
	match key:
		4:
			satellite("a",id,.67)
			satellite("b",id,.32)
			satellite("c",id,.45)
		6:
			satellite("a","fern_desmid",.49)
			satellite("b","food",.37)
		8:
			intro=type_mesh("Feed Mother.",4.27,.11,"Baskerville")
			hero.set_skin(MotherAppearance.texture_for(1,[]))
		20:
			satellite("a","comet_spore",.25)
		22:
			satellite("a","phage",.28)
			satellite("b","phage",.25)
		24:
			satellite("a","copper",2.35)
			satellite("b","phage",.56)
			satellite("c","phage",.73)
		28:
			intro=type_mesh("Protect her.",4.20,.22,"Baskerville")
		42:
			satellite("a","cell",.52)
			satellite("b","cell",.54)
			satellite("c","cell",.45)
		52:
			hero.set_skin(MotherAppearance.texture_for(11,["symbiosis"]))
			hero.set_traits(["symbiosis","fission","frenzy","filter","grazer","elastic"])
			for material in hero.dyes: material.shader=shader
			intro=type_mesh("Evolve.",3.53,.19,"Baskerville")
		56:
			typography=type_mesh("PETRIVERSE",10.16,.91,"Palatino",.23)
			intro=type_mesh("macOS      ·      Windows      ·      Linux",4.78,.0,"Avenir Next",.02)
			satellite("a","bellwether",.86)
			satellite("b","glowdrift",.49)
			satellite("c","sundial_alga",.58)
			satellite("d","amber_nautilus",.39)
			satellite("e","phage",.28)
			satellite("f","glasswing_spore",.29)
			satellite("g","cell",.39)


func direct(entry:Array,u:float,t:float) -> void:
	var key:int=entry[0]
	clock=t
	var a:=smoothstep(0.,1.,u)
	var sweep:=.57*a+.43*u
	var p:=Vector3.ZERO
	var r:=Vector3.ZERO
	var span:=7.5
	var clip:="Swim"
	var phase:=fposmod(t*.40+.22,1.)
	var flash:=.0
	var fade:=smoothstep(.03,.22,u)*(1.-smoothstep(.91,1.,u))
	# A little camera travel continues through the slow middle of the lunge.
	var ramp:=.51*smoothstep(.0,.27,u)+.23*u+.26*smoothstep(.74,1.,u)
	match key:
		0:
			span=2.05+5.53*(1.-pow(1.-u,1.5))
			r=Vector3(-.68+.9*sweep,-.54+1.03*sweep,-1.06+1.14*sweep)
			p=Vector3(-.9+1.9*u,.75-.77*a,0.)
			clip="Special"
			phase=.87*smoothstep(.18,.72,u)*(1.-smoothstep(.7,1.,u))
			flash=.45*pow(sin(u*PI),5.)
		4:
			span=7.45-.81*u
			r=Vector3(.25*sin(t*2.),-.71+1.06*u,-1.4+.66*u)
			p=Vector3(-2.5+4.45*u,-.72+1.38*u,0.)
			swim("a",Vector3(1.+3.*u,1.5+u,-4.),Vector3(.56,.95-.86*u,-.84),.24)
			swim("b",Vector3(-6.+3.*u,2.5+u,-3.5),Vector3(.1,-.52,-1.9+u),.41)
			swim("c",Vector3(-6.3+3.*u,-2.6+u,-2.),Vector3(.4,u*.8,-1.8),.72)
		6:
			span=7.28-2.4*u
			r=Vector3(-.71+.8*sweep,-.44+.72*u,1.2-1.68*u)
			p=Vector3(1.46-1.73*u,.0,.0)
			swim("a",Vector3(-5.3+.9*u,-1.6+.66*u,-1.),Vector3(.4,.61+u,u),.45)
			swim("b",Vector3(5.6-u,1.4-.4*u,-2.4),Vector3(.2,.51,u),.34)
		8:
			span=6.32+1.48*sweep
			p=Vector3(2.51+.84*sweep,.20-.4*u,0.)
			r=Vector3(-.45+.71*u,.74-1.14*u,.51-.66*u)
			clip="Feed"
			phase=sweep
			ink(intro,Vector3(-.445*span,.04+.11*u,.0),fade,.25*(1.-sweep)-.06)
		20:
			r=Vector3(-.31+.91*sweep,-.97+1.47*u,-.5+.97*u)
			p=Vector3(-2.01+2.86*u,.30-.46*u,0.)
			span=7.32-3.1*sweep
			swim("a",Vector3(3.62-u*.88,1.4-u,-1.6),Vector3(-.52,u,.4),.32)
		22:
			p=Vector3(1.75-2.68*u,-.73-.15*u,0.)
			r=Vector3(.18+1.19*u,.77-1.24*u,.21+.44*u)
			span=4.83-1.2*u
			swim("a",Vector3(-1.38+1.28*u,2.71-1.54*u,.0),Vector3(.12,-.6,-.51),.2)
			swim("b",Vector3(4.32-1.5*u,3.22-1.01*u,-1.5),Vector3(.37,.23,-.27),.7)
		24:
			# Move into the piston, then pull out as the grippers close.
			span=5.73+5.79*sweep
			p=Vector3(1.2-1.48*sweep,2.32-1.98*sweep,0.)
			r=Vector3(-.27+.57*sweep,-.6+1.26*u,-.53+.48*sweep)
			clip="Dock"
			phase=smoothstep(.55,.80,u)
			swim("a",Vector3(-1.1+1.11*u,-6.2+1.54*sweep,-1.39),Vector3(-.2-.6*u,-.12,.06),.28)
			swim("b",Vector3(4.61+1.43*u,1.4-u*3.02,-3.),Vector3(-.29,.43,-.5+.68*u),.17)
			swim("c",Vector3(-7.8+2.5*u,2.4-u*3.52,-3.),Vector3(.42,-.21,.26),.64)
			flash=.21*exp(-absf(u-.75)*28.)
		28:
			span=6.45+1.82*ramp-.65*smoothstep(.82,1.,u)
			r=Vector3(.14-.58*u,-.89+1.6*ramp,1.4-1.0*u)
			p=Vector3(-2.27-1.29*ramp+.8*smoothstep(.81,1.,u),-.24+.59*sweep,0.)
			clip="Strike"
			phase=ramp
			ink(intro,Vector3(.458*span,.2-.25*u,.0),fade,-.21+.23*sweep)
		42:
			span=3.75+5.44*sweep
			p=Vector3(-.29+.8*u,-.2+.23*u,0.)
			r=Vector3(.44-.72*sweep,.87-1.19*sweep,.43-.67*sweep)
			swim("a",Vector3(5.29+1.1*u,1.6-.52*u,-2.),Vector3(.4,u,-.2),.31)
			swim("b",Vector3(-4.71-.86*u,-1.18-.51*u,-1.2),Vector3(.16,.7*u,u),.63)
			swim("c",Vector3(-5.2+1.11*u,2.89+.23*u,-3.3),Vector3(.23,u,.37),.51)
		44,45,46,47:
			var k:=float(key-44)
			r=Vector3(-.4+.67*u,-.55+.93*u,-.4+.92*u+k*.5)
			if key==46:r.z-=.89
			span=7.06-2.42*u
			p=Vector3(-.76+1.17*u,.12*sin(u*TAU),.0)
			clip="Special"
			phase=.14+.82*sweep
		48:
			span=8.27-1.1*u-4.62*smoothstep(.72,1.,u)
			p=Vector3(1.03-1.03*sweep,.19-.24*sweep,0.)
			r=Vector3(-.6+.61*sweep,.82-.85*sweep,-.58+.76*sweep)
			clip="Special"
			phase=smoothstep(.17,.71,u)
			flash=.25*smoothstep(.69,1.,u)
		52:
			span=2.37+6.42*(1.-pow(1.-u,3.))
			p=Vector3(-.11+3.75*smoothstep(0.,.56,u),-.18+.32*u,0.)
			r=Vector3(.11-.42*u,.09-.62*u,-.08+.91*u)
			clip="Special"
			phase=smoothstep(.0,.85,u)
			ink(intro,Vector3(-.442*span,.07+.17*u,.0),smoothstep(.23,.38,u)*(1.-smoothstep(.911,1.,u)),.18-.21*u)
		56:
			span=7.43+.42*(1.-pow(1.-u,3.))
			var arrive:=1.-pow(1.-smoothstep(.0,.34,u),2.)
			ink(typography,Vector3(.0,.26,-2.0*(1.-arrive)),smoothstep(.014,.118,u),-.28*(1.-arrive))
			ink(intro,Vector3(.0,-1.15-.17*arrive,.0),smoothstep(.20,.37,u),0.)
			swim("a",Vector3(-7.58+1.41*u,2.61+.84*u,-.86),Vector3(-.28,.66-.94*u,.17-u*.8),.46)
			swim("b",Vector3(5.6+1.64*u,-3.77+1.6*u,.12),Vector3(.28,.66-u,-1.57+.49*u),.11)
			swim("c",Vector3(5.83+.45*u,3.64+.9*u,-2.),Vector3(.73-u*.49,.21,-.92*u),.26)
			swim("d",Vector3(-5.29+2.69*u,-3.68+.86*u,-.23),Vector3(.17,-.64+1.02*u,-.22+.65*u),.63)
			swim("e",Vector3(3.75-2.2*u,4.3-2.12*u,-1.),Vector3(.19,.67-u,-.7+.91*u),.12)
			swim("f",Vector3(-4.2+2.62*u,3.36-.85*u,-.59),Vector3(.28,.31-u*.84,.44+u*1.06),.47)
			swim("g",Vector3(1.96+3.25*u,-4.61+.97*u,-1.99),Vector3(.64*u,-.35,u*.78),.31)
			flash=.23*exp(-absf(u-.124)*22.)
	dive(t,span)
	deep.set_shader_parameter("flare",flash)
	if hero!=null:
		hero.position=p
		hero.rotation=r
		breathe(hero,clip,phase,t+float(key)*.25)


# The cover is its own composition. Keep the creatures clear of the lettering
# and let the large rim extend beyond the frame like a microscope objective.
func cover() -> void:
	make_world()
	var logo:=type_mesh("PETRIVERSE",6.89,.92,"Palatino",.14)
	var subtitle:=type_mesh("U N D E R    G L A S S",3.55,.05,"Avenir Next",.025)
	deep.set_shader_parameter("aqua",Vector3(.054,.468,.54))
	deep.set_shader_parameter("accent",Vector3(.93,.62,.27))
	deep.set_shader_parameter("offset",1.3)
	frost.set_shader_parameter("aqua",Vector3(.69,.94,1.))
	clock=1.63
	dive(clock,7.23)
	ink(logo,Vector3(-2.50,.26,.0),1.,.0)
	ink(subtitle,Vector3(-2.49,-.74,.0),1.,.0)
	satellite("bell","bellwether",1.43)
	satellite("school","glowdrift",.35)
	satellite("sibling","glowdrift",.20)
	satellite("young","phage",.26)
	satellite("wing","glasswing_spore",.29)
	swim("school",Vector3(-4.6,2.28,-2.),Vector3(-.11,.46,-1.04),.72)
	swim("sibling",Vector3(-6.01,1.88,-2.41),Vector3(.52,.57,-1.25),.27)
	swim("young",Vector3(.53,2.66,-1.85),Vector3(-.01,.32,-.67),.34)
	swim("wing",Vector3(-1.15,-2.73,-2.22),Vector3(-.08,.43,-.92),.1)
	for i in 4:
		var u:=i/3.
		swim("bell",Vector3(4.46+.33*u,-.02+.15*u,0.),Vector3(-.29+.4*u,-.50+.6*u,-.24+.67*u),u)
		await photograph_frame("%05d"%i)
