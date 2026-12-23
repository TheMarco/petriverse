shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/dish_optics.gdshaderinc"
uniform bool spatial_bed = false;

void fragment() {
	vec3 color = vec3(0.011, 0.022, 0.028);
	if (!spatial_bed) color = dish_optics(UV * vec2(1280.0,900.0));
	COLOR = vec4(color, 1.0);
}
