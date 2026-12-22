extends SceneTree
## Exercise imported deformation at a fixed camera angle and constant shader clock.
const Lens = preload("res://scripts/specimen_view.gd")
var failures: Array[String] = []

func _initialize() -> void:
	root.unfocusable = true
	call_deferred("check_collection")

func check_collection() -> void:
	var out := ""
	var ids: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		else: ids.append(arg)
	if out.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	if ids.is_empty():
		var entries: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creature_films.json"))
		ids.assign(entries.keys())
		ids.append_array(["mother","cell","centric","ciliate","pennate","pond_amoeba"])
	root.size = Vector2i(640,640)
	root.content_scale_size = root.size
	RenderingServer.set_default_clear_color(Color("071922"))
	var view := Lens.new()
	root.add_child(view)
	view.size = Vector2(root.size)
	var clips := 0
	var bones := 0
	for id in ids:
		var key := Lens.model_for(id)
		view.present(key,2,false)
		view.set_process(false)
		var rigs := view.specimen.find_children("*","Skeleton3D",true,false)
		var players := view.specimen.find_children("*","AnimationPlayer",true,false)
		if rigs.size()!=1 or players.size()!=1:
			failures.append(key+" missing rig or player")
			continue
		var skeleton: Skeleton3D = rigs[0]
		var player: AnimationPlayer = players[0]
		var shapes = view.motion.shapes
		var names := player.get_animation_list()
		if ids.size()==1: print("CLIPS ",names," SHAPES ",shapes.keys())
		clips+=names.size()
		bones+=skeleton.get_bone_count()
		if shapes.is_empty() or names.size()<5 or skeleton.get_bone_count()<4:
			failures.append(key+" incomplete anatomy")
		var controller = view.motion
		for item in names:
			var clip: String = str(item).trim_prefix(key+"_")
			controller.sample(clip,.41)
			if controller.active!=clip: failures.append("Could not play "+str(item))
		controller.drive(1.,1.,"Swim",-1.,1.)
		controller.drive(1.09,1.,"Swim",-1.,1.)
		if controller.lag<=0.: failures.append("No response to flow "+key)
		var frozen := PackedVector4Array(controller.poses)
		controller.drive(1.09,1.,"Swim",-1.,1.)
		if controller.poses!=frozen: failures.append("Changed while paused "+key)
		controller.drive(1.2,0.,"Swim",-1.,1.)
		if controller.lag!=0. or controller.active!="Idle": failures.append("Reduced motion "+key)
		var previous: Image
		for i in 2:
			var clip := key+("_Idle" if i==0 else "_Dock" if key=="phage" else "_Capture")
			if not player.has_animation(clip):
				failures.append("Missing "+clip)
				break
			view.motion.sample(clip.trim_prefix(key+"_"),float(i))
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := view.get_viewport().get_texture().get_image()
			var filled := 0
			for x in range(0,640,8):
				for y in range(0,640,8):
					if shot.get_pixel(x,y).v>.2: filled+=1
			if filled<30: failures.append("Blank body "+key)
			if previous:
				var diff := 0
				for x in range(0,640,5):
					for y in range(0,640,5):
						if absf(previous.get_pixel(x,y).v-shot.get_pixel(x,y).v)>.05: diff+=1
				if diff<32: failures.append(key+" frozen silhouette")
			if shot.save_png(out.path_join("%s-%d.png"%[key,i]))!=OK: failures.append("Write "+key)
			previous = shot
		view.clear()
	print("MOTION TEST ",ids.size()," subjects ",bones," bones ",clips," clips, failures ",failures)
	view.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
