shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never, ambient_light_disabled, specular_disabled;
#define SHALLOW
#define REFRACTIVE
#include "res://shaders/specimen_body.gdshaderinc"
