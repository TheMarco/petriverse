extends "res://tests/journey_rules.gd"
## Campaign differences that must survive a save and preserve older recipes.

func visit(run: RefCounted, position: int, habitat: String = "bloom") -> void:
	run.route_position = position
	run.stage_index = int(run.route_plan[position].stage)
	run.start_stage()
	if run.Habitats.pending(run): run.Habitats.choose(run,habitat)
	run.begin_encounter()

func tick(run: RefCounted, seconds: float) -> void:
	for i in roundi(seconds*30): run.step(1.0/30.0)

func exercise() -> void:
	var distinct := true
	for seed_value in range(100):
		var route := Route.make(seed_value)
		for i in [3,7,11]:
			distinct = distinct and route[i].mode!=route[i-1].mode and route[i].mode!=route[i+1].mode
			distinct = distinct and (i==3 or route[i].families[0]!=route[i].families[1])
	expect(distinct,"100 seeds avoid adjacent duplicate goals and duplicate secondary families")
	var run := Run.new(true,73,true,true)
	run.long_journey = true
	run.restart()
	var clone := Run.new(true,241,true,true)
	visit(run,3)
	tick(run,8)
	var rod = run.enemies.filter(func(body): return body.kind=="bacterium")[0]
	var helper = run.phages.free_cluster()
	expect(rod.stored_food==1,"The first rod eats a real meal")
	expect(helper!=null and run.nudge.pick(run,helper.nucleus)==helper,"Helper is selectable away from blue cells")
	if helper!=null:
		run.nudge.begin(run,helper.nucleus)
		run.nudge.release(run,rod.nucleus)
		tick(run,2)
		expect(helper.host_id==rod.id,"Aimed push docks in the teaching encounter")
		tick(run,9)
		expect(run.enemies.any(func(e): return e.story=="phage_salvage"),"The tutorial burst releases the real food")
	visit(run,7)
	var chart = run.harvest.Passage.layout(run,false)
	var lane: Array = run.enemies.filter(func(e): return e.story=="channel" and e.kind=="food")
	expect(lane.size()==9 and lane[0].nucleus==chart.food[0],"Channel matches its nine-point forecast")
	tick(run,1)
	expect(lane[0].nucleus.x>chart.food[0].x+20,"The channel transports real food")
	expect(Save.restore(clone,Save.capture(run)) and clone.enemies[0].nucleus.is_equal_approx(run.enemies[0].nucleus),"Current resumes without reapplying the fork")
	visit(run,7,"refuge")
	expect(run.enemies.filter(func(e): return e.story=="shelter" and e.kind=="food").size()==9,"Eddies start with the same nine food")
	expect(run.harvest.visitor_at>0 and run.harvest.visitor_at<36,"The rare visitor can arrive before a quick clear")
	run.stage_elapsed = 190
	run.step(.5)
	expect(run.stage_elapsed>190,"The scoring par never stops the simulation")
	run.finish_journey_stage()
	expect(run.stage_bonus.swift==0,"Unused grace time awards no score")
	visit(run,11)
	var h = run.harvest
	expect(h.passage.ids.size()==3,"Three young enter the passage")
	h.nourishment = 14
	h.rescued = 3
	h.passage.rescued = 2
	h.check_completion(run)
	expect(run.state==run.ACTIVE,"Rescue alone cannot replace an arrival")
	run.enemies = run.enemies.filter(func(e): return e.story!="escort")
	h.Passage.advance(run)
	expect(h.passage.rescued==0 and h.passage.ids.size()==3,"A doomed cohort restarts without losing food")
	run.enemies = run.enemies.filter(func(e): return e.story=="escort")
	for body in run.enemies: body.age = 15
	h.Passage.advance(run)
	expect(h.passage.arrived==1 and run.total_rescued==1,"An actual arrival becomes a resident")
	expect(Save.restore(clone,Save.capture(run)) and clone.harvest.passage==h.passage,"Arrival and cohort survive resume")
	for body in clone.enemies: body.age = 19
	clone.harvest.Passage.advance(clone)
	clone.harvest.check_completion(clone)
	expect(clone.state==clone.EVOLVE and clone.total_rescued==2,"Two arrivals satisfy the rescue goal")
	visit(run,9)
	var boss = run.boss()
	run.enemies = run.enemies.filter(func(e): return e.kind!="warden")
	boss.gate_ids.clear()
	boss.open_remaining = 12
	boss.apply_pulse(1)
	tick(run,4.2)
	expect(run.harvest.fracture_supplied and boss.gate_ids.size()==2,"Hit one relocates the shields and supplies food")
	var food_count: int = run.enemies.filter(func(e): return e.kind=="food").size()
	expect(Save.restore(clone,Save.capture(run)),"Fracture is restorable")
	clone.harvest.ecology.spawn_gates(clone)
	expect(clone.enemies.filter(func(e): return e.kind=="food").size()==food_count,"Regrowth cannot duplicate the fracture bonus")
	for trait_id in ["fission","filter","feast","elastic","lure","enzyme"]: run.add_mutation(trait_id)
	run.finish_journey_stage()
	var previous: Array = run.mutations.duplicate()
	expect(run.can_exchange() and run.evolution_cost()==0 and not run.offered_mutations.is_empty(),"Full builds can exchange one trait at Glassgarden")
	if not run.offered_mutations.is_empty():
		var choice: String = run.offered_mutations[0]
		expect(run.choose_journey_evolution(choice) and run.mutations==previous.slice(0,5)+[choice],"Exchange preserves the first five traits and six-slot cap")
	var recipe: Array = run.route_plan.duplicate(true)
	for spec in recipe:
		for key in ["revision","current_fork","escort","par"]: spec.erase(key)
	run.route_plan = recipe
	visit(run,11)
	expect(run.harvest.passage.is_empty() and run.harvest.spec.mode=="rescue","Legacy recipes retain their original rescue behavior")
	run.dispose()
	clone.dispose()
	print("JOURNEY REVISION: %d checks; %d failures" % [checks,failures.size()])
	quit(0 if failures.is_empty() else 1)
