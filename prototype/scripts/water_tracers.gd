extends Node2D
## Fine suspended grains follow the same water as the tissue and sediment.
## Local inertia and rare glints reveal eddies without covering the playfield.
const CAPACITY := 960
# At 60 fps each third samples the water at its 20 Hz solver rate. The shader
# continues along the last velocity between samples, including on faster displays.
const GROUPS := 3
var group_age := Vector3.ZERO
var next_group := 0
var motes: Array = []
var last_time := -1.0
var recipe := ""
var visible_count := CAPACITY
var cloud: MultiMeshInstance2D
var suspended: MultiMeshInstance3D
var center := Vector2.ZERO

# Share the water solver and particle state across both detail modes. Only
# upload transforms to the active renderer, including on a paused switch.
func set_water(water: Node3D) -> void:
	if cloud==null: create_cloud()
	cloud.visible = water==null
	if suspended!=null:
		suspended.queue_free()
		suspended = null
	if water!=null:
		suspended = MultiMeshInstance3D.new()
		suspended.name = "SuspendedGrains"
		suspended.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		suspended.multimesh = MultiMesh.new()
		suspended.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		suspended.multimesh.use_colors = true
		suspended.multimesh.use_custom_data = true
		suspended.multimesh.mesh = cloud.multimesh.mesh
		suspended.multimesh.instance_count = CAPACITY
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/dish_tracers.gdshader")
		suspended.material_override = material
		water.add_child(suspended)
	for i in motes.size(): seed_grain(i,motes[i])
	sync_grains()

func sync_grains() -> void:
	var material: ShaderMaterial = cloud.material
	if suspended!=null:
		suspended.visible = visible
		suspended.multimesh.visible_instance_count = visible_count
		material = suspended.material_override
		material.set_shader_parameter("strength",modulate.a)
	material.set_shader_parameter("group_age",group_age)
	material.set_shader_parameter("clock",last_time)

func seed_grain(i: int, mote: Dictionary) -> void:
	var mesh := suspended.multimesh if suspended!=null else cloud.multimesh
	mesh.set_instance_custom_data(i,Color(mote.size,mote.depth,mote.phase/TAU,mote.rate))
	write_grain(i,mote)

func create_cloud() -> void:
	cloud = MultiMeshInstance2D.new()
	cloud.multimesh = MultiMesh.new()
	cloud.multimesh.transform_format = MultiMesh.TRANSFORM_2D
	cloud.multimesh.use_colors = true
	cloud.multimesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(7.0,7.0)
	cloud.multimesh.mesh = quad
	cloud.multimesh.instance_count = CAPACITY
	cloud.material = ShaderMaterial.new()
	cloud.material.shader = preload("res://shaders/water_tracers.gdshader")
	add_child(cloud)

func sync(time: float, motion: float, fluid: RefCounted, look: Dictionary, quality: int) -> void:
	if cloud==null: create_cloud()
	var count: int = [240,560,CAPACITY][clampi(quality,0,2)]
	if visible_count!=count:
		visible_count = count
		cloud.multimesh.visible_instance_count = count
	center = fluid.center
	visible = motion>0.0
	if recipe!=look.key or time<last_time:
		recipe = look.key
		motes.clear()
		group_age = Vector3.ZERO
		next_group = 0
		var rng := RandomNumberGenerator.new()
		rng.seed = int(look.dust_seed)^0x47ad11
		for i in CAPACITY:
			# Area-uniform seeding avoids a bright ring around Mother.
			var at: Vector2 = fluid.center+Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf_range(76.0*76.0,366.0*366.0))
			motes.append({"at":at,"velocity":fluid.sample(at)*2.8,"size":rng.randf_range(0.32,0.70),"depth":rng.randf_range(0.45,1.0),"phase":rng.randf()*TAU,"rate":rng.randf_range(0.45,1.1),"response":rng.randf_range(0.08,0.32),"glints":i%4==0})
		for i in motes.size():
			seed_grain(i,motes[i])
		last_time = time
	var delta := clampf(time-last_time,0.0,0.1)
	last_time = time
	if delta<=0.0 or not visible:
		sync_grains()
		return
	group_age += Vector3.ONE*delta
	var elapsed: float = group_age[next_group]
	group_age[next_group] = 0.0
	sync_grains()
	for i in range(next_group,visible_count,GROUPS):
		var mote: Dictionary = motes[i]
		var velocity: Vector2 = mote.velocity
		# Start where the vertex shader would place this grain on this frame.
		var at: Vector2 = mote.at+velocity*elapsed
		var flow: Vector2 = fluid.sample(at)*(2.4+mote.depth*0.8)
		velocity = velocity.lerp(flow,1.0-exp(-elapsed/mote.response))
		var offset := at-center
		var distance := offset.length()
		if distance>368.0 or distance<68.0:
			var normal := offset.normalized()
			at = center+normal*clampf(distance,68.0,368.0)
			velocity -= normal*velocity.dot(normal)
		mote.velocity = velocity
		mote.at = at
		write_grain(i,mote)
	next_group = (next_group+1)%GROUPS

func write_grain(i: int, mote: Dictionary) -> void:
	var velocity: Vector2 = mote.velocity
	var color := Color(minf(velocity.length()/60.0,1.0),1.0 if mote.glints else 0.0,0.0,1.0)
	if suspended==null:
		cloud.multimesh.set_instance_transform_2d(i,Transform2D(velocity.angle(),mote.at))
		cloud.multimesh.set_instance_color(i,color)
	else:
		var point: Vector2 = mote.at-center
		var at := Vector3(point.x,-point.y,lerpf(-14.,14.,inverse_lerp(.45,1.,mote.depth)))
		suspended.multimesh.set_instance_transform(i,Transform3D(Basis(Vector3.BACK,-velocity.angle()),at))
		suspended.multimesh.set_instance_color(i,color)
