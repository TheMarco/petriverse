extends Sprite2D
## One orthographic exposure of the entire dish. One world unit equals one
## board pixel. The sign change on Y maps canvas coordinates to camera space.
const Rig = preload("res://scripts/specimen_rig.gd")
const Loupe = preload("res://scripts/dish_loupe.gd")
var loupe: Loupe
const SPAN := 900.0
const TRAVEL := 5.0
const HALF_DEPTH := 18.0
const PLANKTON := ["pennate","centric","ciliate","pond_amoeba"]
var stage := SubViewport.new()
var camera := Camera3D.new()
var water := Node3D.new()
var bed := MeshInstance3D.new()
var lamp := DirectionalLight3D.new()
var bed_material := ShaderMaterial.new()
var actors := {}
var generation := 0
var scope: Node2D
var to_local_dish := Transform2D.IDENTITY
var quality := 2

class Animal extends Node3D:
	var marker: CanvasItem
	var rig: Rig
	var seen := 0
	var phase := 0.
	var time := 0.
	var movement := 0.
	var pivot := Vector2.ZERO
	var plankton := false
	var previous_count := 0
	var previous_alpha := -1.
	var previous_energy := -1.
	var original_tint: Color
	var cord: MeshInstance3D
	var partner: Animal

func setup(host: Node2D) -> void:
	scope = host
	name = "ShallowDish"
	position = scope.game.run.board.center
	z_index = -5
	stage.name = "Objective"
	stage.world_3d = World3D.new()
	stage.transparent_bg = false
	stage.gui_disable_input = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	water.name = "WaterColumn"
	stage.add_child(water)
	scope.water_tracers.set_water(water)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SPAN
	camera.near = 1.
	camera.far = 160.
	camera.position.z = 100.
	stage.add_child(camera)
	texture = stage.get_texture()
	var slide := QuadMesh.new()
	slide.size = Vector2.ONE*SPAN
	bed.mesh = slide
	bed.position.z = -HALF_DEPTH
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bed_material.shader = preload("res://shaders/dish_bed.gdshader")
	bed.material_override = bed_material
	stage.add_child(bed)
	scope.field.material.set_shader_parameter("spatial_bed",true)
	lamp.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	lamp.directional_shadow_max_distance = 154.
	lamp.shadow_normal_bias = .55
	lamp.shadow_bias = .13
	lamp.shadow_blur = 2.
	stage.add_child(lamp)

func begin() -> void:
	generation += 1
	quality = scope.game.visual_quality
	to_local_dish = scope.global_transform.affine_inverse()
	var display := scope.get_global_transform_with_canvas().get_scale().x
	var pixels := clampi(roundi(SPAN*display),1240,1920) if quality==2 else clampi(roundi(SPAN*display*.85),680,1080)
	if stage.size.x!=pixels:
		stage.size = Vector2i(pixels,pixels)
		scale = Vector2.ONE*SPAN/float(pixels)
	stage.msaa_3d = Viewport.MSAA_2X if quality==2 else Viewport.MSAA_DISABLED

func release_body(body: Animal) -> void:
	if is_instance_valid(body.marker):
		body.marker.remove_meta("lens")
		body.marker.self_modulate = body.original_tint
		if body.marker.material.shader==scope.TISSUE or body.rig.subject=="amoeba":
			body.marker.material.set_shader_parameter("spatial_body",false)
	body.hide()
	body.queue_free()

func magnify(enabled: bool, at := Vector2.ZERO) -> void:
	var point := at-position
	if not enabled or point.length_squared()>392.*392.:
		if loupe!=null:
			loupe.stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
			loupe.hide()
			loupe.queue_free()
			loupe = null
		return
	if loupe==null:
		loupe = Loupe.new()
		add_child(loupe)
		loupe.setup(stage)
	loupe.scale = Vector2.ONE/scale
	loupe.aim(point)

func clear() -> void:
	magnify(false)
	for body: Animal in actors.values(): release_body(body)
	actors.clear()
	scope.water_tracers.set_water(null)
	scope.field.material.set_shader_parameter("spatial_bed",false)
	stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()
	texture = null
	queue_free()

func track(marker: CanvasItem, id: String, skin: Texture2D, uv: Vector2, time: float, movement: float, response := 0., action := "", progress := -1., current := 0.) -> void:
	var key := marker.get_instance_id()
	var body: Animal = actors.get(key)
	if body!=null and body.rig.subject!=id:
		release_body(body)
		actors.erase(key)
		body = null
	if body==null:
		if not ResourceLoader.exists("res://assets/specimens/"+id+".glb"): return
		body = Animal.new()
		body.name = id+"_"+str(key)
		body.marker = marker
		body.original_tint = marker.self_modulate
		body.plankton = id in PLANKTON
		body.phase = float(marker.get_meta("phase",0.)) if body.plankton else float(marker.material.get_shader_parameter("phase"))
		body.rig = Rig.new()
		water.add_child(body)
		body.add_child(body.rig)
		body.rig.build(id,preload("res://shaders/dish_body.gdshader"))
		if body.plankton:
			for part in body.rig.specimen.find_children("*","MeshInstance3D",true,false):
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.pivot = uv
		var pivot := (uv-Vector2(.5,.5))*Vector2(6.4,-6.4*skin.get_height()/float(skin.get_width()))
		body.rig.specimen.position = -Vector3(pivot.x,pivot.y,body.rig.core_height)
		marker.set_meta("lens",body.rig)
		if body.plankton or id=="phage":
			marker.self_modulate.a = 0.
		else:
			marker.material.set_shader_parameter("spatial_body",true)
		actors[key] = body
	body.seen = generation
	body.time = time
	body.movement = movement
	var rig := body.rig
	rig.set_skin(skin)
	var swim_time := time
	if progress<0. and movement>0.: swim_time += absf(body.phase)*.15
	rig.pose(swim_time,movement,response,action,progress,current)
	# Rock about the registered nucleus, never about the texture centre.
	var roll := .12 if id=="mother" else .22 if id=="cell" else .38
	var phase := body.phase
	rig.rotation = Vector3(roll*sin(time*.91+phase),roll*.82*cos(time*.68+phase*1.91),0.)*movement

func finish() -> void:
	var material: ShaderMaterial = scope.field.material
	for parameter in ["clock","motion","detail","dish","bed","bed_enabled","tide_lean","water_grade","water_base","plate_turn","plate_scale","plate_offset","light_direction","sediment","impulses","pond_plate","fluid_map","fluid_enabled","currents","strokes","stroke_strengths"]:
		bed_material.set_shader_parameter(parameter,material.get_shader_parameter(parameter))
	var direction: Vector2 = scope.appearance.light_direction
	var time: float = scope.game.visual_time if not scope.game.reduced_motion else 0.
	lamp.shadow_enabled = quality==2
	lamp.rotation = Vector3(direction.y*.54+.06*sin(time*.21),direction.x*.54+.05*cos(time*.27),0.)

	for key in actors.keys():
		var body: Animal = actors[key]
		if body.seen!=generation or not is_instance_valid(body.marker) or body.marker.is_queued_for_deletion():
			release_body(body)
			actors.erase(key)
			continue
		body.visible = body.marker.is_visible_in_tree()
		if body.visible: place(body)
	# Both nuclei must have their final depth before stretching the bridge.
	for body: Animal in actors.values():
		if body.cord!=null: stretch_cord(body)

func link_lobes(lobes: Array, boss: bool, pulse: float) -> bool:
	var a: Animal = actors.get(lobes[0].get_instance_id())
	var b: Animal = actors.get(lobes[1].get_instance_id())
	if a==null or b==null: return false
	a.partner = b
	if a.cord==null:
		a.cord = MeshInstance3D.new()
		a.cord.name = "CytoplasmicBridge"
		# Keep the cord independent of the first lobe's tilt and scale.
		a.cord.top_level = true
		a.add_child(a.cord)
		var strand := CapsuleMesh.new()
		strand.radius = .5
		strand.height = 4.
		strand.radial_segments = 16
		strand.rings = 6
		a.cord.mesh = strand
		var glass := ShaderMaterial.new()
		glass.shader = preload("res://shaders/dish_body.gdshader")
		glass.set_shader_parameter("bridge",1.)
		glass.set_shader_parameter("tint",Color(.62,.49,.96,.82) if boss else Color(.86,.52,.32,.88))
		a.cord.material_override = glass
	a.cord.material_override.set_shader_parameter("aperture",pulse*.1)
	return true

func stretch_cord(a: Animal) -> void:
	var b := a.partner
	a.cord.visible = a.visible and is_instance_valid(b) and b.visible and b.seen==generation
	if not a.cord.visible: return
	var axis := b.position-a.position
	if axis.length_squared()<.01:
		a.cord.hide()
		return
	var side := Vector3(axis.y,-axis.x,0.).normalized()
	if side==Vector3.ZERO: side = Vector3.RIGHT
	var width := 21. if a.rig.subject=="conjoined" else 7.5
	var frame := Basis(side*width,axis*.25,side.cross(axis.normalized())*width)
	a.cord.global_transform = Transform3D(frame,(a.position+b.position)*.5)
	var glass: ShaderMaterial = a.cord.material_override
	glass.set_shader_parameter("clock",a.time*a.movement)
	glass.set_shader_parameter("immersion",Vector3(minf(a.previous_alpha,b.previous_alpha),1.,0.))

func place(body: Animal) -> void:
	var marker := body.marker
	var rig := body.rig
	var model := rig.subject
	var basis: Transform2D = to_local_dish*marker.get_global_transform()
	var pivot := Vector2.ZERO
	var width := 152.
	if marker is Sprite2D:
		var rect: Rect2 = marker.get_rect()
		pivot = rect.position+body.pivot*rect.size
		width = rect.size.x
	else:
		# The amoeba's bounding box also encloses the reaching pseudopod.
		pivot = marker.material.get_shader_parameter("origin")
	var point := basis*pivot-position
	var t := body.time
	var depth := 0.
	if body.plankton:
		depth = -9.0-4.0*float(marker.material.get_shader_parameter("depth"))
	elif model!="mother":
		var phase := body.phase
		var wave := .7*sin(t*.81+phase)+.3*sin(t*.43+phase*2.71)
		depth = TRAVEL*(.26*sin(phase)+.74*wave*body.movement)
		if model=="phage": depth = 6.0+wave*body.movement
	body.position = Vector3(point.x,-point.y,depth)
	body.rotation.z = -basis.get_rotation()
	var units := basis.get_scale()*width/6.4
	body.scale = Vector3(units.x,units.y,minf(units.x,6.5 if not body.plankton else 2.))
	var strength := marker.modulate.a
	var vitality := 1.
	if body.plankton:
		strength *= marker.material.get_shader_parameter("opacity")*.36
	elif model!="phage":
		var arrival: float = marker.material.get_shader_parameter("arrival")
		strength *= lerpf(.32,1.,smoothstep(0.,.72,arrival))
		if model!="amoeba":
			strength *= 1.-float(marker.material.get_shader_parameter("dissolve"))
			vitality = marker.material.get_shader_parameter("energy")
			if model=="cell" or model=="mother":
				strength *= .6+.4*vitality
	var ancestor := marker.get_parent()
	while ancestor is CanvasItem and ancestor!=scope and ancestor!=scope.game:
		strength *= ancestor.modulate.a
		ancestor = ancestor.get_parent()
	if body.previous_alpha!=strength or body.previous_energy!=vitality or body.previous_count!=rig.dyes.size():
		body.previous_count = rig.dyes.size()
		body.previous_alpha = strength
		body.previous_energy = vitality
		for dye in rig.dyes:
			dye.set_shader_parameter("immersion",Vector3(strength,vitality,1. if body.plankton else 0.))
	body.visible = strength>.003

func board_point(body: Node3D) -> Vector2:
	return position+(camera.unproject_position(body.global_position)/Vector2(stage.size)-Vector2(.5,.5))*SPAN
