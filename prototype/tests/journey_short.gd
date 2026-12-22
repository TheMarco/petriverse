extends "res://tests/showcase_capture.gd"
## Native 24 fps footage. The rescued token in the final shot must be the
## pearl from the second encounter. All files are local to this capture.
const FPS := 24

func frames(count: int, record: bool = true) -> void:
	for i in count:
		game.run.step(1.0/FPS)
		game._process(1.0/FPS)
		if record and not "--probe" in OS.get_cmdline_user_args():
			var photo := await photograph()
			var path := out.path_join("frame-%04d.jpg" % shots)
			check(photo.save_jpg(path,.97)==OK,"Cannot save "+path)
			shots += 1

# Drive the same handlers without mixing the desktop's mouse motion into a take.
func mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.pressed = pressed
	event.button_index = MOUSE_BUTTON_LEFT
	game._unhandled_input(event)

func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.relative = to-from
	event.position = to
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	game._unhandled_input(event)

func loop(path: Array) -> void:
	var anchors = game.run.board.anchors
	var from: Vector2 = anchors[path[0]]
	mouse(from,true)
	for id in path.slice(1)+[path[0]]:
		var start := from
		for i in 13:
			var to: Vector2 = start.lerp(game.run.board.anchors[id],smoothstep(0,12,i))
			drag(from,to)
			from = to
			await frames(1)
	await frames(14)
	mouse(from,false)
	await frames(38)

func exercise() -> void:
	root.unfocusable = true
	game = Main.new()
	game.audio_enabled = false
	game.visual_options.models = "--models" in OS.get_cmdline_user_args()
	game.save_records = false
	game.preferences_enabled = false
	game.pause_on_focus_loss = false
	game.journey_profile.path = out.path_join("residents.cfg")
	game.journey_path = out.path_join("journey.cfg")
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.set_process(false)
	game.set_physics_process(false)
	game.run.fixed_seed = 73
	root.content_scale_size = Vector2i(1280,900)
	root.size = Vector2i(1280,900)
	RenderingServer.render_loop_enabled = false
	await frames(72)
	game.new_journey("wanderer")
	var run = game.run
	run.begin_encounter()
	await frames(36,false)
	await frames(16)
	await loop(run.Lesson.SMALL)
	check(run.harvest.nourishment==3,"Food has to be earned by the real gesture")
	if run.harvest.nourishment!=3: return
	print("MEAL ",shots)
	goto_stage(1)
	game.reset_presentation()
	run.begin_encounter()
	await frames(120,false)
	var pearl = run.enemies.filter(func(e): return e.kind=="spore")[0]
	var path: Array = []
	# Choose a triangle with room for a swept pointer and a drifting pearl.
	var best := 0.0
	for a in run.board.anchors.size():
		for b in range(a+1,run.board.anchors.size()):
			for c in range(b+1,run.board.anchors.size()):
				var trial := [a,b,c]
				var poly = run.Geometry.polygon_for(trial,run.board.anchors)
				if not run.Geometry.contains(pearl.nucleus,poly) or run.Geometry.touches_mother(poly,run.board.center,run.board.mother_radius): continue
				var clearance := INF
				for i in 3:
					clearance = minf(clearance,run.Geometry.distance_to_segment(pearl.nucleus,poly[i],poly[(i+1)%3]))
					for j in run.board.anchors.size():
						if j!=trial[i] and j!=trial[(i+1)%3] and run.Geometry.distance_to_segment(run.board.anchors[j],poly[i],poly[(i+1)%3])<38: clearance = 0
				if clearance>best:
					path = trial
					best = clearance
	print("Pearl ",path," clearance ",best)
	check(not path.is_empty(),"Missing pearl route")
	if path.is_empty(): return
	await frames(18)
	await loop(path)
	check(run.rescued_specimens.size()==1,"No pearl in the loop")
	if run.rescued_specimens.is_empty(): return
	print("RESCUE ",shots)
	game.journey_profile.observe(run)
	var token: String = run.rescued_specimens[0].token
	game.journey_profile.rename_resident(token,"Pip")
	game.return_home()
	await frames(6,false)
	check(game.home_pond.selected_record().get("token","")==token,"Wrong resident")
	await frames(92)
	print("RESIDENT ",shots," ",token)
	if not "--probe" in OS.get_cmdline_user_args():
		check(game.home_pond.selected_record().get("loop",[]).size()==3,"Resident did not keep the rescue triangle")
		game.hud.printing = true
		game.hud.refresh()
		game._process(0)
		await capture("postcard")
		game.hud.printing = false
	game.queue_free()
	await process_frame
	quit()
