extends RefCounted
## The lab and the campaign share their exact water shapes. Keep the active
## cohort in the harvest so a retry or save never mixes two passages.
const Rules = preload("res://scripts/producer_lab_rules.gd")
const TRAVEL := 20.0

static func layout(run: RefCounted, sheltered: bool) -> Dictionary:
	return Rules.current_layout("shelter" if sheltered else "channel",run.board.center,run.run_seed)

static func arrange(run: RefCounted) -> void:
	var chart := layout(run,run.habitat_choice=="refuge")
	for kind in ["food","cyst"]:
		var bodies: Array = run.enemies.filter(func(e): return e.kind==kind)
		var sites: Array = chart.food if kind=="food" else chart.cysts
		for i in bodies.size():
			var body = bodies[i]
			if i>=sites.size():
				run.enemies.erase(body)
				continue
			body.story = chart.choice
			body.nucleus = sites[i]
			body.origin = sites[i]
			body.drift = Vector2.ZERO

static func flow(run: RefCounted, body: RefCounted, delta: float) -> void:
	var center: Vector2 = run.board.center
	var velocity := Rules.current_velocity(body.story,body.nucleus,center,run.stage_elapsed)
	var point: Vector2 = body.origin+velocity*delta
	if body.story=="channel" and point.x>center.x+285.0:
		point.x -= 570.0
	if Rules.inside_dish(point,center):
		body.origin = point

static func launch(run: RefCounted) -> void:
	var h = run.harvest
	h.passage = {"arrived":0, "rescued":0, "ids":[]}
	# Give the school an immediate pursuer. A nearby hunter diverts to
	# the brood, giving a short chance to capture predator and prey together.
	if run.stage_elapsed<.01:
		run.next_enemy_id += 1
		var hunter = run.Drifter.new(run.next_enemy_id,Rules.arc_point(run.board.center,.42)+Vector2(0,-46),5.4)
		run.enemies.append(hunter)
		run.discover("drifter")
	for i in Rules.BROOD_TOTAL:
		h.spawn_spore(run)
		var pearl = run.enemies[-1]
		pearl.story = "escort"
		pearl.drift = Vector2.ZERO
		pearl.origin = Rules.arc_point(run.board.center,i*0.14)
		pearl.nucleus = pearl.origin
		h.passage.ids.append(pearl.id)

static func advance(run: RefCounted) -> void:
	var h = run.harvest
	var cohort: Dictionary = h.passage
	var left := 0
	for pearl in run.enemies.duplicate():
		if pearl.story!="escort": continue
		var t: float = pearl.age/TRAVEL+cohort.ids.find(pearl.id)*0.14
		pearl.origin = Rules.arc_point(run.board.center,t)
		pearl.nucleus = pearl.origin
		if t<1.0:
			left += 1
			continue
		cohort.arrived += 1
		run.enemies.erase(pearl)
		run.rescued_specimens.append({"token":"%d:%d:%d" % [run.run_seed,run.stage_index,pearl.id],
			"form":pearl.form, "stage":run.stage_index, "encounter":run.encounter_index()+1,
			"rare":false, "story":"escort"})
		run.total_rescued += 1
		h.rescued += 1
		h.ecology.announce("A young pearl reached the shore")
	var safe: int = cohort.arrived+cohort.rescued
	if safe+left<Rules.BROOD_SAFE_NEEDED or (cohort.arrived==0 and left==0):
		# Nobody can reach the shore in this cohort. Give a new attempt
		# without resetting the food, damage or encounter clock.
		run.enemies = run.enemies.filter(func(e): return e.story!="escort")
		launch(run)
		h.ecology.announce("New brood · let at least one swim all the way")

static func pearl_site(run: RefCounted, preferred: Vector2) -> Vector2:
	# A thin triangle can contain a pearl but intercept a drag with its
	# opposite cell. Test each edge against the real swept pointer radius.
	var best := -INF
	var site := preferred
	var board = run.board
	for triangle in board.triangles:
		var points: PackedVector2Array = run.Geometry.polygon_for(triangle,board.anchors)
		if run.Geometry.touches_mother(points,board.center,board.mother_radius): continue
		var p: Vector2 = (points[0]+points[1]+points[2])/3.0
		if p.distance_to(board.center)>242: continue
		var margin := INF
		for i in 3:
			var a := points[i]
			var b := points[(i+1)%3]
			margin = minf(margin,run.Geometry.distance_to_segment(p,a,b))
			for id in board.anchors.size():
				if id in [triangle[i],triangle[(i+1)%3]]: continue
				if run.Geometry.distance_to_segment(board.anchors[id],a,b)<board.hit_radius+10:
					margin = -1
					break
		if margin<20: continue
		var score := minf(margin,48.0)*3.0-p.distance_to(preferred)*.32
		for body in run.enemies:
			if body.kind in ["cyst","spore"]:
				score -= maxf(0,100.0-p.distance_to(body.nucleus))*3.0
			if body.kind=="food" and body.nucleus.distance_to(p)<35: score -= 16
		for id in triangle:
			if not run.is_ready(id): score -= 22
		if score>best:
			best = score
			site = p
	return site
