extends "res://tests/showcase_capture.gd"
## Compare art on the same frame. Gameplay time is frozen between each pair.
func exercise() -> void:
	root.unfocusable = true
	root.content_scale_size = Vector2i(1280,900)
	root.size = root.content_scale_size
	game = Main.new()
	game.audio_enabled = false
	game.save_records = false
	game.preferences_enabled = false
	game.pause_on_focus_loss = false
	game.journey_path = out.path_join("journey.cfg")
	game.journey_profile.path = out.path_join("profile.cfg")
	root.add_child(game)
	game.set_process_unhandled_input(false)
	game.set_process(false)
	game.set_physics_process(false)
	game.run.fixed_seed = 73
	game.new_journey("wanderer")
	check(game.visual_options.models,"Fresh journeys enable the shallow dish")
	var run = game.run
	RenderingServer.render_loop_enabled = false
	for entry in [[3,"bacterium"],[4,"bellwether"],[9,"regent"]]:
		var kind: String = entry[1]
		run.route_position = entry[0]
		run.stage_index = run.route_plan[entry[0]].stage
		run.start_stage()
		game.reset_presentation()
		await advance(.4,4)
		run.begin_encounter()
		await advance(8.0 if kind=="bacterium" else 4.0)
		check(run.state==run.ACTIVE,"Comparison must stay in play")
		if kind=="bellwether":
			run.mutations = ["fission"]
			run.integrity = maxi(1,run.max_integrity-1)
			run.mother_damage.reset_from_integrity(run.integrity)
		var body = run.enemies.filter(func(e): return e.kind==kind)[0]
		var sprite: Sprite2D = game.microscope.enemies[body.id].get_meta("lobes")[0]
		var source := sprite.texture
		var uv: Vector2 = sprite.material.get_shader_parameter("nucleus_uv")
		var at: Vector2 = body.nucleus
		print(kind," ",at,"  ",uv)
		for live in [false,true]:
			game.visual_options.models = live
			game.microscope.sync()
			await capture(kind+("-3d" if live else "-original"))
			check(game.microscope.bed_index==(run.stage_index/4 if live else -1),"Habitat follows art switch")
			check(sprite.has_meta("lens")==live,"Lens lifecycle")
			var mother = game.microscope.mother
			check(mother.has_meta("lens")==live,"Mother lens lifecycle")
			if live:
				var dish = game.microscope.dish
				check(dish!=null and dish.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"Overhead camera")
				var cells := {}
				for actor in dish.actors.values():
					check(actor.rig.get_world_3d()==dish.stage.world_3d,"All rigs share the water column")
					var depth: float = actor.position.z
					if actor.plankton:
						check(depth>=-13. and depth<=-9.,"Plankton depth")
					elif actor.rig.subject=="phage":
						check(depth>=5. and depth<=7.,"Phage depth")
					else:
						check(absf(depth)<=dish.TRAVEL,"Shallow swimming band")
					if actor.rig.subject=="cell": cells[actor.rig] = depth
				check(cells.size()>=game.microscope.cells.filter(func(c): return c.visible).size(),"Independent cell rigs")
				check(cells.values().max()-cells.values().min()>1.,"Cell depth variation")
				for resident in game.microscope.pond.specimens:
					if not resident.visible: continue
					var species = game.microscope.pond.PLANKTON[resident.get_meta("kind")]
					check(resident.has_meta("lens") and resident.get_meta("lens").subject==species,"Pond resident "+species)
				if kind=="bellwether":
					var bell = sprite.get_meta("lens")
					check(bell.motion.active=="Inhale" and bell.dyes[0].get_shader_parameter("breathing")<-.13,"Bellwether folds its 3D rim on the inhale")
				check(mother.get_meta("lens").skin==mother.texture,"Growth branch texture")
				check(mother.position.distance_to(run.board.center)<1 and is_equal_approx(mother.texture.get_width()*mother.scale.x,120.0),"Mother registration")
				check(sprite.get_meta("lens").skin==source,"Original pigmentation")
			var pivot := sprite.get_rect().position+uv*sprite.texture.get_size()
			check(sprite.to_global(pivot).distance_to(at)<.05 and at==body.nucleus,"Target drifted")
			if live:
				var lens = sprite.get_meta("lens")
				var dish = game.microscope.dish
				check(dish.board_point(lens).distance_to(at)<.05,"3D nucleus registration")
				var depth: float = lens.global_position.z
				var time: float = game.visual_time
				game.visual_time += 1.
				game.microscope.sync()
				check(not is_equal_approx(lens.global_position.z,depth) and absf(lens.global_position.z)<=dish.TRAVEL,"Live Z motion")
				check(dish.board_point(lens).distance_to(at)<.05 and at==body.nucleus,"Swim must preserve the target")
				game.visual_time = time
				game.microscope.sync()
		if kind=="bacterium":
			var dish = game.microscope.dish
			dish.magnify(true,at)
			await capture("loupe")
			check(dish.loupe.camera.get_world_3d()==dish.camera.get_world_3d(),"The loupe sees the same swimmers")
			check(dish.loupe.camera.global_basis.z.y<-.4 and dish.board_point(sprite.get_meta("lens")).distance_to(at)<.05,"Only the loupe tilts")
			dish.magnify(false)
			check(dish.loupe==null,"The extra camera is released with the key")
			var cinema = game.creature_cinema
			check(cinema.present(kind,true),"Cannot open the Copper film")
			cinema.advance(1.0)
			var stopped_at: float = cinema.film.elapsed
			cinema.inspect()
			var image := await capture("inspect")
			# The first GPU frame must include Copper, even before a second
			# viewport update. The empty film background has no amber pixels.
			var amber := 0
			for y in range(150,650,8):
				for x in range(140,1140,8):
					var color := image.get_pixel(x,y)
					if color.r>.38 and color.r>color.b*1.15: amber += 1
			check(amber>100,"Blank 3D portrait on the first frame")
			check(cinema.portrait.rig!=null and cinema.film.elapsed==stopped_at,"Inspection must freeze the film clock")
			var first_angle: float = cinema.portrait.rig.rotation.y
			key(KEY_A)
			check(cinema.portrait.motion.preview=="Inflate","Motion key previews Copper inflation")
			key(KEY_RIGHT)
			check(cinema.portrait.rig.rotation.y!=first_angle,"Arrow keys must turn the model")
			cinema.inspect()
			check(cinema.portrait.stage==null and cinema.film.elapsed==stopped_at,"Returning to film must release the lens and preserve its place")
			cinema.dismiss()
			check(run.state==Run.ACTIVE,"A film from play must return to the dish")
		if kind=="bellwether":
			game.reduced_motion = true
			game.high_contrast = true
			game.microscope.sync()
			await capture("still-high-contrast")
			var still = sprite.get_meta("lens")
			var pose: Transform3D = still.global_transform
			game.visual_time += 2.
			game.microscope.sync()
			check(still.global_transform.is_equal_approx(pose),"Reduced motion freezes rocking and Z drift")
			check(not game.microscope.water_tracers.suspended.visible,"Reduced motion hides suspended particles")
			game.visual_time -= 2.
			game.high_contrast = false
			game.reduced_motion = false
		if kind=="regent":
			body.open_remaining = 13.0
			body.gate_ids.clear()
			game.microscope.sync()
			await capture("regent-open")
			var field = game.microscope.field.material
			check(field.get_shader_parameter("tide_lean")>.9,"Rightward tide")
			run.stage_elapsed = 17.8
			game.microscope.sync()
			check(field.get_shader_parameter("tide_lean")<-.9,"Reeds anticipate reversal")
			game.reduced_motion = true
			game.microscope.sync()
			check(field.get_shader_parameter("tide_lean")==0.0,"Static reeds with reduced motion")
			game.reduced_motion = false
		game.visual_quality = 0
		game.microscope.sync()
		check(game.microscope.dish==null and not sprite.has_meta("lens") and sprite.texture==source,"Light mode must release the viewport and restore the original")
		game.visual_quality = 2
		game.visual_options.models = false
	goto_stage(8)
	game.reset_presentation()
	run.begin_encounter()
	game.visual_options.models = true
	await advance(1.0,12)
	check(game.microscope.bed_index==2,"Blue Deep must use the suspended colonies")
	await capture("blue-deep")
	# A real loss card must leave room for its saved loop and the retry action.
	run.harvest.last_loop = {"path":run.Geometry.polygon_for([0,8,9],run.board.anchors),
		"points":[run.board.anchors[0].lerp(run.board.anchors[8],.5)],"kinds":["cyst"],"danger":run.board.center}
	run.harvest.loss_title = "The mother was eaten."
	run.harvest.loss_reason = "A hunter reached the center and consumed her last organelle."
	run.state = Run.LOSS
	await advance(5.0,12)
	await capture("loss-memory")
	game.toggle_sound_settings()
	await advance(.4,4)
	await capture("settings")
	game.queue_free()
	await process_frame
	print("SPECIMEN COMPARISON: ",shots," frames captured")
	quit()
