extends "res://tests/harvest_visual.gd"
const Save = preload("res://scripts/journey_save.gd")

func trace(path: Array) -> void:
	mouse(screen_point(game.run.board.anchors[path[0]]), true)
	var previous: Vector2 = screen_point(game.run.board.anchors[path[0]])
	for id in path.slice(1) + [path[0]]:
		drag(previous, screen_point(game.run.board.anchors[id]))
		previous = screen_point(game.run.board.anchors[id])
	mouse(previous, false)

func screen_point(point: Vector2) -> Vector2:
	return point * game.dish_scale() + game.dish_offset()

func advance(seconds: float) -> void:
	for i in ceili(seconds*60):
		game.run.step(1.0/60.0)
		game._process(1.0/60.0)

func await_lesson_step(expected: int) -> void:
	var frames := 0
	while game.run.lesson_step != expected and frames < 600:
		advance(1.0/60.0)
		frames += 1
	expect(game.run.lesson_step == expected, "Lesson reaches step %d after actual cell recovery" % expected)

func await_evolution_controls() -> void:
	var frames := 0
	while (not game.run.evolution_ready() or game.round_result_showing()) and frames < 600:
		advance(1.0/60.0)
		frames += 1
	expect(game.run.evolution_ready() and not game.round_result_showing(), "Evolution becomes actionable after digestion and result reveal")

func exercise() -> void:
	game = Main.new()
	game.audio_enabled = false
	game.save_records = false
	game.preferences_enabled = false
	game.pause_on_focus_loss = false
	game.journey_path = "/tmp/microverse-onboarding-no-save.cfg"
	game.journey_profile.path = "/tmp/microverse-onboarding-no-profile.cfg"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	root.content_scale_size = Vector2i(1280,900)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.size = Vector2i(1280,900)
	RenderingServer.render_loop_enabled = false
	await capture("onboarding-home")
	expect(game.hud.new_button.visible and not game.hud.colony_buttons[0].visible, "One new-journey action; starting traits are optional")
	mouse(game.hud.advanced_button.get_rect().get_center(),true)
	mouse(game.hud.advanced_button.get_rect().get_center(),false)
	await refresh()
	expect(game.hud.colony_buttons[0].visible and not game.hud.new_button.visible, "Advanced colonies remain accessible")
	game.hud.toggle_advanced()
	mouse(game.hud.new_button.get_rect().get_center(),true)
	mouse(game.hud.new_button.get_rect().get_center(),false)
	await refresh()
	expect(game.run.state == Run.BRIEF and game.run.lesson_step == 0, "New journey starts with the ordinary colony and a playable lesson")
	key(KEY_ENTER)
	advance(2)
	await capture("onboarding-small-loop")
	var run = game.run
	var anchors: PackedVector2Array = run.board.anchors.duplicate()
	advance(35)
	expect(run.stage_elapsed == 0 and run.enemies.size() == 3 and run.state == Run.ACTIVE, "Thinking does not expire food or run the lesson timer")
	expect(run.board.anchors[0] == anchors[0] and run.board.anchors[8] == anchors[8], "Lesson targets remain stable while the rest of the dish drifts")
	trace(run.Lesson.SMALL)
	expect(run.lesson_step == 1 and run.biomass == 3 and not run.is_ready(0), "Real mouse small capture starts actual recovery and earns 3 food")
	var snapshot := Save.capture(run)
	var restored := Run.new(true,81,true,true)
	expect(Save.restore(restored,snapshot) and restored.lesson_step == 1, "Save preserves the recovery teaching step")
	var remaining: float = restored.cells.map(func(cell): return cell.remaining).max()
	restored.step(remaining + 0.05)
	expect(restored.lesson_step == 2 and restored.enemies.size() == 6, "Resumed lesson advances to the wide capture")
	restored.dispose()
	await_lesson_step(2)
	await capture("onboarding-wide-loop")
	expect(run.lesson_step == 2 and run.enemies.size() == 6, "Second teaching situation supplies two food clusters")
	trace(run.Lesson.WIDE)
	expect(run.lesson_step == 3 and run.biomass == 9, "Six-cell capture collects both clusters using real geometry")
	await_lesson_step(4)
	await_evolution_controls()
	await capture("onboarding-first-upgrade")
	expect(run.state == Run.EVOLVE and run.offered_mutations == ["fission","elastic"], "Both captures and recovery precede the two understandable upgrades")
	expect(game.hud.cards[0].guided_choice and game.hud.cards[1].visible and not game.hud.cards[2].visible, "Only the two taught choices appear, with animated examples")
	expect(game.hud.cards[0].cost == 6 and game.hud.cards[0].balance == 9, "Upgrade shows the actual cost and food balance")
	expect(game.hud.repair_button.disabled and game.hud.repair_button.text.contains("healthy"), "Full health explains why repair is unavailable")
	for card in game.hud.cards:
		card.set_process(false)
		card.demo_time = 0.0
	await capture("onboarding-upgrade-ready")
	var before: Image
	if DisplayServer.get_name() != "headless":
		before = root.get_texture().get_image().get_region(Rect2i(276,322,350,115))
	for card in game.hud.cards:
		card.demo_time = 2.4
	await capture("onboarding-upgrade-digesting")
	if before != null:
		var after := root.get_texture().get_image().get_region(Rect2i(276,322,350,115))
		expect(before.get_data() != after.get_data(), "Animated example visibly changes from tracing cells to digesting")
	var old := Save.capture(run)
	old.run.erase("lesson_step")
	old.run.erase("lesson_nodes")
	old.run.offered_mutations = ["fission","elastic","symbiosis"]
	var migrated := Run.new(true,81,true,true)
	expect(Save.restore(migrated,old) and migrated.offered_mutations == ["fission","elastic"], "Existing first-choice saves receive the new pair without replaying progress")
	migrated.dispose()
	game.large_text = true
	game.reduced_motion = true
	await capture("onboarding-upgrade-large-text")
	key(KEY_1)
	await refresh()
	expect(run.stage_index == 1 and run.biomass == 3 and run.mutations == ["fission"], "Chosen benefit costs 6, persists, and advances the journey")
	key(KEY_ENTER)
	key(KEY_ENTER)
	await refresh()
	expect(run.state == Run.ACTIVE, "Evolution reveal and next briefing remain playable")
	run.selection.start(run.board.anchors[0])
	run.selection.visit(16)
	expect(run.selection.path == [0,16], "Formerly disconnected cells can connect")
	expect(run.selection.rejection_reason.is_empty(), "Free connections do not display a false restriction")
	run.selection.visit(8)
	expect(run.selection.rejection_reason.is_empty(), "Valid movement has no rejection feedback")
	run.selection.cancel()
	run.cells[8].remaining = 1
	run.selection.start(run.board.anchors[0])
	run.selection.visit(8)
	expect(run.selection.rejection_reason.contains("busy"), "Recovering cells explain why they cannot connect")
	expect(game.JourneyHud.Guidance.next_action(run).title == "Cell is digesting", "Recovery feedback includes the live remaining time")
	run.cells[8].remaining = 0
	expect(game.JourneyHud.Guidance.next_action(run).title != "Cell is digesting", "Recovery feedback clears when the cell is ready")
	# A partial meal must not silently award missing food or skip a teaching step.
	game.new_journey("wanderer")
	run.begin_encounter()
	run.enemies[1].origin = run.board.anchors[20]
	run.enemies[1].nucleus = run.enemies[1].origin
	run.enemies[2].origin = run.board.anchors[21]
	run.enemies[2].nucleus = run.enemies[2].origin
	trace(run.Lesson.SMALL)
	expect(run.lesson_step == 0 and run.biomass == 1, "Partial meal earns only real food and leaves the teaching situation active")
	# Real practice time never pays Flow, including split or oversized loops.
	game.new_journey("wanderer")
	run.begin_encounter()
	trace(run.Lesson.WIDE)
	advance(6)
	expect(run.Lesson.practice(run) and run.biomass == 3, "Oversized triangle exercise banks only three")
	trace(run.Lesson.SMALL)
	advance(6)
	expect(run.lesson_step == 2 and run.biomass == 3, "Repeating the demonstration pays nothing")
	trace(run.Lesson.SMALL)
	trace([1,2,10])
	advance(6)
	expect(run.Lesson.practice(run) and run.biomass == 9 and run.harvest.best_flow == 0, "Split meal becomes explicit unscored practice")
	var saved_practice := Save.capture(run)
	expect(Save.restore(run, saved_practice) and run.Lesson.practice(run), "Free practice survives resume")
	key(KEY_ENTER)
	advance(0.2)
	expect(run.state == Run.EVOLVE and run.biomass == 9 and run.score == 375, "Skip practice for the same fixed nine-item award")
	# Click mode teaches the identical loop and closing gesture.
	game.new_journey("wanderer")
	run.begin_encounter()
	game.click_mode = true
	await refresh()
	for id in run.Lesson.SMALL + [run.Lesson.SMALL[0]]:
		mouse(screen_point(run.board.anchors[id]),true)
		mouse(screen_point(run.board.anchors[id]),false)
	key(KEY_ENTER)
	expect(run.lesson_step == 1 and run.biomass == 3, "Click input completes the same lesson without requiring a drag")
	game.return_home()
	game.resume_journey()
	expect(run.state == Run.PAUSED and run.lesson_step == 1, "Return home and Continue preserve the unfinished lesson")
	var rng := RandomNumberGenerator.new()
	for i in 20:
		var offers: Array = run.Mutations.journey_offers(["fission"],rng,false)
		expect(not offers.has("symbiosis") and not offers.has("enzyme") and not offers.has("residual"), "Defense upgrades wait until the defense encounter is taught")
	game.queue_free()
	await process_frame
	print("ONBOARDING: %d checks; %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
