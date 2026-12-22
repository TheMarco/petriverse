extends SceneTree
## Paired replay of the same wake history through both backends. This test
## requires the native library. fluid_dynamics.gd also runs on script-only builds.
const Fluid = preload("res://scripts/fluid_field.gd")
const MAX_ERROR := 0.001 # Dish pixels, or dish pixels per second.
var velocity_error := 0.0
var offset_error := 0.0
var solved := 0
var mismatches := 0
var native_usec := 0
var script_usec := 0

func _initialize() -> void:
	if not Fluid.native_available():
		printerr("NATIVE WATER requires the water GDExtension")
		quit(1)
		return
	var native := Fluid.new()
	var reference := Fluid.new()
	reference.native_enabled = false
	for dish in 3:
		var center := Vector2(640.0+12.0*dish,450.0-8.0*dish)
		native.reset(center,392.0-dish*5.0,73+dish)
		reference.reset(center,392.0-dish*5.0,73+dish)
		if native.native_solver==null or reference.native_solver!=null:
			printerr("NATIVE WATER did not select different backends")
			quit(1)
			return
		for frame in 150:
			if frame%19==0:
				var from := center+Vector2.from_angle(frame*.21)*246.0
				for field in [native,reference]:
					field.stroke(from,from+Vector2(77.0,14.0))
			reference.sources.clear()
			for k in (0 if frame<12 else 22):
				var at := center+Vector2.from_angle(k*2.39+frame*.017)*245.0
				reference.sources.append(Vector4(at.x,at.y,7.0*sin(k) if k<2 else 0.0,11.0*cos(k)))
			native.sources = reference.sources
			var dt: float = [1.0/60.0,1.0/144.0,1.0/30.0][dish]
			var previous := reference.clock
			var start := Time.get_ticks_usec()
			reference.step(dt)
			var middle := Time.get_ticks_usec()
			native.step(dt)
			var end := Time.get_ticks_usec()
			if previous!=reference.clock:
				solved += 1
				script_usec += middle-start
				native_usec += end-middle
				compare_fields(native,reference)
			if frame==76:
				# Cross-load the same snapshot. A different seed forces the
				# extension to take the restored phase from the script each step.
				var saved := reference.snapshot()
				native.reset(center,392.0-dish*5.0,501)
				reference.reset(center,392.0-dish*5.0,501)
				native.restore(saved)
				reference.restore(saved)
				compare_fields(native,reference)
	if solved==0 or mismatches>0 or velocity_error>MAX_ERROR or offset_error>MAX_ERROR:
		printerr("NATIVE WATER parity failed ",mismatches," mismatches, peak errors ",velocity_error," ",offset_error)
		quit(1)
		return
	print("NATIVE WATER ",JSON.stringify({"solves":solved,"max_velocity_error":velocity_error,"max_offset_error":offset_error,"script_ms":script_usec/(1000.0*solved),"native_ms":native_usec/(1000.0*solved),"debug":OS.is_debug_build(),"engine":Engine.get_version_info().hash}))
	quit()

func compare_fields(a: RefCounted,b: RefCounted) -> void:
	if a.native_solver==null or a.clock!=b.clock or a.accumulator!=b.accumulator or a.revision!=b.revision:
		mismatches += 1
	for i in Fluid.COUNT:
		if not a.velocity[i].is_finite() or not a.transport[i].is_finite():
			mismatches += 1
			continue
		velocity_error = maxf(velocity_error,a.velocity[i].distance_to(b.velocity[i]))
		offset_error = maxf(offset_error,a.transport[i].distance_to(b.transport[i]))
