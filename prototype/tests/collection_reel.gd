extends SceneTree
## A reproducible tour of the Journal. Every subject uses the in-game shader.
const Lens = preload("res://scripts/specimen_view.gd")
const Mother = preload("res://scripts/mother_appearance.gd")
const UI = preload("res://scripts/ui_style.gd")
const CHAPTERS := [
	["Along the food chain","bacterium","phage","amoeba","drifter","grazer","shellback"],
	["A forest in miniature","food","fern_desmid","sundial_alga","spiral_alga","sieve_alga","cell"],
	["Cilia and currents","chalice_grazer","lantern_grazer","comb_grazer","crown_rotifer","amber_nautilus","glass_harp"],
	["On the hunt","needle_hunter","ribbon_hunter","trident_hunter","prism_hunter","twinspore","parasite"],
	["Toxic blooms","cyst","crown_cyst","bramble_cyst","thistle_capsule","lace_parasite","veil_parasite"],
	["The nursery","spore","snow_spore","comet_spore","glasswing_spore","sail_spore","moonlace"],
	["Division and growth","glowdrift","divider","ribbon_divider","hourglass_divider","bell_bud","warden"],
	["Life in the pond","pennate","ciliate","centric","pond_amoeba","mother","feast"],
	["Three waters, three guardians","bellwether","regent","conjoined","fission","elastic","symbiosis"]
]
const LABELS := {"cell":"Colony cell","pennate":"Pennate diatom","ciliate":"Ciliate","centric":"Centric diatom","pond_amoeba":"Pond amoeba","mother":"Mother","feast":"Mother · Feast","fission":"Mother · Fission","elastic":"Mother · Elastic","symbiosis":"Mother · Symbiosis"}
const TRAITS := {"feast":["feast","enzyme","catalyst"],"fission":["fission","nursery","lure"],"elastic":["elastic","filter","residual"],"symbiosis":["symbiosis","grazer","frenzy"]}
const LENGTH := 96
var captions: Array[Label] = []
var lenses: Array[TextureRect] = []
var container: Control

func label(pos: Vector2, extent: Vector2, font_size: int, tint: Color, alignment: HorizontalAlignment) -> Label:
	var text := Label.new()
	text.position = pos
	text.size = extent
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text.horizontal_alignment = alignment
	text.add_theme_font_override("font",UI.font(UI.MEDIUM))
	text.add_theme_font_size_override("font_size",font_size)
	text.add_theme_color_override("font_color",tint)
	container.add_child(text)
	return text

func _initialize() -> void:
	root.unfocusable = true
	call_deferred("record")

func record() -> void:
	var out := ""
	var preview := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg=="--preview": preview = true
	if out.is_empty() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK:
		quit(1)
		return
	root.size = Vector2i(1920,1080)
	root.content_scale_size = root.size
	RenderingServer.set_default_clear_color(Color("05161d"))
	container = Control.new()
	root.add_child(container)
	container.size = root.size
	var heading := label(Vector2(84,25),Vector2(1290,76),48,UI.INK,HORIZONTAL_ALIGNMENT_LEFT)
	var number := label(Vector2(1250,38),Vector2(586,57),24,UI.ACCENT,HORIZONTAL_ALIGNMENT_RIGHT)
	var rule := ColorRect.new()
	rule.position = Vector2(84,119)
	rule.size = Vector2(1752,1)
	rule.color = Color(.59,.84,.85,.33)
	container.add_child(rule)
	for i in 6:
		var view := Lens.new()
		view.position = Vector2(60+i%3*600,137+459*(i/3))
		view.size = Vector2(600,380)
		container.add_child(view)
		lenses.append(view)
		captions.append(label(view.position+Vector2(0,379),Vector2(600,50),28,UI.INK,HORIZONTAL_ALIGNMENT_CENTER))
	var roster: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/creature_films.json"))
	var unseen := roster.keys()
	var index := 0
	for page in CHAPTERS.size():
		var section: Array = CHAPTERS[page]
		heading.text = section[0]
		number.text = "PETRIVERSE     /     FIELD JOURNAL          %02d   /   09"%(page+1)
		for i in 6:
			var key: String = section[i+1]
			unseen.erase(key)
			var id := "mother" if TRAITS.has(key) else Lens.model_for(key)
			var view = lenses[i]
			view.present(id,2,false)
			if view.rig==null:
				push_error("Absent model "+id)
				quit(1)
				return
			if TRAITS.has(key):
				view.set_skin(Mother.texture_for(10,TRAITS[key]))
				view.set_traits(TRAITS[key])
				for mutation in TRAITS[key]:
					if not view.organs.find_children("*"+mutation+"*","MeshInstance3D",true,false).any(func(node): return node.visible):
						push_error("Missing organ "+mutation)
						quit(1)
						return
			view.set_process(false)
			view.turn(Vector2.ZERO)
			captions[i].text = LABELS[key] if LABELS.has(key) else roster[key].name
		for frame in (1 if preview else LENGTH):
			var t := float(frame)/(LENGTH-1)
			for i in 6:
				var view = lenses[i]
				var angle := lerpf(-.47,3.48,smoothstep(-.035,1.035,t))
				var sign_x := -1. if i%2==0 else 1.
				var tilt := -.24+.37*t
				view.rig.rotation = Vector3(tilt,sign_x*angle,.1*sin(TAU*t+i*1.8))
				if view.subject in ["copper","drifter","divider","needle_hunter","pennate","hourglass_divider","twinspore"]:
					view.rig.rotation = Vector3(angle,tilt,.09*sin(t*TAU))
				view._process(1./24.)
			container.modulate.a = 1. if preview else minf(smoothstep(-1,6,frame),smoothstep(-1,6,LENGTH-1-frame))
			await process_frame
			await RenderingServer.frame_post_draw
			var image := container.get_viewport().get_texture().get_image()
			if frame==(0 if preview else 12):
				if image.save_jpg(out.path_join("plate-%02d.jpg"%(page+1)),.96)!=OK:
					quit(1)
					return
			if not preview and image.save_jpg(out.path_join("frame-%04d.jpg"%index),.97)!=OK:
				quit(1)
				return
			index+=1
		print("PLATE ",page+1,"  ",section[0]," ",index)
		for view in lenses: view.clear()
	print("COLLECTION TOUR ",index," frames, missing ",unseen)
	quit(0 if unseen.is_empty() else 1)
