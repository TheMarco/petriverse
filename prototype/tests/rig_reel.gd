extends SceneTree
## A fixed camera makes the deformation visible. Project actual bone endpoints
## from the posed Skeleton3D onto the smaller copy of the same viewport.
const Lens = preload("res://scripts/specimen_view.gd")
const UI = preload("res://scripts/ui_style.gd")
const SHOTS := [
	["phage","Silver phage","Dock","Six legs brace as the sheath shortens."],
	["copper","Copper bacterium","Swim","A wave travels down the flagella."],
	["amoeba","Amber amoeba","Engulf","The outer lobes reach around a meal."],
	["grazer","Fan grazer","Filter","The mouth opens to draw in food."],
	["ribbon_hunter","Ribbon hunter","Strike","The body curls into a short lunge."],
	["divider","Divider","Divide","The waist narrows before the split."],
	["regent","Glass Regent","Unseal","The plates lift away from the core."],
	["bellwether","Bellwether","Inhale","The combs fold inward with the current."]
]
const PERIOD := 96
var canvas: Control
var view: TextureRect
var guide: TextureRect
var lengths: Dictionary

func _initialize() -> void:
	root.unfocusable = true
	call_deferred("record")

func label(at: Vector2, height: int, font_size: int, ink: Color, text := "") -> Label:
	var node := Label.new()
	node.position = at
	node.size = Vector2(640,height)
	node.text = text
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font",UI.font(UI.MEDIUM,font_size>40))
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",ink)
	canvas.add_child(node)
	return node

func projected(p: Vector3) -> Vector2:
	return view.camera.unproject_position(p)*guide.size/Vector2(view.stage.size)

func skeleton_overlay(lines: Control) -> void:
	if view.motion==null or view.motion.skeleton==null: return
	var arm: Skeleton3D = view.motion.skeleton
	var joints: Dictionary = lengths[view.subject]
	for idx in arm.get_bone_count():
		var bone := arm.get_bone_name(idx)
		if bone=="Root": continue
		var pose := arm.global_transform*arm.get_bone_global_pose(idx)
		var base := projected(pose.origin)
		var tip := projected(pose*(Vector3.UP*float(joints[bone])))
		lines.draw_line(base,tip,Color("00161e"),6.,true)
		lines.draw_line(base,tip,UI.ACCENT,2.6,true)
		lines.draw_circle(tip,4.,UI.WARM,true,-1.,true)
		lines.draw_circle(base,5.4,UI.ON_ACCENT,true,-1.,true)
		lines.draw_circle(base,4.3,UI.INK,false,1.7,true)

func record() -> void:
	var out := ""
	var preview := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out=arg.trim_prefix("--out=")
		if arg=="--preview": preview=true
	if out.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	lengths = JSON.parse_string(FileAccess.get_file_as_string("res://tests/specimen_lengths.json"))
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	RenderingServer.set_default_clear_color(Color("05171e"))
	canvas = Control.new()
	root.add_child(canvas)
	canvas.size = root.size
	view = Lens.new()
	canvas.add_child(view)
	view.position = Vector2(746,24)
	view.size = Vector2(1100,1032)
	guide = TextureRect.new()
	guide.position = Vector2(127,393)
	guide.size = Vector2(495,464.4)
	guide.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	guide.self_modulate = Color(1,1,1,.36)
	canvas.add_child(guide)
	# Draw the lines on their own layer, unaffected by the dimmed tissue.
	var lines := Control.new()
	lines.position = guide.position
	canvas.add_child(lines)
	lines.draw.connect(skeleton_overlay.bind(lines))
	var index := label(Vector2(91,75),42,24,UI.ACCENT)
	var title := label(Vector2(85,150),97,68,UI.INK)
	var action := label(Vector2(90,256),53,36,UI.WARM)
	var note := label(Vector2(91,318),44,27,UI.INK)
	var data := label(Vector2(91,881),52,24,UI.MUTED)
	var bar := ColorRect.new()
	bar.color = UI.LINE_STRONG
	bar.position = Vector2(91,960)
	bar.size = Vector2(568,3)
	canvas.add_child(bar)
	var cursor := ColorRect.new()
	cursor.color = UI.ACCENT
	bar.add_child(cursor)
	var count := 0
	for scene in SHOTS.size():
		var item: Array = SHOTS[scene]
		var id: String = item[0]
		view.present(id,2,false)
		view.set_process(false)
		view.turn(Vector2.ZERO)
		view.rig.rotation = Vector3(-.25,-.40,.08) if id!="phage" else Vector3(-.36,.35,.04)
		var body = view.motion
		if not body.player.has_animation(id+"_"+item[2]):
			push_error("Missing action "+id)
			quit(1)
			return
		guide.texture = view.texture
		index.text = "PETRIVERSE      /      MOTION STUDIES           %02d   —   08"%(scene+1)
		title.text = item[1]
		action.text = item[2]
		note.text = item[3]
		data.text = "LIVE SKELETON       /       %d BONES       ·       %d CLIPS"%[body.skeleton.get_bone_count(),body.player.get_animation_list().size()]
		for frame in (1 if preview else PERIOD):
			var t := .48 if preview else float(frame)/(PERIOD-1)
			var phase := smoothstep(.07,.46,t)*(1.-smoothstep(.61,.94,t))
			if item[2]=="Swim": phase=fposmod(t*3.,1.)
			if item[2]=="Strike": phase=fposmod(t*2.+.35,1.)
			body.sample(item[2],phase)
			for dye in view.dyes:
				dye.set_shader_parameter("clock",t*4.)
				if id=="regent": dye.set_shader_parameter("aperture",phase)
				if id=="bellwether": dye.set_shader_parameter("breathing",-.14*phase)
			cursor.size=Vector2(568*t,3)
			lines.queue_redraw()
			canvas.modulate.a = 1. if preview else minf(smoothstep(-1,6,frame),smoothstep(-1,6,PERIOD-1-frame))
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := canvas.get_viewport().get_texture().get_image()
			if shot.save_jpg(out.path_join("frame-%04d.jpg"%count),.97)!=OK:
				quit(1)
				return
			count+=1
		print("STUDY ",id," ",item[2]," ",count)
		guide.texture = null
		view.clear()
	print("MOTION REEL ",count)
	quit()
