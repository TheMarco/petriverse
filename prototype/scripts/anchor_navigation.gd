extends RefCounted
## Keyboard focus-ring navigation for dish anchors (loop drawing) and nudge targets.
##
## Controls (all geometry is in dish coordinates; the caller draws inside its
## dish transform so comfort zoom never skews input or the ring):
## - Arrow keys: move the focus ring directionally among ready anchors. While a
##   nudge is armed, arrows aim the push instead.
## - Enter: start the loop at the focused anchor, extend it, back up, or close
##   it on START (mirrors selection.visit); Enter on a closed loop commits
##   through game.commit_selection().
## - N: cycle nudgeable cyst/phage targets, then aim with arrows and commit
##   with Enter through game.commit_nudge().
## - Backspace: undo the last loop vertex (or disarm an aimed nudge).
## - Escape: cancel the loop/nudge and reset the focus ring.
##
const AIM_STEP := 12.0
const FOCUS_MIN_ALIGN := 0.35

var enabled: bool = true
var focus_id := -1
var nudge_armed := false


func reset() -> void:
	focus_id = -1
	nudge_armed = false


func handle(game: Node2D, event: InputEventKey) -> bool:
	if not enabled:
		return false
	if event == null or not event.pressed or event.echo:
		return false
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return false
	match event.keycode:
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, \
		KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_ESCAPE, KEY_N, KEY_G:
			pass
		_:
			return false
	if game == null:
		return false
	var run = game.get("run")
	if run == null:
		return false
	if str(run.get("state")) != "active":
		return false
	if _modal_open(game):
		return false
	match event.keycode:
		KEY_G:
			if not run.Lesson.active(run) or run.lesson_step not in [0,2] or nudge_armed: return false
			var route: Array = run.Lesson.route(run)
			var path: Array = run.selection.path
			if path!=route.slice(0,path.size()):
				game.toast = "Backtrack to the numbered path, or cancel with Escape"
				game.toast_time = 2.0
			else:
				focus_id = route[path.size()%route.size()]
			return true
		KEY_LEFT:
			return _arrow(game, run, Vector2.LEFT)
		KEY_RIGHT:
			return _arrow(game, run, Vector2.RIGHT)
		KEY_UP:
			return _arrow(game, run, Vector2.UP)
		KEY_DOWN:
			return _arrow(game, run, Vector2.DOWN)
		KEY_ENTER, KEY_KP_ENTER:
			return _confirm(game, run)
		KEY_BACKSPACE:
			return _undo(run)
		KEY_ESCAPE:
			return _cancel(run)
		KEY_N:
			return _cycle_nudge(game, run)
	return false


func draw(canvas: CanvasItem, game: Node2D) -> void:
	if not enabled or canvas == null or game == null:
		return
	var run = game.get("run")
	if run == null or str(run.get("state")) != "active":
		return
	var anchors = run.board.anchors
	if anchors == null or anchors.size() == 0:
		return
	var width := 3.0 if bool(game.get("large_text")) else 2.0
	var nudge = run.nudge
	if nudge_armed and nudge != null and int(nudge.get("target_id")) >= 0:
		_draw_nudge(canvas, run, width)
		return
	if focus_id < 0 or focus_id >= anchors.size():
		return
	var center: Vector2 = anchors[focus_id]
	var radius := float(run.board.hit_radius) + 6.0
	var color := Color(0.55, 0.92, 0.88, 0.9)
	var sel = run.selection
	if sel != null and bool(sel.get("active")):
		var legal: Array = sel.legal_next()
		if legal.has(focus_id):
			color = Color(0.62, 1.0, 0.75, 0.95)
		var path: Array = sel.path
		if path.size() > 0 and focus_id == int(path[0]) and bool(sel.call("can_close")):
			color = Color(1.0, 0.9, 0.55, 0.95)
	canvas.draw_arc(center, radius, 0.0, TAU, 48, color, width, true)
	for i in 4:
		var direction := Vector2.from_angle(TAU * float(i) / 4.0 + PI / 4.0)
		canvas.draw_line(center + direction * (radius - 5.0), center + direction * (radius + 5.0), color, width, true)


func _modal_open(game: Node2D) -> bool:
	for flag in ["settings_open", "journal_open", "help_open", "home_pond_open", "comparisons_open"]:
		if bool(game.get(flag)):
			return true
	var pending = game.get("pending_new_colony")
	if pending != null and str(pending) != "":
		return true
	var reveal = game.get("evolution_reveal")
	if reveal != null and (reveal as CanvasItem).visible:
		return true
	var cinema = game.get("creature_cinema")
	if cinema != null and bool(cinema.get("active")):
		return true
	var hud = game.get("hud")
	if hud != null and hud.has_method("renaming") and bool(hud.call("renaming")):
		return true
	return false


func _ensure_focus(run) -> void:
	var anchors = run.board.anchors
	if focus_id >= 0 and focus_id < anchors.size() and run.is_ready(focus_id):
		return
	focus_id = -1
	var center: Vector2 = run.board.center
	var best := -1
	var best_distance := INF
	for id in anchors.size():
		if not run.is_ready(id):
			continue
		var distance: float = anchors[id].distance_squared_to(center)
		if distance < best_distance:
			best_distance = distance
			best = id
	focus_id = best


func _arrow(game: Node2D, run, direction: Vector2) -> bool:
	var nudge = run.nudge
	if nudge_armed:
		if nudge == null or int(nudge.get("target_id")) < 0:
			nudge_armed = false
		else:
			var aim_at: Vector2 = nudge.pointer_origin + nudge.aim + direction * AIM_STEP
			nudge.point(aim_at)
			game.set("last_pointer", nudge.pointer_origin + nudge.aim)
			return true
	var anchors = run.board.anchors
	if anchors == null or anchors.size() == 0:
		return false
	_ensure_focus(run)
	if focus_id < 0: return true
	var current := focus_id
	var origin: Vector2 = anchors[current]
	var best := -1
	var best_score := INF
	for id in anchors.size():
		if id == current or not run.is_ready(id):
			continue
		var step: Vector2 = anchors[id] - origin
		if step.length() < 0.001:
			continue
		var align := step.normalized().dot(direction)
		if align < FOCUS_MIN_ALIGN:
			continue
		var score := step.length() / (0.25 + align)
		if score < best_score:
			best_score = score
			best = id
	if best < 0:
		return true
	focus_id = best
	return true


func _confirm(game: Node2D, run) -> bool:
	var nudge = run.nudge
	if nudge_armed:
		if nudge == null or int(nudge.get("target_id")) < 0:
			nudge_armed = false
		else:
			var at: Vector2 = nudge.pointer_origin + nudge.aim
			game.set("last_pointer", at)
			game.call("commit_nudge", at)
			nudge_armed = false
			return true
	var sel = run.selection
	if sel == null:
		return false
	if bool(sel.get("closed")):
		game.call("commit_selection")
		return true
	if not sel.active and run.Lesson.accept_practice(run): return true
	if focus_id < 0: return false
	if not run.is_ready(focus_id): return true
	if not bool(sel.get("active")):
		sel.start(run.board.anchors[focus_id])
	else:
		sel.visit(focus_id)
	return true


func _undo(run) -> bool:
	var nudge = run.nudge
	if nudge_armed:
		if nudge != null:
			nudge.cancel()
		nudge_armed = false
		return true
	var sel = run.selection
	if sel == null or not bool(sel.get("active")):
		return false
	var path: Array = sel.path
	if sel.closed:
		sel.visit(path[-1])
	elif path.size() >= 2:
		sel.visit(path[path.size() - 2])
	else:
		sel.cancel()
	return true


func _cancel(run) -> bool:
	var sel = run.selection
	var engaged := nudge_armed
	if sel != null and bool(sel.get("active")):
		engaged = true
	if not engaged:
		return false
	if sel != null:
		sel.cancel()
	if nudge_armed and run.nudge != null:
		run.nudge.cancel()
	reset()
	return true


func _cycle_nudge(game: Node2D, run) -> bool:
	var sel = run.selection
	if sel != null and bool(sel.get("active")):
		return false
	var nudge = run.nudge
	if nudge == null or float(nudge.get("cooldown")) > 0.0:
		return false
	var bodies := _nudge_bodies(run)
	if bodies.is_empty():
		return false
	var current_id := int(nudge.get("target_id"))
	var start := 0
	for i in bodies.size():
		if bodies[i].id == current_id:
			start = (i + 1) % bodies.size()
			break
	for k in bodies.size():
		var body = bodies[(start + k) % bodies.size()]
		if nudge.pick(run,body.nucleus)==body and nudge.begin(run, body.nucleus):
			nudge_armed = true
			game.set("last_pointer", body.nucleus)
			return true
	return false


func _nudge_bodies(run) -> Array:
	var out: Array = []
	var nudge = run.nudge
	if nudge == null:
		return out
	var pool: Array = []
	pool.append_array(run.enemies)
	var phages = run.get("phages")
	if phages != null:
		var clusters = phages.get("clusters")
		if clusters != null:
			pool.append_array(clusters)
	for body in pool:
		if body != null and nudge.eligible(body):
			out.append(body)
	out.sort_custom(func(a, b): return a.id < b.id)
	return out


func _draw_nudge(canvas: CanvasItem, run, width: float) -> void:
	var nudge = run.nudge
	var body = nudge.call("target", run)
	if body == null:
		return
	var start: Vector2 = body.nucleus
	var aim: Vector2 = nudge.displacement(run)
	var color := Color(1.0, 0.85, 0.5, 0.95)
	canvas.draw_arc(start, 20.0, 0.0, TAU, 40, color, width, true)
	if aim.length() < 0.5:
		return
	var tip := start + aim
	canvas.draw_line(start, tip, color, width, true)
	var direction := aim.normalized()
	var side := Vector2(-direction.y, direction.x)
	canvas.draw_line(tip, tip - direction * 10.0 + side * 5.0, color, width, true)
	canvas.draw_line(tip, tip - direction * 10.0 - side * 5.0, color, width, true)
