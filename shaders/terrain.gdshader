shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Four scanned ground layers blended by slope, height above water (UV2.x) and cover (COLOR),
// with snow and mud over them.
// Colour textures carry height in alpha, normal textures carry roughness in alpha.

#include "res://shaders/terrain.gdshaderinc"
