shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Roofs: like weathered.gdshader, and they wear out.

#define WEARS
#include "res://shaders/weathered.gdshaderinc"
