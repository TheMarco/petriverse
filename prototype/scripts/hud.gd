extends Node2D

const UI = preload("res://scripts/ui_style.gd")
const INK := UI.INK
const MUTED := UI.MUTED
const CYAN := UI.ACCENT
const Mutations = preload("res://scripts/mutations.gd")
const Plan = preload("res://scripts/run_plan.gd")
const MutationCard = preload("res://scripts/mutation_card.gd")
const SETTINGS := Rect2(230, 105, 820, 690)
## Tooltips appear after a short rest on a control and wrap to this width.
const TIP_DELAY := 0.45
const TIP_WIDTH := 300.0
var game: Node2D
## Draw target for every HUD helper. Overlays redirect it to their own layer.
var canvas: CanvasItem
var font: Font = UI.font(UI.REGULAR)
var pause_button: Button
var restart_button: Button
var debug_button: Button
var mode_button: Button
var motion_button: Button
var center_button: Button
var sound_button: Button
var sound_close: Button
var mute_button: Button
var music_slider: HSlider
var effects_slider: HSlider
var voice_slider: HSlider
var optic_buttons := []
var cards: Array[Button] = []
var comfort_motion_button: Button
var contrast_button: Button
var text_button: Button
var quality_button: Button
var assist_button: Button
var slow_button: Button
var fullscreen_button: Button
var tip_layer: Node2D
var tip_target: Control
var tip_wait := 0.0
var tip_alpha := 0.0
var tip_dismissed := false

## Native buttons with an optional keyboard hint and a drawn pause glyph.
class HudButton extends Button:
	var hint := ""
	var glyph := ""
	func _draw() -> void:
		var ink: Color = get_theme_color("font_disabled_color" if disabled else "font_color")
		if glyph == "pause":
			var middle := size / 2.0
			for x in [-5.5, 1.5]:
				draw_rect(Rect2(middle + Vector2(x, -7.0), Vector2(4.0, 14.0)), ink)
		if hint.is_empty():
			return
		var hint_font: Font = UI.font(UI.MEDIUM)
		var hint_width := hint_font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var label_width: float = get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
		# Centered captions keep the hint only where both fit without touching.
		if alignment == HORIZONTAL_ALIGNMENT_CENTER and (size.x + label_width) * 0.5 + 14.0 > size.x - 16.0 - hint_width:
			return
		draw_string(hint_font, Vector2(size.x - 16.0 - hint_width, size.y * 0.5 + 4.5), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(ink, 0.55))
	## The HUD draws its own wrapped tooltip; the engine's one-line popup stays silent.
	func _get_tooltip(_at: Vector2) -> String:
		return ""

## A hover area over drawn text that carries a HUD tooltip.
class TipZone extends Control:
	func _get_tooltip(_at: Vector2) -> String:
		return ""

## Draws the current tooltip above every HUD control and dialog.
class TipLayer extends Node2D:
	var hud: Node2D
	func _process(delta: float) -> void:
		hud.update_tip(delta)
	func _draw() -> void:
		hud.draw_tip(self)
	func _input(event: InputEvent) -> void:
		# Acting on a control answers its tooltip; it stays away until the pointer moves on.
		if (event is InputEventMouseButton or event is InputEventKey) and event.is_pressed():
			hud.dismiss_tip()

func _init() -> void:
	canvas = self
	# Above the lens pass (z 8) and the feel layer (z 9), whichever host adds it.
	z_index = 10

func _ready() -> void:
	game = get_parent()
	pause_button = button("Pause  ·  Space", Vector2(1080, 620), Vector2(164, 40), game.pause)
	restart_button = button("Restart  ·  R", Vector2(1080, 670), Vector2(164, 40), game.restart)
	mode_button = button("Input: drag  ·  C", Vector2(36, 674), Vector2(170, 38), game.toggle_mode)
	motion_button = button("Motion: full  ·  M", Vector2(36, 721), Vector2(170, 38), game.toggle_motion)
	debug_button = button("Inspect dish  ·  D", Vector2(1080, 721), Vector2(164, 38), game.toggle_debug)
	center_button = button("Resume", Vector2(536, 510), Vector2(208, 48), game.overlay_action)
	UI.style_button(center_button, "primary", 15)
	center_button.visible = false
	sound_button = button("Settings  ·  V", Vector2(36, 767), Vector2(170, 38), game.toggle_sound_settings)
	sound_close = button("Done", Vector2(540, 698), Vector2(200, 44), game.toggle_sound_settings)
	UI.style_button(sound_close, "primary", 15)
	mute_button = button("On", Vector2(690, 0), Vector2(200, 38), game.soundscape.toggle_mute)
	quality_button = button("Full", Vector2(690, 0), Vector2(200, 38), game.toggle_quality)
	comfort_motion_button = button("Full", Vector2(690, 0), Vector2(200, 38), game.toggle_motion)
	contrast_button = button("Soft", Vector2(690, 0), Vector2(200, 38), game.toggle_contrast)
	text_button = button("Standard", Vector2(690, 0), Vector2(200, 38), game.toggle_text)
	assist_button = button("Off", Vector2(690, 0), Vector2(200, 38), game.toggle_assistance)
	slow_button = button("Off", Vector2(690, 0), Vector2(200, 38), game.toggle_deliberation)
	fullscreen_button = button("Off", Vector2(690, 0), Vector2(200, 38), game.toggle_fullscreen)
	tip(mute_button, "Silences music and living sounds together. Your volume levels are kept.")
	tip(fullscreen_button, "F11 or Alt+Enter switches at any time.")
	tip(mode_button, "Drag through cells, or click each cell and press Enter to capture.")
	tip(comfort_motion_button, "Reduced motion stills camera shake, drifting water and animated effects.")
	tip(contrast_button, "Marks every ready cell and each organism's center, and keeps the lens crisp.")
	tip(text_button, "Larger text also switches to a simpler, reflowed layout.")
	tip(assist_button, "Closes a valid loop when you release just outside its starting cell.")
	tip(slow_button, "The dish runs at 35% speed while you hold a closed loop, so you can read its preview.")
	tip(quality_button, "Lowers lens and water effects for slower computers. Gameplay is unchanged.")
	for key in game.OPTICS:
		optic_buttons.append(button("On",Vector2.ZERO,Vector2(150,36),game.toggle_optic.bind(key)))
	tip(optic_buttons[-1],"Show 3D creatures in the dish and Journal films. Choose Balanced or Full detail. Press B to switch during play.")
	voice_slider = volume_slider(Vector2(560,0),game.soundscape.narration_volume,game.soundscape.set_narration_volume)
	music_slider = volume_slider(Vector2(560, 0), game.soundscape.music_volume, game.soundscape.set_music_volume)
	effects_slider = volume_slider(Vector2(560, 0), game.soundscape.effects_volume, game.soundscape.set_effects_volume)
	for i in 3:
		var card := MutationCard.new()
		card.position = Vector2(245 + i * 270, 325)
		card.size = Vector2(250, 346)
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.focus_mode = Control.FOCUS_ALL
		card.theme = UI.theme()
		for state in ["normal", "hover", "pressed", "focus", "disabled"]:
			var style := UI.box(Color(1, 1, 1, 0.03) if state != "hover" else Color(1, 1, 1, 0.06), 14, UI.LINE if state in ["normal", "disabled"] else UI.LINE_STRONG)
			if state == "focus":
				style.draw_center = false
				style.border_color = Color(CYAN, 0.7)
			card.add_theme_stylebox_override(state, style)
		card.pressed.connect(game.choose_evolution.bind(i))
		card.mouse_entered.connect(interface_sound.bind(card, "ui_hover"))
		add_child(card)
		cards.append(card)
	tip_layer = TipLayer.new()
	tip_layer.hud = self
	tip_layer.z_index = 50 # above every control and dialog this HUD owns
	add_child(tip_layer)
	refresh()

## A wrapped HUD tooltip with an optional bold title and key cap. The full
## text stays in tooltip_text for assistive technology.
func tip(control: Control, body: String, title: String = "", key: String = "") -> void:
	control.tooltip_text = (title + "\n" + body if not body.is_empty() else title) if not title.is_empty() else body
	control.set_meta("tip_title", title)
	control.set_meta("tip_key", key)

func dismiss_tip() -> void:
	tip_dismissed = true
	tip_alpha = 0.0
	if tip_layer != null:
		tip_layer.queue_redraw()

func update_tip(delta: float) -> void:
	var hovered: Control = get_viewport().gui_get_hovered_control() if is_inside_tree() else null
	if hovered != null and (hovered.tooltip_text.is_empty() or not is_ancestor_of(hovered) or not hovered.is_visible_in_tree() or hovered.modulate.a < 0.6):
		hovered = null
	if hovered != tip_target:
		# Moving from one tooltip straight to the next shows it at once.
		var warm := tip_alpha > 0.5 and hovered != null
		tip_target = hovered
		tip_dismissed = false
		tip_wait = TIP_DELAY if warm else 0.0
		tip_alpha = 0.0
		tip_layer.queue_redraw()
	if tip_target == null or tip_dismissed:
		if tip_alpha > 0.0:
			tip_alpha = 0.0
			tip_layer.queue_redraw()
		return
	tip_wait += delta
	if tip_wait >= TIP_DELAY:
		tip_alpha = minf(1.0, tip_alpha + delta / 0.12) if not game.reduced_motion else 1.0
		tip_layer.queue_redraw()

func draw_tip(layer: CanvasItem) -> void:
	if tip_target == null or tip_alpha <= 0.0 or not is_instance_valid(tip_target):
		return
	var title: String = tip_target.get_meta("tip_title", "")
	var key: String = tip_target.get_meta("tip_key", "")
	var body: String = tip_target.tooltip_text
	if not title.is_empty():
		body = body.trim_prefix(title).trim_prefix("\n")
	if title.is_empty() and body.strip_edges().is_empty():
		return
	var inner := TIP_WIDTH - 28.0
	var lines := PackedStringArray()
	for paragraph in body.split("\n"):
		if not paragraph.strip_edges().is_empty():
			lines.append_array(lines_for(paragraph.strip_edges(), inner, 13, UI.REGULAR))
	var body_face := UI.font(UI.REGULAR)
	var title_face := UI.font(UI.SEMIBOLD)
	var key_face := UI.font(UI.MEDIUM)
	var key_width := key_face.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 12.0 if not key.is_empty() else 0.0
	var width := title_face.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + (key_width + 10.0 if key_width > 0.0 else 0.0)
	for line in lines:
		width = maxf(width, body_face.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	width = minf(TIP_WIDTH, ceilf(width) + 28.0)
	var height := 22.0 + (17.0 if not title.is_empty() else 0.0) + (6.0 if not title.is_empty() and not lines.is_empty() else 0.0) + (lines.size() * 19.0 - 5.0 if not lines.is_empty() else 0.0)
	var anchor := tip_target.get_global_rect()
	var y := anchor.end.y + 8.0
	if y + height > 888.0:
		y = anchor.position.y - 8.0 - height
	var x := clampf(anchor.get_center().x - width * 0.5, 12.0, 1268.0 - width)
	var rise := (1.0 - tip_alpha) * 4.0
	var box := Rect2(x, y + rise, width, height)
	layer.modulate.a = tip_alpha
	layer.draw_style_box(UI.tip_box(), box)
	var cursor := box.position + Vector2(14.0, 11.0)
	if not title.is_empty():
		layer.draw_string(title_face, cursor + Vector2(0, 14), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
		if key_width > 0.0:
			var cap := Rect2(box.end.x - 14.0 - key_width, cursor.y + 1.0, key_width, 18.0)
			layer.draw_style_box(UI.box(Color(1, 1, 1, 0.06), 5, UI.LINE, Vector2.ZERO), cap)
			layer.draw_string(key_face, Vector2(cap.position.x + 6.0, cap.position.y + 13.0), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MUTED)
		cursor.y += 23.0
	for line in lines:
		layer.draw_string(body_face, cursor + Vector2(0, 13), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, INK if title.is_empty() else UI.MUTED)
		cursor.y += 19.0

func volume_slider(at: Vector2, value: float, action: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.position = at
	slider.size = Vector2(250, 26)
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = value
	slider.focus_mode = Control.FOCUS_ALL
	slider.accessibility_name = "Music volume" if action.get_method() == "set_music_volume" else "Narration volume" if action.get_method()=="set_narration_volume" else "Living sounds volume"
	slider.value_changed.connect(action)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UI.style_slider(slider)
	add_child(slider)
	return slider

func button(caption: String, at: Vector2, dimensions: Vector2, action: Callable, hint: String = "") -> Button:
	var result := HudButton.new()
	result.text = caption
	result.hint = hint
	result.position = at
	result.size = dimensions
	result.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	result.focus_mode = Control.FOCUS_ALL
	result.theme = UI.theme()
	UI.style_button(result, "secondary", 15)
	# The droplet is connected first: an action may hide its own button.
	result.pressed.connect(interface_sound.bind(result, "ui_press"))
	result.pressed.connect(action)
	result.mouse_entered.connect(interface_sound.bind(result, "ui_hover"))
	add_child(result)
	return result

## Quiet droplets acknowledge pointing and pressing; disabled controls stay silent.
func interface_sound(control: Control, cue: String) -> void:
	if game == null or game.get("soundscape") == null or not control.is_visible_in_tree():
		return
	if control is BaseButton and control.disabled:
		return
	game.soundscape.play_effect(cue, 0.55 if cue == "ui_press" else 0.35)

## One call places a control for the current screen: geometry, look and copy.
func place(control: Button, at: Vector2, dimensions: Vector2, variant: String, caption: String = "", hint: String = "", size_px: int = 15) -> void:
	# Copy and style first: a Button clamps its size to the old caption's width.
	if not caption.is_empty():
		control.text = caption
	UI.style_button(control, variant, size_px)
	if control is HudButton:
		control.set("hint", hint)
		control.queue_redraw()
	control.size = dimensions
	control.position = at

## Width that keeps a centered caption and its key hint close together.
func snug(caption: String, hint: String = "", size_px: int = 14) -> float:
	var text_width := UI.font(UI.MEDIUM).get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	if hint.is_empty():
		return ceilf(text_width + 40.0)
	var hint_width := UI.font(UI.MEDIUM).get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	return ceilf(text_width + 2.0 * (hint_width + 30.0))

func refresh() -> void:
	pause_button.text = "Resume  ·  Space" if game.run.state == "paused" else "Pause  ·  Space"
	pause_button.disabled = game.run.state in ["success", "loss", "evolve"]
	mode_button.text = "Input: clicks  ·  C" if game.click_mode else "Input: drag  ·  C"
	motion_button.text = "Motion: low  ·  M" if game.reduced_motion else "Motion: full  ·  M"
	debug_button.text = "Hide inspect  ·  D" if game.debug_mode else "Inspect dish  ·  D"
	debug_button.visible = game.developer_tools and game.run.state == "paused" and not game.settings_open
	center_button.visible = overlay_visible() and not game.settings_open and game.run.state != "evolve"
	center_button.text = "Resume encounter" if game.run.state == "paused" else "Grow again  ·  R"
	refresh_settings()
	if not game.settings_open:
		place(mode_button, Vector2(36, 674), Vector2(170, 38), "secondary", "Input: clicks  ·  C" if game.click_mode else "Input: drag  ·  C")
	for i in cards.size():
		cards[i].visible = game.run.evolution_ready() and not game.settings_open
		if cards[i].visible:
			cards[i].text_multiplier = 1.08 if game.large_text else 1.0
			cards[i].configure(Mutations.definition(game.run.offered_mutations[i]), i, game.run.mutations)
	queue_redraw()

## Two columns of grouped rows: [group, caption, key].
const SETTING_COLUMNS := [
	[["Sound", "Music", ""], ["", "Living sounds", ""], ["", "Narration", ""], ["", "All sound", ""], ["Play", "Input", "C"], ["", "Closure assistance", ""], ["", "Slow closed loops", ""], ["", "3D specimens", "B"]],
	[["Display", "Motion", "M"], ["", "Markers", ""], ["", "Text size", ""], ["", "Visual detail", ""], ["", "Full screen", "F11"], ["", "Grain", ""], ["", "Color fringe", ""], ["", "Light pulses", ""], ["", "Camera shake", ""]],
]
const SETTING_COLUMN_WIDTH := 340.0

func setting_x(column: int) -> float:
	return SETTINGS.position.x + 44.0 + column * (SETTING_COLUMN_WIDTH + 56.0)

## Group header baselines (-1 when a row starts no group) and row centers.
func setting_layout(column: int) -> Array:
	var result := []
	var y := SETTINGS.position.y + 112.0
	for i in SETTING_COLUMNS[column].size():
		var header := -1.0
		if not SETTING_COLUMNS[column][i][0].is_empty():
			if i > 0:
				y += 24.0
			header = y
			y += 34.0
		result.append({"header": header, "center": y})
		y += 46.0
	return result

func setting_controls() -> Array:
	return [[music_slider, effects_slider, voice_slider, mute_button, mode_button, assist_button, slow_button, optic_buttons[-1]], [comfort_motion_button, contrast_button, text_button, quality_button, fullscreen_button]+optic_buttons.slice(0,4)]

## Every comfort option lives in one dialog; gameplay screens stay uncluttered.
func refresh_settings() -> void:
	var open: bool = game.settings_open
	for control in optic_buttons+[sound_close, voice_slider, mute_button, music_slider, effects_slider, comfort_motion_button, contrast_button, text_button, quality_button, assist_button, slow_button, fullscreen_button]:
		control.visible = open
	if not open:
		return
	mode_button.visible = true
	var values := {mute_button: "Muted" if game.soundscape.muted else "On", mode_button: "Clicks" if game.click_mode else "Drag", assist_button: "On" if game.assisted_closure else "Off", slow_button: "On" if game.deliberate_capture else "Off", comfort_motion_button: "Reduced" if game.reduced_motion else "Full", contrast_button: "High contrast" if game.high_contrast else "Standard", text_button: "Larger" if game.large_text else "Standard", quality_button: ["Light", "Balanced", "Full"][game.visual_quality], fullscreen_button: "On" if game.fullscreen else "Off"}
	for i in optic_buttons.size():
		values[optic_buttons[i]] = "On" if game.visual_options[game.OPTICS.keys()[i]] else "Off"
	for column in 2:
		var layout := setting_layout(column)
		var right := setting_x(column) + SETTING_COLUMN_WIDTH
		for i in layout.size():
			var control: Control = setting_controls()[column][i]
			if control is HSlider:
				control.size = Vector2(168, 26)
				control.position = Vector2(right - 216.0, layout[i].center - 13.0)
			else:
				place(control, Vector2(right - 150.0, layout[i].center - 18.0), Vector2(150, 36), "secondary", values[control], "", 14)
	place(sound_close, Vector2(SETTINGS.get_center().x - 100.0, SETTINGS.end.y - 76.0), Vector2(200, 44), "primary", "Done", "Esc", 15)

func overlay_visible() -> bool:
	# Results must not cover the very bite that ended the encounter. Simulation
	# is already stopped; the persistent side Restart control remains available.
	if game.run.state == "evolve":
		return game.run.evolution_ready()
	if (game.run.full_run or game.run.harvest != null) and game.run.state == "success" and not game.run.clots.is_empty():
		return false
	return game.run.state != "active" and not (game.run.state in ["loss", "success"] and game.run.mother_damage.active())

func scaled(size_px: int, always: bool = false) -> int:
	return roundi(size_px * 1.3) if game.large_text and (always or size_px <= 17) else size_px

func measure(value: String, size_px: int, weight: int = 0) -> float:
	var actual := scaled(size_px)
	return UI.text_font(actual, weight).get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, actual).x

func label_at(value: String, at: Vector2, size_px: int = 16, color: Color = INK, weight: int = 0) -> void:
	var actual := scaled(size_px)
	canvas.draw_string(UI.text_font(actual, weight), at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, actual, color)

func right_at(value: String, at: Vector2, size_px: int = 16, color: Color = INK, weight: int = 0) -> void:
	label_at(value, Vector2(at.x - measure(value, size_px, weight), at.y), size_px, color, weight)

func centered(value: String, y: float, size_px: int, color: Color = INK, weight: int = 0, middle: float = 640.0) -> void:
	label_at(value, Vector2(middle - measure(value, size_px, weight) * 0.5, y), size_px, color, weight)

func lines_for(value: String, width: float, actual: int, weight: int) -> PackedStringArray:
	var face := UI.text_font(actual, weight)
	var result := PackedStringArray()
	var text := ""
	for word in value.split(" "):
		var next: String = word if text.is_empty() else text + " " + word
		if not text.is_empty() and face.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, actual).x > width:
			result.append(text)
			text = word
		else:
			text = next
		# Names may contain no spaces. Keep even a long single word inside its
		# column instead of drawing into the dish or beyond the window.
		while face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, actual).x > width:
			var cut := text.length()-1
			while cut>1 and face.get_string_size(text.substr(0,cut),HORIZONTAL_ALIGNMENT_LEFT,-1,actual).x>width:
				cut -= 1
			result.append(text.substr(0,cut))
			text = text.substr(cut)
	result.append(text)
	return result

func line_step(actual: int) -> float:
	return roundf(actual * 1.45)

## Draws wrapped text and returns the baseline of its last line.
func wrapped(value: String, at: Vector2, width: float, size_px: int = 14, color: Color = CYAN, weight: int = 0) -> float:
	var actual := scaled(size_px, true)
	var lines := lines_for(value, width, actual, weight)
	var y := at.y
	for i in lines.size():
		canvas.draw_string(UI.text_font(actual, weight), Vector2(at.x, y), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, actual, color)
		if i < lines.size() - 1:
			y += line_step(actual)
	return y

func wrapped_centered(value: String, y: float, width: float, size_px: int = 14, color: Color = MUTED, weight: int = 0, middle: float = 640.0) -> float:
	var actual := scaled(size_px, true)
	var face := UI.text_font(actual, weight)
	var lines := lines_for(value, width, actual, weight)
	for i in lines.size():
		var line_width := face.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, actual).x
		canvas.draw_string(face, Vector2(middle - line_width * 0.5, y), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, actual, color)
		if i < lines.size() - 1:
			y += line_step(actual)
	return y

func dialog(rect: Rect2) -> void:
	canvas.draw_style_box(UI.dialog_box(), rect)

func scrim() -> void:
	canvas.draw_rect(Rect2(0, 0, 1280, 900), UI.SCRIM)

func _draw() -> void:
	if game == null:
		return
	if game.run.harvest != null:
		draw_harvest()
		return
	var run = game.run
	label_at("M I C R O V E R S E", Vector2(36, 54), 22)
	label_at("ENCLOSE. ABSORB. EVOLVE.", Vector2(37, 80), 11, MUTED)
	label_at("01 / STILLWATER", Vector2(1080, 52), 14, CYAN)
	label_at(Plan.TITLES[run.stage_index] if run.full_run else "Enclosure study", Vector2(1080, 75), 13, MUTED)
	canvas.draw_line(Vector2(36, 134), Vector2(204, 134), Color("294148"), 1.0)
	label_at("MOTHER INTEGRITY", Vector2(36, 168), 12, MUTED)
	for i in run.max_integrity:
		var box := Rect2(36 + i * 33, 184, 25, 8)
		canvas.draw_rect(box, CYAN if i < run.integrity else Color("26393e"))
		if i >= run.integrity:
			canvas.draw_line(box.position, box.end, MUTED, 1.0)
	label_at("%d / %d" % [run.integrity,run.max_integrity], Vector2(36, 218), 14)
	if not run.critical_nuclei().is_empty():
		label_at("MOTHER UNDER THREAT", Vector2(36, 245), 12, Color("edb184"))
	label_at("ABSORPTION SCORE", Vector2(36, 277), 12, MUTED)
	label_at("%04d" % run.score, Vector2(33, 325), 43)
	label_at("BEST  %04d" % game.records.best_score, Vector2(36, 349), 13, MUTED)
	label_at("PROTECT THE MOTHER", Vector2(36, 432), 12, CYAN)
	var instructions := ["Start on a pale cell.", "Connect ready cells.", "Close at the first cell.", "Release to absorb."]
	if game.click_mode:
		instructions = ["Click a pale cell.", "Click ready cells.", "Click the first to close.", "Press Enter to absorb."]
	for i in instructions.size():
		label_at(instructions[i], Vector2(36, 462 + 26 * i), 14)
	label_at("3-%d cells per membrane" % run.selection.max_vertices, Vector2(36, 585), 13, MUTED)
	label_at("Base return · %.1fs" % run.board.tuning.recovery_seconds, Vector2(36, 608), 13, MUTED)
	label_at("Selected cells stay still.", Vector2(36, 632), 11, MUTED)
	var predator = run.boss()
	label_at("TWO HEARTS / ONE BODY" if run.stage_index == 3 else ("ENCOUNTER %d / 3" % (run.stage_index + 1) if run.full_run else "ENCOUNTER"), Vector2(1080, 167), 11, MUTED)
	label_at("%d / 3" % (predator.health if predator != null else 0) if run.stage_index == 3 else "%02d / %02d" % [run.encounter.resolved, run.encounter.budget], Vector2(1078, 207), 30)
	label_at("Protection layers" if run.stage_index == 3 else "Organisms resolved", Vector2(1080, 234), 13, MUTED)
	canvas.draw_rect(Rect2(1080, 251, 164, 3), Color("263d43"))
	var growth: float = 1.0 - predator.health / 3.0 if predator != null else float(run.encounter.resolved) / maxf(1.0, run.encounter.budget)
	canvas.draw_rect(Rect2(1080, 251, 164.0 * growth, 3), CYAN)
	label_at("%d in the dish" % run.enemies.size(), Vector2(1080, 282), 14)
	if predator != null:
		label_at("Enclose both hearts" if predator.can_take_pulse() else "Reforming · guard mother", Vector2(1080, 305), 12, MUTED)
	else:
		label_at("%d still approaching" % (run.encounter.budget - run.encounter.spawned), Vector2(1080, 305), 13, MUTED)
	if run.selection.active:
		var preview: Array = run.preview()
		label_at("MEMBRANE", Vector2(1080, 393), 12, CYAN)
		label_at("%d / %d cells" % [run.selection.path.size(), run.selection.max_vertices], Vector2(1080, 422), 22)
		if run.selection.can_close():
			var armor := 0
			for enemy in run.enemies:
				if preview.has(enemy.id) and enemy.kind == "shellback" and enemy.health > Mutations.damage(run.mutations, run.selection.path.size()):
					armor += 1
			label_at("%d within reach" % preview.size(), Vector2(1080, 457), 15)
			if armor > 0:
				label_at("%d shell%s will crack" % [armor, "s" if armor > 1 else ""], Vector2(1080, 482), 12, Color("e7bc86"))
			if preview.is_empty():
				var warning: String = run.preview_warning()
				label_at(warning if not warning.is_empty() else "Empty · still costs cells", Vector2(1080, 482), 12, Color("e7bc86"))
			label_at("Closed · release" if run.selection.closed and not game.click_mode else ("Closed · press Enter" if run.selection.closed else "Return to the first cell"), Vector2(1080, 513), 13, CYAN)
		else:
			label_at("Connect any ready cells", Vector2(1080, 457), 13, MUTED)
	elif game.toast_time > 0.0:
		wrapped(game.toast, Vector2(1080, 421), 164.0, 14, CYAN)
	if game.debug_mode:
		label_at("READY TRIANGLES  %d" % run.board.available_triangles(run.is_ready), Vector2(1080, 551), 11, CYAN)
		label_at("Last contacts: %s" % str(run.last_contacts), Vector2(1080, 574), 11, MUTED)
	centered(Plan.LESSONS[run.stage_index] if run.full_run and run.elapsed > 12.0 else "CONNECT CELLS. CLOSE A LOOP. PROTECT THE MOTHER.", 873, 13, CYAN)
	for i in run.mutations.size():
		var item := Mutations.definition(run.mutations[i])
		var x: float = 480.0 + i * 160.0
		label_at(item.name, Vector2(x - 65.0, 830), 12, CYAN)
	label_at("Right-click / Esc: cancel", Vector2(36, 818), 12, MUTED)
	label_at("Backtrack: previous cell", Vector2(36, 840), 12, MUTED)
	label_at("ONE DISH / THREE EVOLUTIONS" if run.full_run else "ONE DISH / 20 DRIFTERS", Vector2(1063, 840), 10, MUTED)
	if game.settings_open:
		draw_sound_settings()
	elif run.evolution_ready():
		scrim()
		dialog(Rect2(225, 208, 830, 498))
		centered("Evolution %s of III" % ["I", "II", "III"][run.stage_index], 252, 13, CYAN)
		centered("How will the colony grow?", 288, 30)
		centered("Choose one mutation. Take your time; the dish is still.", 314, 14, MUTED)
	elif overlay_visible():
		scrim()
		dialog(Rect2(235, 270, 810, 332))
		var title: String = {"paused": "A moment of stillness.", "success": "The colony endures.", "loss": "A fragile balance."}[run.state]
		centered(title, 369, 36)
		var subtitle: String = {"paused": "The dish is paused. Your cells can wait.", "success": "The Conjoined dissolves. Your colony has found its balance." if run.full_run else "All 20 Drifters resolved. The mother survives.", "loss": "The mother has lost its integrity. Begin a new colony."}[run.state]
		centered(subtitle, 410, 17, MUTED)
		centered("Score %04d   ·   Absorbed %d   ·   Integrity %d" % [run.score, run.kills, run.integrity], 460, 14, CYAN)
		if run.state != "paused":
			centered("%s   ·   Best capture %d   ·   %d:%02d" % ["New personal best" if game.records.new_record else "Best %04d" % game.records.best_score, run.best_capture, floori(run.elapsed / 60.0), int(run.elapsed) % 60], 490, 12, MUTED)

func draw_sound_settings() -> void:
	scrim()
	dialog(SETTINGS)
	centered("Settings", SETTINGS.position.y + 58.0, 28)
	centered("Changes save automatically. Hover an option to learn what it does.", SETTINGS.position.y + 84.0, 13, MUTED)
	var divider := SETTINGS.position.x + 44.0 + SETTING_COLUMN_WIDTH + 28.0
	canvas.draw_line(Vector2(divider, SETTINGS.position.y + 104.0), Vector2(divider, SETTINGS.end.y - 104.0), UI.LINE, 1.0)
	for column in 2:
		var layout := setting_layout(column)
		var left := setting_x(column)
		var right := left + SETTING_COLUMN_WIDTH
		for i in layout.size():
			var row: Array = SETTING_COLUMNS[column][i]
			if layout[i].header >= 0.0:
				var group: String = row[0].to_upper()
				label_at(group, Vector2(left, layout[i].header), 11, CYAN, UI.SEMIBOLD)
				var after := left + measure(group, 11, UI.SEMIBOLD) + 12.0
				canvas.draw_line(Vector2(after, layout[i].header - 4.0), Vector2(right, layout[i].header - 4.0), UI.LINE, 1.0)
			label_at(row[1], Vector2(left, layout[i].center + 5.0), 15, INK)
			if not row[2].is_empty():
				label_at(row[2], Vector2(left + measure(row[1], 15) + 10.0, layout[i].center + 5.0), 12, UI.FAINT, UI.MEDIUM)
	var sound := setting_layout(0)
	var edge := setting_x(0) + SETTING_COLUMN_WIDTH
	right_at("%d%%" % roundi(game.soundscape.music_volume * 100.0), Vector2(edge, sound[0].center + 5.0), 13, MUTED)
	right_at("%d%%" % roundi(game.soundscape.effects_volume * 100.0), Vector2(edge, sound[1].center + 5.0), 13, MUTED)
	right_at("%d%%" % roundi(game.soundscape.narration_volume*100),Vector2(edge,sound[2].center+5),13,MUTED)

func draw_harvest() -> void:
	var run = game.run
	var harvest = run.harvest
	var green := Color("c0e6a3")
	var poison := Color("efa8c5")
	label_at("M I C R O V E R S E", Vector2(36, 54), 22)
	label_at("A LIVING DISH / RISKY HARVEST", Vector2(37, 80), 11, MUTED)
	label_at("STILLWATER", Vector2(1080, 52), 14, CYAN)
	label_at("Feed in %d:%02d" % [int(harvest.DURATION) / 60, int(harvest.DURATION) % 60], Vector2(1080, 75), 13, MUTED)
	canvas.draw_line(Vector2(36, 134), Vector2(204, 134), Color("294148"), 1.0)
	label_at("MOTHER INTEGRITY", Vector2(36, 168), 12, MUTED)
	for i in run.max_integrity:
		var box := Rect2(36 + i * 33, 184, 25, 8)
		canvas.draw_rect(box, CYAN if i < run.integrity else Color("26393e"))
		if i >= run.integrity:
			canvas.draw_line(box.position, box.end, MUTED, 1.0)
	label_at("%d / %d organelles" % [run.integrity,run.max_integrity], Vector2(36, 218), 14)
	if not run.critical_nuclei().is_empty():
		label_at("MOTHER UNDER THREAT", Vector2(36, 245), 12, poison)
	label_at("NOURISH THE MOTHER", Vector2(36, 277), 12, green)
	label_at("%02d" % harvest.nourishment, Vector2(33, 325), 43, green)
	label_at("/ %d" % harvest.GOAL, Vector2(95, 323), 24, MUTED)
	canvas.draw_rect(Rect2(36, 349, 164, 4), Color("263d43"))
	canvas.draw_rect(Rect2(36, 349, 164.0 * harvest.nourishment / harvest.GOAL, 4), green)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var textures := [game.microscope.FOOD, game.microscope.CYST, game.microscope.DRIFTER]
	var names := ["Desmid · +1 food", "Cyst · −1 organelle", "Drifter · defend"]
	var colors := [green, poison, CYAN]
	for i in 3:
		var y := 398.0 + i * 51.0
		canvas.draw_texture_rect(textures[i], Rect2(30, y - 29, 43, 43), false)
		label_at(names[i], Vector2(78, y), 12, colors[i])
	label_at("DRAW A MEMBRANE", Vector2(36, 550), 12, CYAN)
	label_at("Start on a pale cell.", Vector2(36, 576), 13)
	label_at("Connect ready cells.", Vector2(36, 601), 13)
	label_at("Close, then Enter." if game.click_mode else "Close, then release.", Vector2(36, 626), 13)
	label_at("TIME TO FEED", Vector2(1080, 167), 12, MUTED)
	var remaining := maxi(0, ceili(harvest.DURATION - run.elapsed))
	label_at("%d:%02d" % [remaining / 60, remaining % 60], Vector2(1078, 207), 38, poison if remaining <= 15 else INK)
	label_at("%d food still needed" % (harvest.GOAL - harvest.nourishment), Vector2(1080, 238), 13, green)
	wrapped("Green lobed cells feed. Spiked cysts poison. Enclose their centers.", Vector2(1080, 283), 164, 13, MUTED)
	if run.selection.active:
		label_at("THIS MEMBRANE", Vector2(1080, 393), 12, CYAN)
		label_at("%d / 8 cells" % run.selection.path.size(), Vector2(1080, 422), 22)
		if run.selection.can_close():
			var outcome: Dictionary = run.harvest_preview()
			label_at("+%d nourishment" % outcome.food, Vector2(1080, 457), 15, green)
			label_at("−%d organelle%s" % [outcome.poison, "s" if outcome.poison != 1 else ""] if outcome.poison > 0 else "No poison enclosed", Vector2(1080, 482), 13, poison if outcome.poison > 0 else MUTED)
			var hint := "Return to the first cell"
			if run.selection.closed:
				hint = "Enter to harvest" if game.click_mode else "Release to harvest"
			if outcome.poison >= run.integrity:
				hint = "LETHAL · reshape the loop"
			elif harvest.nourishment + outcome.food >= harvest.GOAL:
				hint = "Enough food to win"
			elif outcome.threats > 0:
				hint = "%d invader%s absorbed" % [outcome.threats, "s" if outcome.threats != 1 else ""]
			wrapped(hint, Vector2(1080, 513), 164, 13, poison if outcome.poison >= run.integrity else CYAN)
		else:
			wrapped("Connect any ready cells.", Vector2(1080, 457), 164, 13, MUTED)
	elif game.toast_time > 0.0:
		wrapped(game.toast, Vector2(1080, 421), 164, 14, green)
	else:
		wrapped("A small safe meal, or a bigger risky feast?", Vector2(1080, 421), 164, 15, CYAN)
	if game.debug_mode:
		label_at("READY TRIANGLES  %d" % run.board.available_triangles(run.is_ready), Vector2(1080, 565), 11, CYAN)
	label_at("Right-click / Esc: cancel", Vector2(36, 818), 12, MUTED)
	label_at("Backtrack: previous cell", Vector2(36, 840), 12, MUTED)
	label_at("3-8 CELLS / 3s TO RETURN", Vector2(1063, 840), 10, MUTED)
	centered("LET THE CURRENT OPEN A GAP. CHOOSE WHAT YOU SWALLOW.", 873, 13, CYAN)
	if game.settings_open:
		draw_sound_settings()
	elif overlay_visible():
		scrim()
		dialog(Rect2(235, 270, 810, 332))
		var title: String = {"paused": "A moment of stillness.", "success": "The mother is nourished.", "loss": harvest.loss_title}[run.state]
		centered(title, 369, 36)
		var subtitle: String = "The dish is paused. Your cells can wait."
		if run.state == "success":
			subtitle = "A full meal, and a living colony."
		elif run.state == "loss":
			subtitle = harvest.loss_reason
		centered(subtitle, 410, 17, MUTED)
		centered("Nourishment %d / %d   ·   Organelles %d / %d" % [harvest.nourishment, harvest.GOAL, run.integrity,run.max_integrity], 460, 14, green)
		if run.state != "paused":
			centered("Largest meal %d   ·   Cysts swallowed %d   ·   %.1fs" % [run.best_capture, harvest.poison_taken, run.elapsed], 490, 12, MUTED)
