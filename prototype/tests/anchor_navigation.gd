extends SceneTree
## Headless fixture for the keyboard anchor-navigation helper. Exercises the
## real selection/nudge/commit APIs through a live game instance: no full
## suite, no artifact captures.

const Nav = preload("res://scripts/anchor_navigation.gd")
const Main = preload("res://scripts/main.gd")
const Run = preload("res://scripts/run_controller.gd")
const Geometry = preload("res://scripts/loop_geometry.gd")

class FocusCanvas:
	extends Node2D
	var nav: RefCounted
	var game: Node2D
	func _draw() -> void:
		if nav != null and game != null:
			nav.draw(self, game)

var game: Node2D
var nav: RefCounted
var checks := 0
var failures: Array[String] = []

func _initialize() -> void:
	call_deferred("exercise")

func expect(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures.append(label)
		printerr("FAIL: ", label)

func press(code: Key) -> bool:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return nav.handle(game, event)

func send_key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._unhandled_input(event)

func exercise() -> void:
	nav = Nav.new()
	expect(nav.enabled, "Navigation enabled by default")
	game = Main.new()
	game.audio_enabled = false
	game.save_records = false
	game.preferences_enabled = false
	game.pause_on_focus_loss = false
	game.journey_path = "/tmp/petri-keys-nav-unused.cfg"
	game.journey_profile.path = "/tmp/petri-keys-nav-profile.cfg"
	root.add_child(game)
	game.set_process(false)
	game.set_physics_process(false)
	game.set_process_unhandled_input(false)
	game.run.fixed_seed = 73
	game.new_journey("wanderer")
	game.run.begin_encounter()
	var run = game.run
	run.enemies.clear()
	run.phages.reset()

	# Guards: echo, unrelated keys, disabled helper, open menus.
	var echo := InputEventKey.new()
	echo.keycode = KEY_RIGHT
	echo.pressed = true
	echo.echo = true
	expect(not nav.handle(game, echo), "Echo events never hijack")
	expect(not press(KEY_Q), "Unrelated keys pass through")
	nav.enabled = false
	expect(not press(KEY_RIGHT), "Disabled helper handles nothing")
	nav.enabled = true
	game.settings_open = true
	expect(not press(KEY_RIGHT), "Open menus keep arrow keys")
	expect(not press(KEY_ENTER), "Open menus keep Enter")
	game.settings_open = false

	# Focus movement among ready anchors.
	expect(press(KEY_RIGHT), "Arrow claims focus movement")
	expect(nav.focus_id >= 0 and run.is_ready(nav.focus_id), "Focus lands on a ready anchor")
	expect(press(KEY_DOWN), "Second arrow also handled")
	expect(nav.focus_id >= 0 and run.is_ready(nav.focus_id), "Focus stays on ready anchors")

	# Loop start at a known-ready anchor, then a failed start assigns nothing.
	var s0 := -1
	for id in run.board.anchors.size():
		if run.is_ready(id):
			s0 = id
			break
	expect(s0 >= 0, "A ready anchor exists")
	nav.focus_id = s0
	expect(press(KEY_ENTER), "Enter starts at the focused anchor")
	expect(run.selection.active, "Selection activates on a ready start")
	expect(press(KEY_ESCAPE), "Escape cancels the open loop")
	expect(not run.selection.active, "Loop cancelled")
	expect(nav.focus_id < 0, "Escape resets the focus ring")
	var busy: int = (s0 + 1) % run.board.anchors.size()
	run.cells[busy].spend(5.0)
	nav.focus_id = busy
	expect(press(KEY_ENTER), "Enter on a busy anchor is consumed")
	expect(not run.selection.active, "Failed start assigns no active loop")
	run.cells[busy].step(5.0)

	# Extend, back up, close, and commit through the real APIs.
	nav.focus_id = s0
	expect(press(KEY_ENTER), "Enter restarts the loop")
	var legal: Array = run.selection.legal_next()
	expect(not legal.is_empty(), "Legal extensions exist")
	nav.focus_id = int(legal[0])
	expect(press(KEY_ENTER), "Enter extends to a legal anchor")
	expect(run.selection.path.size() == 2, "Loop grows by one vertex")
	expect(press(KEY_BACKSPACE), "Backspace undoes the vertex")
	expect(run.selection.path.size() == 1 and run.selection.active, "Undo keeps one vertex active")
	nav.focus_id = int(run.selection.legal_next()[0])
	expect(press(KEY_ENTER), "Enter regrows the vertex")
	var walked := false
	for id in run.selection.legal_next():
		var trial: Array = run.selection.path.duplicate()
		trial.append(id)
		if Geometry.capture_valid(trial, run.board, Callable(run, "is_ready"), run.selection.max_vertices):
			nav.focus_id = int(id)
			walked = true
			break
	expect(walked, "A closable third vertex exists")
	expect(press(KEY_ENTER), "Enter adds the third vertex")
	nav.focus_id = s0
	expect(press(KEY_ENTER), "Enter on START closes")
	expect(run.selection.closed, "Loop closes for commit")
	expect(press(KEY_ENTER), "Enter on a closed loop commits")
	expect(not run.selection.active, "Commit releases the loop")
	expect(not press(KEY_ESCAPE), "Idle Escape passes through to menus")
	expect(not press(KEY_BACKSPACE), "Idle Backspace passes through")

	# Nudge: nothing to cycle with no targets, then arm/aim/commit a real cyst.
	expect(not press(KEY_N), "N with no targets passes through")
	var triangle: Vector2 = (run.board.anchors[0] + run.board.anchors[8] + run.board.anchors[9]) / 3.0
	var cyst = run.Harvest.Organism.new(9003, "cyst", triangle, Vector2.ZERO, 2.0)
	cyst.age = 5.0
	run.enemies.append(cyst)
	expect(press(KEY_N), "N arms a nudgeable cyst")
	expect(run.nudge.target_id == 9003, "N targets the cyst")
	expect(press(KEY_RIGHT), "Arrows aim the armed nudge")
	expect(run.nudge.aim.length() > 0.0, "Aim vector grows")
	expect(press(KEY_ENTER), "Enter commits the aimed nudge")
	expect(run.nudge.target_id < 0 and run.nudge.cooldown > 0.0, "Release starts the push and cooldown")

	# Reset and dish-coordinate draw smoke test.
	nav.reset()
	expect(nav.focus_id < 0, "Reset clears focus")
	nav.focus_id = s0
	var canvas := FocusCanvas.new()
	canvas.nav = nav
	canvas.game = game
	root.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	expect(is_instance_valid(canvas), "Focus ring draws without errors")
	canvas.queue_free()

	# The first journey must also be completable via the game's actual key handler.
	game.new_journey("wanderer")
	game.run.begin_encounter()
	for route in [run.Lesson.SMALL,run.Lesson.WIDE]:
		for id in route+[route[0]]:
			send_key(KEY_G)
			expect(game.navigation.focus_id==id,"Guide key finds the next lesson cell")
			send_key(KEY_ENTER)
		expect(run.selection.closed,"Keyboard returns to the start")
		send_key(KEY_ENTER)
		for i in 900: run.step(1.0/60)
	expect(run.harvest.nourishment==9 and run.state==Run.EVOLVE,"A keyboard-only opening completes both meals")
	game.queue_free()
	await process_frame
	print("ANCHOR NAVIGATION: %d checks; %d failures" % [checks, failures.size()])
	quit(0 if failures.is_empty() else 1)
