extends SceneTree
## Photograph the same live 3D subviewport used by the Journal. No profile IO.
const View = preload("res://scripts/specimen_view.gd")
const UI = preload("res://scripts/ui_style.gd")
const TITLES := {"regent":"Glass Regent", "copper":"Copper bacterium", "bellwether":"Bellwether", "mother":"Mother"}
const COUNT := 96

func _initialize() -> void:
	root.unfocusable = true
	call_deferred("record")

func record() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	if out.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		push_error("Use a native renderer and supply -- --out=<folder>")
		quit(1)
		return
	root.content_scale_size = Vector2i(1280,900)
	root.size = root.content_scale_size
	RenderingServer.set_default_clear_color(Color("071a21"))
	var viewer := View.new()
	root.add_child(viewer)
	viewer.size = Vector2(1280,820)
	viewer.position = Vector2(0,8)
	var title := Label.new()
	title.size = Vector2(1280,54)
	title.position.y = 820
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font",UI.font(UI.MEDIUM))
	title.add_theme_font_size_override("font_size",24)
	title.add_theme_color_override("font_color",UI.ACCENT)
	root.add_child(title)
	var index := 0
	for id in TITLES:
		viewer.present(id,2,false)
		if viewer.rig==null:
			push_error("Missing 3D subject "+id)
			quit(1)
			return
		viewer.set_process(false)
		viewer.turn(Vector2.ZERO)
		title.text = TITLES[id]
		var camera := viewer.stage.get_camera_3d()
		var span := camera.size
		for f in COUNT:
			var u := float(f)/(COUNT-1)
			var angle := lerpf(-.7,2.89,smoothstep(-.08,1.08,u))
			viewer.rig.rotation = Vector3(-.26+.51*u,angle,.14*sin(u*PI*1.5))
			if id=="copper":
				viewer.rig.rotation = Vector3(angle,-.24+.57*u,.29-.44*u)
			camera.size = span*(1.0-.054*pow(sin(PI*u),2))
			viewer._process(1.0/24)
			await process_frame
			await RenderingServer.frame_post_draw
			var photo := viewer.get_viewport().get_texture().get_image()
			if photo.save_jpg(out.path_join("frame-%04d.jpg"%index),.985)!=OK:
				quit(1)
				return
			index+=1
		viewer.clear()
		print(id,"  ",index)
	quit()
