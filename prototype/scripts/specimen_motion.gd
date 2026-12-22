extends RefCounted
## Sample Blender actions on the simulation clock. The native skin test drew
## blank surfaces in the offscreen macOS Compatibility build. Present the
## same weights, inverse bind matrices and shape deltas directly to the lens.
const MAX_BONES := 24
var player: AnimationPlayer
var skeleton: Skeleton3D
var poses := PackedVector4Array()
var offsets: Array[Transform3D] = []
var joints: Array[int] = []
var parts: Array[ShaderMaterial] = []
var shapes := {}
var subject := ""
var active := ""
var preview := ""
var preview_time := 0.
var special := ""
var lag := 0.0
var velocity := 0.0
var last_time := -1.0
var flexible := PackedInt32Array()
var last_clip := ""
var last_phase := -1.0
var source_meshes: Array[ArrayMesh] = []

# Shared bind geometry, local pose uniforms. An imported mesh owns its converted
# surface only for as long as the original resource is resident.
static func lens_mesh(mesh: ArrayMesh) -> ArrayMesh:
	if mesh.has_meta("lens_mesh"): return mesh.get_meta("lens_mesh")
	var result := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var fmt := (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		arrays[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array(Array(arrays[Mesh.ARRAY_BONES]))
		arrays[Mesh.ARRAY_CUSTOM1] = arrays[Mesh.ARRAY_WEIGHTS]
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		var keys := mesh.surface_get_blend_shape_arrays(i)
		for j in mini(2, keys.size()):
			var delta: PackedVector3Array = keys[j][Mesh.ARRAY_VERTEX]
			if mesh.blend_shape_mode==Mesh.BLEND_SHAPE_MODE_NORMALIZED:
				var basis: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				for k in delta.size(): delta[k]-=basis[k]
			arrays[Mesh.ARRAY_CUSTOM2+j] = delta.to_byte_array().to_float32_array()
			fmt |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << (Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT if j==0 else Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},fmt)
	result.custom_aabb = mesh.get_aabb().grow(1.8)
	mesh.set_meta("lens_mesh",result)
	return result

func bind(body: Node3D, id: String) -> void:
	subject = id
	var rigs := body.find_children("*","Skeleton3D",true,false)
	if rigs.is_empty(): return
	skeleton = rigs[0]
	player = body.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	poses.resize(MAX_BONES*3)
	for m in body.find_children("*","MeshInstance3D",true,false):
		var skin: Skin = m.skin
		if skin==null: continue
		if offsets.is_empty():
			assert(skin.get_bind_count()<=MAX_BONES)
			for i in skin.get_bind_count():
				var bone := skeleton.find_bone(skin.get_bind_name(i)) if not skin.get_bind_name(i).is_empty() else skin.get_bind_bone(i)
				assert(bone>=0)
				joints.append(bone)
				offsets.append(skin.get_bind_pose(i))
		var dye: ShaderMaterial = m.material_override
		dye.set_shader_parameter("skinned",true)
		parts.append(dye)
		for i in m.get_blend_shape_count():
			var name: String = m.mesh.get_blend_shape_name(i)
			if not shapes.has(name): shapes[name] = []
			shapes[name].append([dye,"shape_a" if i==0 else "shape_b"])
		source_meshes.append(m.mesh)
		m.skeleton = NodePath()
		m.mesh = lens_mesh(m.mesh)
	for name in shapes:
		if name!="Crumple": special = "Dock" if name=="Contract" else name
	for bone in skeleton.get_bone_count():
		var name := skeleton.get_bone_name(bone)
		if name.begins_with("Tip") or name.begins_with("Grip") or name in ["Tail3","Tail4"]:
			flexible.append(bone)
	sample("Idle",0.)

func morph(name: String, amount: float) -> void:
	if not shapes.has(name): return
	for binding in shapes[name]:
		binding[0].set_shader_parameter(binding[1],amount)

func sample(clip: String, fraction: float) -> void:
	if player==null: return
	var key := subject+"_"+clip
	if not player.has_animation(key): return
	if active!=clip:
		active = clip
		player.play(key)
	var ratio := clampf(fraction,0.,1.)
	player.seek(ratio*player.get_animation(key).length,true)
	# Secondary motion is additive on this frame's authored joint pose. Only
	# distal bones receive the impulse, so the capture origin cannot drift.
	for bone in flexible:
		var rest := skeleton.get_bone_pose_rotation(bone)
		skeleton.set_bone_pose_rotation(bone,rest*Quaternion(Vector3.FORWARD,lag))
	for i in offsets.size():
		var t := skeleton.get_bone_global_pose(joints[i])*offsets[i]
		var b := t.basis.transposed()
		poses[i*3] = Vector4(b.x.x,b.x.y,b.x.z,t.origin.x)
		poses[i*3+1] = Vector4(b.y.x,b.y.y,b.y.z,t.origin.y)
		poses[i*3+2] = Vector4(b.z.x,b.z.y,b.z.z,t.origin.z)
	for dye in parts: dye.set_shader_parameter("joints",poses)
	var collapse := smoothstep(0.,1.,ratio) if clip in ["Capture","Die"] else .26*sin(PI*ratio) if clip=="Recoil" else 0.
	var volume := smoothstep(0.,1.,ratio) if clip==special else .85*sin(PI*ratio) if clip=="Feed" else 0.
	morph("Crumple",collapse)
	morph("Contract" if subject=="phage" else special,volume)

func drive(time: float, movement: float, clip: String, phase: float, flow: float) -> void:
	if player==null: return
	if clip=="Special": clip = special
	if clip.is_empty(): clip = "Swim"
	if movement<=0.:
		# Keep informative static poses but never play idle loops or recoil.
		lag = 0.
		velocity = 0.
		if phase<0. or clip in ["Recoil","Strike","Feed","Capture","Die"]:
			clip = "Idle"
			phase = 0.
		else:
			phase = 1. if phase>=.5 else 0.
	var dt := clampf(time-last_time,0.,.1) if last_time>=0. else 0.
	last_time = time
	if phase<0.:
		var key := subject+"_"+clip
		if not player.has_animation(key): return
		phase = fposmod(time/player.get_animation(key).length,1.)
	if dt==0. and clip==last_clip and phase==last_phase: return
	last_clip = clip
	last_phase = phase
	# Semi-implicit damped spring, bounded steps for slow rendering and pauses.
	var target := clampf(flow,-1.,1.)*.24*movement
	while dt>.00001:
		var step := minf(dt,1./90.)
		velocity += ((target-lag)*112.-velocity*13.)*step
		lag = clampf(lag+velocity*step,-.32,.32)
		dt -= step
	sample(clip,phase)

func next_preview(time: float, still: bool) -> String:
	var order := [special,"Swim","Feed","Strike","Recoil","Capture","Die","Idle",""]
	var index := (order.find(preview)+1)%order.size()
	while order[index]!="" and not player.has_animation(subject+"_"+order[index]):
		index = (index+1)%order.size()
	preview = order[index]
	preview_time = time
	if still:
		sample("Idle" if preview.is_empty() else preview,.85 if preview==special or preview in ["Capture","Die"] else .36)
	return preview if not preview.is_empty() else "Automatic"

func inspect(time: float) -> void:
	if player==null: return
	if not preview.is_empty():
		var length := player.get_animation(subject+"_"+preview).length
		var progress := fposmod((time-preview_time)/length,1.)
		if preview in [special,"Capture","Die"]:
			progress = .5-.5*cos((time-preview_time)*PI/maxf(.8,length))
		drive(time,1.,preview,progress,0.)
		return
	var t := fposmod(time,8.)
	var clip := "Swim"
	var phase := -1.
	if t<2.:
		clip = "Idle"
	elif t>=3.5 and t<6.5:
		clip = "Special"
		phase = smoothstep(3.5,4.7,t)*(1.-smoothstep(5.1,6.5,t))
	elif t>=6.5:
		clip = "Strike" if subject in ["phage","copper","shellback","prism_hunter","amber_nautilus","cyst"] else "Feed"
		phase = (t-6.5)/1.5
	drive(time,1.,clip,phase,0.)
