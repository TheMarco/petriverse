extends Node3D
## A single animated specimen. Both the Journal and the dish instantiate this
## geometry. Each instance has its own joints, shape keys and optical material.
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
var specimen: Node3D
var dyes: Array[ShaderMaterial] = []
var subject := ""
var organs: Node3D
var traits: Array = []

# Height of the Blender rim on the optical axis. Rolling about this point
# holds the visible core in place even when the shell is asymmetrical.
var core_height := 1.02
var body_shader: Shader = SHADER

func build(id: String, shader: Shader = SHADER) -> void:
	body_shader = shader
	subject = id
	core_height = .45 if id=="copper" else 0. if id=="phage" else 1.02
	var path := "res://assets/specimens/"+id
	specimen = load(path+".glb").instantiate()
	add_child(specimen)
	specimen.rotation.x = PI/2
	for part in specimen.find_children("*","MeshInstance3D",true,false):
		if part.name.begins_with("Optical rim"):
			core_height = part.get_aabb().get_center().y
		var dye := ShaderMaterial.new()
		dye.shader = body_shader
		# Only translucent structures sample the screen. The shadow and
		# depth passes run before the opaque colour buffer is available.
		if shader!=SHADER and not (part.name.begins_with("Cortex") or part.name.begins_with("Dorsal") or part.name.begins_with("Endoplasm")):
			dye.shader = preload("res://shaders/dish_glass.gdshader")
		if id=="cell" and body_shader!=SHADER: dye.set_shader_parameter("colony",true)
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
		glass.shader = body_shader
		var tint := Color(.87,.73,.43,.71) if "organ" in part.name else Color(.56,.88,1,.52)
		if feature in ["fission","grazer","frenzy"]: tint = Color(1,.71,.33,.64)
		if feature in ["filter","symbiosis"]: tint = Color(.48,1,.79,.48)
		glass.set_shader_parameter("tint",tint)
		part.material_override = glass
		dyes.append(glass)
	last_pose = Vector3.INF

func set_skin(source: Texture2D) -> void:
	if skin==source: return
	skin = source
	last_pose = Vector3.INF
	for dye in dyes:
		if dye.get_shader_parameter("pigmented") or dye.get_shader_parameter("wall"):
			dye.set_shader_parameter("surface",source)

func pose(time: float, movement: float, response: float = 0.0, action := "", progress := -1., current := 0.) -> void:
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
