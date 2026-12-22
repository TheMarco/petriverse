extends TextureRect
## Separate optical presentation for the Journal and optional in-dish models.
## The capture plane and all gameplay positions stay in the 2D simulation.
const SHADER = preload("res://shaders/specimen.gdshader")
const SOURCES := {
	"regent":"glass-regent","copper":"copper-bacterium","amoeba":"amoeba-v2",
	"bell_bud":"bellwether","warden":"glass-regent","conjoined":"conjoined-lobe-v2",
	"twinspore":"twinspore-lobe-v2","shellback":"shellback-v2","food":"desmid",
	"cyst":"toxic-cyst","spore":"pearl-spore","phage":"silver-phage",
}

static func model_for(id: String) -> String:
	return "copper" if id=="bacterium" else id

static func pigment(id: String) -> Texture2D:
	if id in ["pennate","centric","ciliate","pond_amoeba"]: return preload("res://assets/organisms/pond-brightfield-life.png")
	return load("res://assets/organisms/"+str(SOURCES.get(id,id))+".png")

const Motion = preload("res://scripts/specimen_motion.gd")
var motion: Motion
var skin: Texture2D
var last_pose := Vector3.INF
var last_action := ""
var last_progress := -1.0
var stage: SubViewport
var camera: Camera3D
var specimen: Node3D
var rig: Node3D
var dyes: Array[ShaderMaterial] = []
var subject := ""
var still := false
var elapsed := 0.0
var manual := false
var dragging := false
var organs: Node3D
var traits: Array = []
var pair: Node3D
var pair_axis := Vector3.ZERO

func clear() -> void:
	texture = null
	hide()
	set_process(false)
	dyes.clear()
	motion = null
	pair = null
	organs = null
	traits.clear()
	skin = null
	last_pose = Vector3.INF
	if stage!=null:
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		stage.queue_free()
	stage = null
	rig = null
	camera = null
	specimen = null

func present(id: String, quality: int, reduced: bool, in_dish: bool = false) -> void:
	clear()
	subject = id
	elapsed = 0.0
	still = reduced
	manual = false
	dragging = false
	show()
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var path := "res://assets/specimens/"+id
	if quality==0 or DisplayServer.get_name()=="headless" or not ResourceLoader.exists(path+".glb"):
		texture = load(path+".png") if ResourceLoader.exists(path+".png") else pigment(id)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	stage = SubViewport.new()
	stage.size = Vector2i(size*1.5) if quality==2 else Vector2i(size)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.gui_disable_input = true
	stage.msaa_3d = Viewport.MSAA_4X if quality==2 else Viewport.MSAA_2X
	add_child(stage)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(3.75,6.8*size.y/size.x) if id=="copper" else 6.95
	if id=="phage": camera.size = 11.1
	camera.position.z = 9
	stage.add_child(camera)
	rig = Node3D.new()
	stage.add_child(rig)
	specimen = load(path+".glb").instantiate()
	rig.add_child(specimen)
	specimen.rotation.x = PI/2
	for part in specimen.find_children("*","MeshInstance3D",true,false):
		var dye := ShaderMaterial.new()
		dye.shader = SHADER
		if id=="copper": dye.set_shader_parameter("rod",true)
		if id=="phage": dye.set_shader_parameter("virion",true)
		if id in ["amoeba","pond_amoeba"]: dye.set_shader_parameter("flowing",true)
		if part.name.begins_with("Swimming") or part.name.begins_with("Motile"):
			dye.set_shader_parameter("swimmer",true)
		if part.name.begins_with("Valve"): dye.set_shader_parameter("armored",true)
		if part.name.begins_with("Cortex"):
			dye.set_shader_parameter("cortex",true)
			dye.set_shader_parameter("surface",pigment(id))
		elif part.name.begins_with("Dorsal"):
			dye.set_shader_parameter("valve",part.name.begins_with("Dorsal folded"))
			dye.set_shader_parameter("pigmented",true)
			dye.set_shader_parameter("surface",pigment(id))
		else:
			var glass := Color(.57,.88,1,.19)
			if part.name.begins_with("Swimming") or part.name.begins_with("Motile"): glass = Color(.94,.86,.68,.51)
			if part.name.begins_with("Prism") or part.name.begins_with("Stomata"): glass = Color(.71,.94,1,.23)
			if part.name.begins_with("Internal"): glass = Color(.94,.79,.61,.45)
			if part.name.begins_with("Valve") or part.name.begins_with("Coiled"): glass = Color(.96,.8,.49,.67)
			if part.name.begins_with("Silver"): glass = Color(.82,.88,1,.95)
			if part.name.begins_with("Pearl"): glass = Color(.89,.74,.96,.9)
			if part.name.begins_with("Opal"): glass = Color(.37,.54,.97,.83)
			if part.name.begins_with("Capsid"):
				glass = Color(.49,.66,.96,.48)
				dye.set_shader_parameter("capsid",true)
				dye.set_shader_parameter("surface",pigment(id))
			if part.name.begins_with("Vitreous") or part.name.begins_with("Inner"): glass.a = .075
			if part.name.begins_with("Nuclear") or part.name.begins_with("Gilded"): glass = Color(1,.78,.34,.62)
			if part.name.begins_with("Girdle"): glass = Color(.57,.82,1,.52)
			if part.name.begins_with("Endoplasm"):
				dye.set_shader_parameter("wall",true)
				dye.set_shader_parameter("surface",pigment(id))
				glass = Color(.8,.36,.08,.88) if id=="copper" else Color(.23,.42,.56,.8)
			if part.name.begins_with("Gilded combs"): dye.set_shader_parameter("comb",true)
			if part.name.begins_with("Sister"): glass = Color(1,.85,.54,.5)
			if part.name.begins_with("Suspended"): glass = Color(.93,.81,.58,.84)
			if part.name.begins_with("Amber"): glass = Color(1,.52,.08,.93)
			if part.name.begins_with("Flagella"): glass = Color(1,.77,.48,.89)
			dye.set_shader_parameter("tint",glass)
		part.material_override = dye
		dyes.append(dye)
	motion = Motion.new()
	motion.bind(specimen,id)
	if not in_dish and id in ["twinspore","conjoined"]: assemble_pair()
	rig.rotation = Vector3(-.18,-.34,.12)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	texture = stage.get_texture()
	set_process(not still)
	# WHEN_VISIBLE waits for the parent to sample a texture before the first
	# render. Draw the first Journal frame immediately, even for a still pose.
	# clear() releases the viewport, and bind_dish() schedules its own draws.
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_ALWAYS

# The dish uses this viewport as a texture, with the same aspect and capture
# UV as the original. Pivot through the marked nucleus, including its depth.
func bind_dish(id: String, quality: int, original: Texture2D, uv: Vector2, magnification := 1) -> void:
	var width := 210.0 if id in ["mother","regent","bellwether","amoeba","conjoined"] else 168.0
	if id in ["phage","pennate","centric","ciliate","pond_amoeba"]: width = 72.0
	width *= magnification
	size = Vector2(width,round(width*original.get_height()/original.get_width()))
	present(id,quality,false,true)
	hide()
	set_process(false)
	if rig==null: return
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 6.4
	var pivot := (uv-Vector2(.5,.5))*Vector2(6.4,-6.4*size.y/size.x)
	var depth := .45 if id=="copper" else 1.02
	if id=="phage": depth = 0.
	rig.position = Vector3(pivot.x,pivot.y,depth)
	specimen.position = -rig.position

func assemble_pair() -> void:
	# In the game each lobe follows a different nucleus. Under the Journal
	# lens, reconstruct both around a translucent spindle of three fibres.
	var twin := subject=="twinspore"
	pair_axis = Vector3.UP*1.40 if twin else Vector3.RIGHT*2.48
	camera.size = 8.6 if twin else maxf(7.2,12.0*size.y/size.x)
	camera.position.z = 14
	pair = specimen.duplicate()
	rig.add_child(pair)
	specimen.position = -pair_axis
	pair.position = pair_axis
	pair.rotate_z(PI)
	for i in 3:
		var bridge := MeshInstance3D.new()
		var shape := CapsuleMesh.new()
		shape.height = pair_axis.length()*2.08
		shape.radius = .146 if i==0 else .054
		bridge.mesh = shape
		var glass := ShaderMaterial.new()
		glass.shader = SHADER
		glass.set_shader_parameter("tint",Color(.94,.57,.40,.57) if i==0 else Color(.7,.8,1,.50))
		glass.set_shader_parameter("bridge",float(i+1))
		dyes.append(glass)
		bridge.material_override = glass
		rig.add_child(bridge)
		if not twin: bridge.rotate_z(PI/2)
		bridge.position.z = [0.,-.19,.19][i]

func set_traits(owned: Array) -> void:
	if specimen==null or subject!="mother" or traits==owned: return
	traits = owned.duplicate()
	if organs==null:
		organs = load("res://assets/specimens/organs.glb").instantiate()
		specimen.add_child(organs)
	for part in organs.find_children("*","MeshInstance3D",true,false):
		var feature := str(part.name).replace("_"," ").split(" ")[1]
		part.visible = traits.has(feature)
		if not part.visible or part.material_override!=null: continue
		var glass := ShaderMaterial.new()
		glass.shader = SHADER
		var tint := Color(.87,.73,.43,.71) if "organ" in part.name else Color(.56,.88,1,.52)
		if feature in ["fission","grazer","frenzy"]: tint = Color(1,.71,.33,.64)
		if feature in ["filter","symbiosis"]: tint = Color(.48,1,.79,.48)
		glass.set_shader_parameter("tint",tint)
		part.material_override = glass
	last_pose = Vector3.INF
	if still: stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func set_skin(source: Texture2D) -> void:
	if skin==source: return
	skin = source
	# Light cannot attach 3D organs. Keep the acquired lineage and the actual
	# number of health sites instead of always showing a five-site Mother.
	if stage==null and subject=="mother" and source!=pigment("mother"):
		texture = source
	last_pose = Vector3.INF
	for dye in dyes:
		if dye.get_shader_parameter("pigmented") or dye.get_shader_parameter("wall"):
			dye.set_shader_parameter("surface",source)
	if still and stage!=null: stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func pose(time: float, movement: float, response: float = 0.0, action := "", progress := -1., current := 0.) -> void:
	if rig==null: return
	# Only redraw when the pose changes. Damage and digestion have their own
	# 2D layer and keep updating independently of this optical pass.
	var stamp := Vector3(floorf(time*movement*30.0),movement,response)
	if stamp==last_pose and last_action==action and last_progress==progress: return
	last_pose = stamp
	last_action = action
	last_progress = progress
	if subject=="phage" and response>0.:
		action = "Dock"
		progress = response
	motion.drive(time,movement,action,progress,current)
	var tilt := movement*(.16 if subject=="mother" else .52 if subject in ["cell","phage","amoeba"] else 1.0)
	rig.rotation = Vector3(.24*sin(time*1.3),.21*cos(time*.86),0)*tilt
	for dye in dyes:
		dye.set_shader_parameter("clock",time*movement)
		dye.set_shader_parameter("flutter",.055*movement if subject=="copper" else 0.)
		match subject:
			"phage": dye.set_shader_parameter("dock",response)
			"regent": dye.set_shader_parameter("aperture",response)
			"bellwether","bell_bud": dye.set_shader_parameter("breathing",-.147*response)
			"conjoined": dye.set_shader_parameter("breathing",-.081*response)
			_:
				if dye.get_shader_parameter("armored"): dye.set_shader_parameter("aperture",response)
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func turn(amount: Vector2) -> void:
	if rig==null: return
	manual = true
	if not still and motion!=null:
		motion.velocity = clampf(motion.velocity-amount.x*4.+amount.y*2.,-3.,3.)
	rig.rotation.y += amount.x
	rig.rotation.x = clampf(rig.rotation.x+amount.y,-1.4,1.4)
	if still: stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		dragging = event.pressed
	elif event is InputEventMouseMotion and dragging:
		turn(event.relative*.009)

func _process(delta: float) -> void:
	if rig==null or still: return
	elapsed += delta
	motion.inspect(elapsed)
	if pair!=null:
		specimen.position = -pair_axis*(1.+.038*sin(elapsed*1.9))
		pair.position = -specimen.position
		pair.rotation.z = PI+.14*sin(elapsed*2.1)
	if not manual:
		rig.rotation.y = sin(elapsed*.54-.56)*.75
		rig.rotation.x = -.18+sin(elapsed*.73)*.16
	for dye in dyes:
		dye.set_shader_parameter("clock",elapsed)
		dye.set_shader_parameter("breathing",sin(elapsed*1.8)*(.048 if subject=="bellwether" else .009))
		if subject=="copper": dye.set_shader_parameter("flutter",.08)
		if subject=="phage": dye.set_shader_parameter("dock",smoothstep(-.45,.7,-cos(elapsed*1.55)))
