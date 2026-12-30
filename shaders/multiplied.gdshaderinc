// For sheets that multiply the picture behind them. The phone renderer halves every colour before
// it writes it, to have room for bright ones, so a factor has to be doubled there. More than
// 1 does not fit: on phones a sheet can darken but not brighten.
vec3 multiplied(vec3 light) {
#if CURRENT_RENDERER == RENDERER_MOBILE
	return min(light, vec3(1.0)) * 2.0;
#else
	return light;
#endif
}
