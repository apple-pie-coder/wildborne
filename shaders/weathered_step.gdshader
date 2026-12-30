shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Trunks and branches: like weathered.gdshader, and one model dissolves into the next.

#define DISSOLVES
#include "res://shaders/weathered.gdshaderinc"
