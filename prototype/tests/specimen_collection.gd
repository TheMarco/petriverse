extends SceneTree
## GPU contact sheets and transparent stills for the Light renderer.
const Lens = preload("res://scripts/specimen_view.gd")
var failures: Array[String] = []

func _initialize() -> void:
	root.unfocusable = true
	call_deferred("shoot")

func shoot() -> void:
	var out := ""
	var ids: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		else: ids.append(arg)
	if out.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("Supply an output directory and a GPU renderer.")
		quit(1)
		return
	if ids.is_empty():
		var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creature_films.json"))
		ids.assign(roster.keys())
		ids.append_array(["mother","cell"])
	root.size = Vector2i(768,768)
	root.content_scale_size = root.size
	root.transparent_bg = true
	var view := Lens.new()
	root.add_child(view)
	view.size = Vector2(root.size)
	var done := 0
	for id in ids:
		var subject := Lens.model_for(id)
		view.present(subject,2,false)
		if view.rig==null:
			failures.append("Missing mesh "+id)
			continue
		view.set_process(false)
		view.turn(Vector2.ZERO)
		var previous: Image
		for i in 3:
			view.rig.rotation = [Vector3(-.24,-.42,.1),Vector3(-.18,1.44,.11),Vector3(.34,2.87,-.23)][i]
			view._process(.45)
			await process_frame
			await RenderingServer.frame_post_draw
			var photo := view.get_viewport().get_texture().get_image()
			var occupied := 0
			var changed := 0
			for x in range(0,photo.get_width(),6):
				for y in range(0,photo.get_height(),6):
					var c := photo.get_pixel(x,y)
					if c.a>.06 and c.v>.09: occupied+=1
					if previous and absf(previous.get_pixel(x,y).v-c.v)>.06: changed+=1
			if occupied<80 or (i>0 and changed<60):
				failures.append("%s frame %d empty or frozen (%d, %d)"%[id,i,occupied,changed])
			if photo.save_png(out.path_join("%s-%d.png"%[subject,i]))!=OK: failures.append("Save "+subject)
			previous = photo
		view.clear()
		done+=1
	print("COLLECTION ",done," subjects, ",done*3," frames, ",failures)
	view.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
