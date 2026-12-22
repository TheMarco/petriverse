extends SceneTree
## Isolated engine diagnostic. No game materials, lens code, animation scripts
## or preferences. Both frames should show the same white bind-pose silhouette.
func _initialize() -> void:
	root.unfocusable = true
	call_deferred("probe")

func probe() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	if out.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	root.size = Vector2i(640,640)
	root.content_scale_size = root.size
	RenderingServer.set_default_clear_color(Color.BLACK)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 11.
	camera.position.z = 10.
	root.add_child(camera)
	var body: Node3D = load("res://assets/specimens/phage.glb").instantiate()
	body.rotation.x = PI*.5
	root.add_child(body)
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var parts := body.find_children("*","MeshInstance3D",true,false)
	var coverage: Array[int] = []
	for mode in ["bound","detached"]:
		for part in parts:
			part.material_override = white
			part.custom_aabb = AABB(Vector3.ONE*-6.,Vector3.ONE*12.)
			if mode=="detached": part.skeleton = NodePath()
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var frame := body.get_viewport().get_texture().get_image()
		var pixels := 0
		for y in range(0,640,2):
			for x in range(0,640,2):
				if frame.get_pixel(x,y).v>.4: pixels+=1
		coverage.append(pixels)
		if frame.save_png(out.path_join(mode+".png"))!=OK:
			quit(1)
			return
	print("NATIVE SKIN ",DisplayServer.get_name()," ",RenderingServer.get_current_rendering_method()," ",parts.size()," parts. Samples [bound, detached] ",coverage)
	body.queue_free()
	camera.queue_free()
	await process_frame
	quit(0 if coverage[0]>100 and coverage[1]>100 else 1)
