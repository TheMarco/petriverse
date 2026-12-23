extends TextureRect
## Rotatable Journal and evolution inspection view.
## The capture plane and all gameplay positions stay in the 2D simulation.
const Rig = preload("res://scripts/specimen_rig.gd")
const SHADER = Rig.SHADER
const Motion = Rig.Motion
static func model_for(id: String) -> String:
	return Rig.model_for(id)

static func pigment(id: String) -> Texture2D:
	return Rig.pigment(id)

var motion: Motion
var skin: Texture2D
var stage: SubViewport
var camera: Camera3D
var specimen: Node3D
var rig: Rig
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
	dyes = []
	motion = null
	pair = null
	organs = null
	traits = []
	skin = null
	if stage!=null:
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		stage.queue_free()
	stage = null
	rig = null
	camera = null
	specimen = null

func present(id: String, quality: int, reduced: bool) -> void:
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
	rig = Rig.new()
	stage.add_child(rig)
	rig.build(id)
	specimen = rig.specimen
	motion = rig.motion
	dyes = rig.dyes
	if id in ["twinspore","conjoined"]: assemble_pair()
	rig.rotation = Vector3(-.18,-.34,.12)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	texture = stage.get_texture()
	set_process(not still)
	# WHEN_VISIBLE waits for the parent to sample a texture before the first
	# render. Draw the first Journal frame immediately, even for a still pose.
	stage.render_target_update_mode = SubViewport.UPDATE_ONCE if still else SubViewport.UPDATE_ALWAYS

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
	if rig==null: return
	rig.set_traits(owned)
	traits = rig.traits
	organs = rig.organs
	if still: stage.render_target_update_mode = SubViewport.UPDATE_ONCE

func set_skin(source: Texture2D) -> void:
	skin = source
	if rig!=null:
		rig.set_skin(source)
		if still: stage.render_target_update_mode = SubViewport.UPDATE_ONCE
	elif subject=="mother" and source!=pigment("mother"):
		texture = source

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
