extends Node2D
## A second objective looks obliquely into the existing water column. The
## overhead view and pointer picking stay fixed, even near the glass rim.
const DIAMETER := 276.
var stage := SubViewport.new()
var camera := Camera3D.new()
var glass := Sprite2D.new()
var focus := Vector2.ZERO
var side := 1.

func setup(source: SubViewport) -> void:
	name = "Loupe"
	z_index = 16
	stage.world_3d = source.world_3d
	stage.gui_disable_input = true
	stage.size = Vector2i(552,552)
	stage.msaa_3d = source.msaa_3d
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = DIAMETER/3.
	camera.near = 1.
	camera.far = 160.
	stage.add_child(camera)
	glass.texture = stage.get_texture()
	glass.scale = Vector2.ONE*.5
	glass.material = ShaderMaterial.new()
	glass.material.shader = preload("res://shaders/dish_loupe.gdshader")
	add_child(glass)

func aim(point: Vector2) -> void:
	if absf(point.x)>96.: side = -signf(point.x)
	focus = point
	glass.position = Vector2(point.x+side*178.,clampf(point.y-72.,-246.,246.))
	var target := Vector3(point.x,-point.y,0.)
	camera.look_at_from_position(target+Vector3(18.,-57.,82.),target,Vector3.UP)
	queue_redraw()

func _draw() -> void:
	var direction := focus.direction_to(glass.position)
	var ink := Color(.7,.96,.95,.79)
	draw_line(focus+direction*12.,glass.position-direction*132.,ink,1.,true)
	draw_arc(focus,10.,0.,TAU,40,ink,1.25,true)
	draw_circle(glass.position,136.,Color(.012,.035,.04,.92),true,-1.,true)
	draw_arc(glass.position,136.,0.,TAU,144,ink,1.,true)
