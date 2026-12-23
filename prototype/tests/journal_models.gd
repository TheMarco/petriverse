extends SceneTree
## Verify the film subject, inspection model and Light portrait agree for every entry.
const Main = preload("res://scripts/main.gd")
const Lens = preload("res://scripts/specimen_view.gd")
var failures: Array[String] = []

func _initialize() -> void:
	root.unfocusable = true
	call_deferred("exercise")

func exercise() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("The Journal model check needs an offscreen GPU renderer.")
		quit(1)
		return
	var game = Main.new()
	game.preferences_enabled = false
	game.save_records = false
	game.audio_enabled = false
	game.pause_on_focus_loss = false
	game.journey_profile.path = "/tmp/petriverse-model-check-profile.cfg"
	game.journey_path = "/tmp/petriverse-model-check-run.cfg"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.new_journey("wanderer")
	game.run.begin_encounter()
	game.visual_options.models = true
	var cinema = game.creature_cinema
	cinema.set_process(false)
	var count := 0
	for id in cinema.entries():
		game.visual_quality = 1
		if not cinema.present(id,true):
			failures.append("Cannot open "+id)
			continue
		var subject := Lens.model_for(id)
		var scope = cinema.film.microscope
		var found := false
		for actor in scope.dish.actors.values():
			var lens = actor.rig
			if lens.subject==subject and lens.specimen!=null and lens.is_visible_in_tree():
				found = true
				break
		if not found: failures.append("Film model "+id)
		# The two alternate shells keep their own meshes after the first hit.
		var body = cinema.film.subject
		if body.kind in ["shellback","conjoined"]:
			if body.kind=="shellback": body.health = 1
			else: body.pattern_time = 8.
			scope.sync()
			for sprite in scope.enemies[body.id].get_meta("lobes"):
				var lens = sprite.get_meta("lens",null)
				if lens==null or lens.subject!=subject:
					failures.append("Changed body "+id)
				elif body.kind=="shellback":
					if not lens.dyes.any(func(dye): return dye.get_shader_parameter("armored") and dye.get_shader_parameter("aperture")==1.0):
						failures.append("Broken shell "+id)
				elif lens.dyes[0].get_shader_parameter("breathing")>=0.0:
					failures.append("Lobe contraction "+id)
		if id in ["divider","drifter","grazer","amoeba","parasite"]:
			var expected := "Feed"
			match id:
				"divider":
					body.age = 18.
					expected = "Divide"
				"drifter": body.hunt_time = 2.5
				"grazer": body.action_clock = 1.8
				"amoeba":
					body.phase = "reaching"
					body.reach_age = 1.3
					expected = "Engulf"
				"parasite":
					body.action_clock = 3.
					expected = "Strike"
			scope.sync()
			var acting := false
			for actor in scope.dish.actors.values():
				var lens = actor.rig
				if lens!=null and lens.subject==subject and lens.motion!=null and lens.motion.active==expected:
					acting = true
			if not acting: failures.append("Film action "+id+" / "+expected)
		game.reduced_motion = id=="phage"
		cinema.inspect()
		var view = cinema.portrait
		if not cinema.inspect_button.visible or view.subject!=subject or view.rig==null:
			failures.append("Interactive model "+id)
		if (id in ["twinspore","conjoined"])!=(view.pair!=null):
			failures.append("Paired anatomy "+id)
		if view.motion!=null:
			cinema.cycle_motion()
			view._process(.32)
			if not cinema.motion_button.visible or view.motion.active!=view.motion.special: failures.append("Preview "+id)
			if view.still and view.is_processing(): failures.append("Automatic movement in static inspection")
			var seen := [view.motion.active]
			for i in view.motion.player.get_animation_list().size()-1:
				cinema.cycle_motion()
				view._process(.14)
				if view.motion.active in seen: failures.append("Duplicate preview "+id)
				seen.append(view.motion.active)
			cinema.cycle_motion()
			if view.motion.preview!="": failures.append("Cannot return to automatic preview "+id)
		await process_frame
		cinema.inspect()
		game.reduced_motion = false
		game.visual_quality = 0
		cinema.inspect()
		if cinema.motion_button.visible or view.stage!=null or view.texture==null or view.texture.resource_path!="res://assets/specimens/"+subject+".png":
			failures.append("Light portrait "+id)
		cinema.dismiss()
		if view.stage!=null or game.run.state!=game.Run.ACTIVE: failures.append("Resume "+id)
		await process_frame
		count+=1
	print("JOURNAL MODELS ",count," films, inspections and Light portraits. Failures ",failures)
	game.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
