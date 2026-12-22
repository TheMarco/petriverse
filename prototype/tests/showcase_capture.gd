extends SceneTree
## Native screenshots of every major screen for visual review.
## godot --path . --script res://tests/showcase_capture.gd -- --out=/absolute/dir [--light]
## Uses temporary save files; never reads or writes the player's journey.
const Main = preload("res://scripts/main.gd")
const Run = preload("res://scripts/run_controller.gd")
const Plan = preload("res://scripts/journey_plan.gd")
var game: Node2D
var out := "res://artifacts/showcase"
var shots := 0

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(out if out.is_absolute_path() else ProjectSettings.globalize_path(out))
	call_deferred("exercise")

func fail(msg: String) -> void:
	push_error("SHOWCASE_ASSUMPTION_FAILED: " + msg)
	quit(1)

func check(cond: bool, msg: String) -> void:
	if not cond:
		fail(msg)

func advance(seconds: float, steps: int = 0) -> void:
	# Real frames, so shaders, tweens and presentation clocks all move.
	var count := steps if steps > 0 else maxi(1, int(seconds * 30.0))
	for i in count:
		if game.run.state == Run.ACTIVE:
			game.run.step(seconds / count)
		game._process(seconds / count)
		# Explicit drawing keeps captures reliable when the window is covered.
		if i==count-1 or i%9==8:
			RenderingServer.force_draw(false)
			await process_frame

func photograph() -> Image:
	# The simulation is stepped by the fixture. Let the renderer submit a full
	# frame, including live specimen subviewports, before GPU readback.
	await process_frame
	RenderingServer.render_loop_enabled = true
	await RenderingServer.frame_post_draw
	RenderingServer.render_loop_enabled = false
	return game.get_viewport().get_texture().get_image()

func capture(name: String) -> Image:
	var photo := await photograph()
	var path := out.path_join("%02d-%s.png" % [shots, name])
	shots += 1
	check(photo.save_png(path)==OK,"Cannot save "+path)
	print("SHOT ", path)
	return photo

func mouse(at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)

func drag(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.relative = to - from
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(event, true)

## A clean two-food capture on any ready triangle, as a player would draw it.
func quick_capture(run: RefCounted, used: Array) -> void:
	for triangle in run.board.triangles:
		if triangle.all(func(id): return run.is_ready(id) and not used.has(id)):
			used.append_array(triangle)
			var center: Vector2 = (run.board.anchors[triangle[0]] + run.board.anchors[triangle[1]] + run.board.anchors[triangle[2]]) / 3.0
			for i in 2:
				run.next_enemy_id += 1
				run.enemies.append(run.Harvest.Organism.new(run.next_enemy_id, "food", center + Vector2(i * 8.0 - 4.0, 0), Vector2.ZERO, 0.0))
			run.selection.start(run.board.anchors[triangle[0]])
			run.selection.visit(triangle[1])
			run.selection.visit(triangle[2])
			run.selection.visit(triangle[0])
			run.release()
			return

## Real loop around a world point using nearby ready anchors.
func capture_point(run: RefCounted, at: Vector2) -> bool:
	var best: Array = []
	var best_d := 1e20
	for triangle in run.board.triangles:
		if not triangle.all(func(id): return run.is_ready(id)):
			continue
		var center: Vector2 = (run.board.anchors[triangle[0]] + run.board.anchors[triangle[1]] + run.board.anchors[triangle[2]]) / 3.0
		if not run.Geometry.contains(at,run.Geometry.polygon_for(triangle,run.board.anchors)): continue
		var d := center.distance_to(at)
		if d < best_d:
			best_d = d
			best = triangle
	if best.is_empty():
		return false
	run.selection.start(run.board.anchors[best[0]])
	run.selection.visit(best[1])
	run.selection.visit(best[2])
	run.selection.visit(best[0])
	run.release()
	return true

## Jump to the authored (non-generated) route entry for a stage, keeping
## route_position and stage_index in sync. Never lands on a boss.
func goto_stage(stage: int) -> Dictionary:
	var run = game.run
	check(not run.route_plan.is_empty(), "route plan empty before stage %d" % stage)
	var entry: Dictionary = {}
	for i in run.route_plan.size():
		var e: Dictionary = run.route_plan[i]
		if int(e.stage) == stage and not bool(e.get("generated", false)):
			entry = e
			run.route_position = i
			break
	check(not entry.is_empty(), "no authored route entry for stage %d" % stage)
	check(entry.mode != "boss", "stage %d unexpectedly a boss (%s)" % [stage, entry.name])
	var want: Dictionary = Plan.stage(stage)
	check(entry.name == want.name, "route/stage name mismatch at %d: %s vs %s" % [stage, entry.name, want.name])
	check(entry.mode == want.mode, "route/stage mode mismatch at %d: %s vs %s" % [stage, entry.mode, want.mode])
	run.stage_index = stage
	check(int(run.route_plan[run.route_position].stage) == run.stage_index, "route_position/stage_index out of sync")
	run.start_stage()
	check(run.stage_index == stage, "start_stage moved stage_index off %d" % stage)
	check(run.harvest.spec.name == entry.name and run.harvest.spec.mode == entry.mode, "harvest spec mismatch at stage %d" % stage)
	return entry

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)

func exercise() -> void:
	for file in ["/tmp/petriverse-showcase-journey.cfg", "/tmp/petriverse-showcase-profile.cfg"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	game = Main.new()
	game.audio_enabled = false
	game.save_records = false
	game.preferences_enabled = false
	game.pause_on_focus_loss = false
	game.journey_path = "/tmp/petriverse-showcase-journey.cfg"
	game.journey_profile.path = "/tmp/petriverse-showcase-profile.cfg"
	if "--light" in OS.get_cmdline_user_args():
		game.visual_quality = 0
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	root.content_scale_size = Vector2i(1280, 900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280, 900)
	RenderingServer.render_loop_enabled = false
	await advance(0.5)
	await capture("title-intro-0.5s")
	await advance(0.7)
	await capture("title-intro-1.2s")
	await advance(2.0)
	await capture("title")
	game.run.fixed_seed = 73
	game.request_new_journey("wanderer")
	await advance(0.6)
	await capture("brief")
	key(KEY_ENTER)
	await advance(1.5)
	await capture("lesson")
	var run = game.run
	check(run.route_plan.size() == 15, "expected 15-entry route, got %d" % run.route_plan.size())
	# Draw the lesson loop partway, then capture it with real input.
	var path: Array = run.Lesson.SMALL
	mouse(run.board.anchors[path[0]], true)
	var previous: Vector2 = run.board.anchors[path[0]]
	for id in path.slice(1):
		drag(previous, run.board.anchors[id])
		previous = run.board.anchors[id]
	await advance(0.3)
	await capture("drawing")
	drag(previous, run.board.anchors[path[0]])
	previous = run.board.anchors[path[0]]
	await advance(0.1)
	await capture("closed")
	mouse(previous, false)
	await advance(0.25, 8)
	await capture("capture-0.25s")
	await advance(0.6, 18)
	await capture("capture-0.85s")
	await advance(2.5)
	# Non-boss jumps only, through real authored route entries.
	for stage in [1, 4, 5, 9, 10]:
		var entry: Dictionary = goto_stage(stage)
		game.reset_presentation()
		await advance(0.4)
		if stage == 5:
			await capture("brief-stage-%02d" % stage)
		run.begin_encounter()
		check(run.state == Run.ACTIVE, "no active encounter at stage %d" % stage)
		await advance(0.9)
		await capture("card-stage-%02d" % run.stage_index)
		await advance(5.1)
		await capture("stage-%02d" % run.stage_index)
		if stage == 1:
			var pearl = run.enemies.filter(func(e): return e.kind=="spore")[0]
			check(capture_point(run,pearl.nucleus) and not run.rescued_specimens.is_empty(),"the pearl was not rescued")
			await advance(.6)
			await capture("first-rescue")
			var used: Array = []
			# A clean chain for the flow readout: no poison anywhere near.
			run.enemies = run.enemies.filter(func(body): return body.kind == "food")
			quick_capture(run, used)
			await advance(0.8)
			quick_capture(run, used)
			await advance(0.5, 12)
			await capture("flow-chain")
	for position in [3,7,11]:
		run.route_position = position
		run.stage_index = int(run.route_plan[position].stage)
		run.start_stage()
		game.reset_presentation()
		await advance(.6)
		if position==7: await capture("channel-choice")
		run.begin_encounter()
		await advance(8.0)
		await capture(["allies","channel","passage"][(position-3)/4])
		if position==3:
			game.creature_cinema.present("bacterium",true)
			game.creature_cinema.inspect()
			await capture("copper-closeup")
			game.creature_cinema.dismiss()
	# Pause menu.
	game.pause()
	await advance(0.1, 3)
	await capture("pause-entering")
	await advance(0.6)
	await capture("pause")
	game.pause()
	await advance(0.3)
	# Mother damage: a lethal-ish state for the danger presentation.
	run.integrity = 1
	await advance(1.0)
	await capture("low-health")
	# Loss.
	run.state = Run.LOSS
	run.harvest.loss_title = "The mother was eaten."
	run.harvest.loss_reason = "A hunter reached the mother."
	await advance(0.5)
	await capture("loss-reveal")
	await advance(3.2)
	await capture("loss")
	# Evolution through the real finish path on a proper non-boss stage.
	var espec: Dictionary = goto_stage(4)
	game.reset_presentation()
	run.begin_encounter()
	check(run.state == Run.ACTIVE, "evolution stage never went active")
	run.harvest.nourishment = int(espec.food)
	match String(espec.mode):
		"rescue":
			run.harvest.rescued = int(espec.target)
		"purify":
			run.harvest.purified = int(espec.target)
		"defend":
			run.harvest.defended = int(espec.target)
		"sectors":
			while run.harvest.visited.size() < int(espec.target):
				run.harvest.visited.append(100 + run.harvest.visited.size())
		"feed":
			pass
	run.bank_food(30)
	run.finish_journey_stage()
	check(run.state == Run.EVOLVE, "evolution stage did not reach EVOLVE (mode=%s)" % espec.mode)
	check(not run.offered_mutations.is_empty(), "no evolution offers at stage 4")
	await advance(2.0)
	await capture("pre-evolution")
	await advance(4.0)
	await capture("evolution")
	# Captures of the actual available choices: hover each offered card.
	check(game.hud.cards.size() >= run.offered_mutations.size(), "evolution cards missing")
	var hovered := 0
	for i in mini(game.hud.cards.size(), run.offered_mutations.size()):
		if game.hud.cards[i].visible:
			var hover := InputEventMouseMotion.new()
			hover.position = game.hud.cards[i].get_global_rect().get_center()
			root.push_input(hover, true)
			await advance(0.5)
			hovered += 1
	check(hovered > 0, "no evolution card could be hovered")
	await capture("evolution-hover")
	game.choose_evolution(0)
	check(run.mutations.size() == 1, "evolution choice did not apply")
	await advance(1.6)
	await capture("evolution-reveal")
	await advance(2.5)
	await capture("evolution-reveal-grown")
	game.evolution_reveal.toggle_inspection()
	await capture("mother-closeup")
	var lens = game.evolution_reveal.lens
	check(lens.visible and lens.texture!=null and (game.visual_quality==0 or lens.rig!=null),"Mother inspection did not load")
	game.evolution_reveal.dismiss()
	check(lens.stage==null,"Inspection must release the 3D viewport")
	await advance(0.4)
	# Real boss encounters from the route plan, windows actually open + charged.
	var boss_count := 0
	for position in run.route_plan.size():
		if run.route_plan[position].mode != "boss":
			continue
		boss_count += 1
		run.route_position = position
		run.stage_index = int(run.route_plan[position].stage)
		run.start_stage()
		check(run.stage_index == int(run.route_plan[position].stage), "boss stage sync failed")
		game.reset_presentation()
		game.feel.last_card_dish = Run.JourneyPlan.dish(run.stage_index).name
		run.begin_encounter()
		check(run.state == Run.ACTIVE, "boss encounter never went active")
		check(run.boss() != null, "no boss body spawned")
		await advance(1.0)
		await capture("boss-card-%02d" % run.stage_index)
		run.harvest.nourishment = 6
		var opened := false
		if int(run.boss().get("variant")) == 1:
			# Regent: break both wardens with real loop captures.
			for attempt in 40:
				var boss = run.boss()
				check(boss != null, "regent despawned mid-window")
				var gates: Array = boss.gate_ids.duplicate()
				for gid in gates:
					var guard = null
					for e in run.enemies:
						if e.id == gid:
							guard = e
							break
					if guard != null:
						capture_point(run, guard.nucleus)
						await advance(0.4, 4)
				await advance(0.5, 4)
				if game.feel.boss_open and run.harvest.nourishment >= 3 and run.boss() != null and run.boss().can_take_pulse():
					opened = true
					break
		else:
			for i in 60:
				await advance(0.5, 4)
				if game.feel.boss_open and run.harvest.nourishment >= 3 and run.boss() != null and run.boss().can_take_pulse():
					opened = true
					break
		check(opened, "boss window never opened+charged at stage %d" % run.stage_index)
		await advance(0.4)
		await capture("boss-window-%02d" % run.stage_index)
	check(boss_count == 3, "expected 3 bosses, found %d" % boss_count)
	# The end of a journey: the final boss falls, with residents for the pond.
	run.route_position = run.route_plan.size() - 1
	run.stage_index = int(run.route_plan[run.route_position].stage)
	check(run.route_plan[run.route_position].mode == "boss", "final route entry is not the boss")
	run.start_stage()
	game.reset_presentation()
	run.begin_encounter()
	await advance(0.5)
	check(not run.rescued_specimens.is_empty(),"no real resident for epilogue")
	run.stage_elapsed = 120.0
	run.finish_journey_stage()
	game.journey_profile.observe(run)
	check(run.state == Run.SUCCESS, "final boss did not end the journey")
	await advance(1.2)
	await capture("victory-reveal")
	await advance(3.0)
	await capture("epilogue")
	game.return_home()
	check(not game.journey_profile.residents.is_empty(), "home pond has no residents after journey")
	await advance(1.5)
	await capture("home-pond")
	game.toggle_home_pond()
	await advance(1.0)
	await capture("title-returning")
	game.toggle_help()
	await advance(0.5)
	await capture("help")
	game.toggle_help()
	game.toggle_journal()
	await advance(0.5)
	await capture("journal")
	game.toggle_journal()
	# Comfort layout: larger text reflows the dish to two thirds scale.
	game.large_text = true
	var centry: Dictionary = goto_stage(2)
	check(centry.mode != "boss", "comfort stage unexpectedly a boss")
	game.reset_presentation()
	await advance(0.6)
	await capture("comfort-brief")
	run.begin_encounter()
	await advance(4.0)
	var used: Array = []
	for triangle in run.board.triangles:
		if triangle.all(func(id): return run.is_ready(id)):
			used = triangle
			break
	if not used.is_empty():
		var center: Vector2 = (run.board.anchors[used[0]] + run.board.anchors[used[1]] + run.board.anchors[used[2]]) / 3.0
		run.enemies.append(run.Harvest.Organism.new(9000, "food", center, Vector2.ZERO, 0.0))
		run.enemies.append(run.Harvest.Organism.new(9001, "food", center + Vector2(8, 0), Vector2.ZERO, 0.0))
		run.selection.start(run.board.anchors[used[0]])
		run.selection.visit(used[1])
		run.selection.visit(used[2])
		run.selection.visit(used[0])
		run.release()
	await advance(0.3, 9)
	await capture("comfort-capture")
	game.readable_ui.toggle_hints()
	await advance(.15,4)
	check(game.dish_scale()>.7,"The larger dish must actually increase hit target size")
	var anchor: Vector2 = run.board.anchors[0]
	check(game.to_dish(anchor*game.dish_scale()+game.dish_offset()).is_equal_approx(anchor),"Larger dish mapping")
	await capture("comfort-expanded")
	game.toggle_sound_settings()
	await advance(.15,4)
	await capture("comfort-settings")
	game.toggle_sound_settings()
	game.large_text = false
	game.queue_free()
	await process_frame
	quit()
