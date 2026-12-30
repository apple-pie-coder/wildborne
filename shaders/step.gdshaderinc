// Trees have up to three models: close (1), near (2) and far (3). Which one shows depends on
// how far away this one tree is, and at the border one dissolves into the other, grain by
// grain, so that together they always cover the same points. 0 means a single model, and 4 a
// near one without a close one.
// See scripts/world/tree_steps.gd, which leaves out what cannot be seen anyway.

// Where the eyes are, and how far the close models reach.
global uniform vec4 viewer;

// The share of a distance over which two models are both there.
const float STEP_BLEND = 0.09;

// The part of the grain that shows: everything from x up to y. `level` and `reach` come with each tree.
vec2 step_share(vec3 root, float level, float reach, bool in_shadow) {
	if (level < 0.5) {
		return vec2(0.0, 1.0);
	}
	float away = distance(root.xz, viewer.xz);
	float nearer = viewer.w > 0.0 && level < 3.5 ? 1.0 - smoothstep(viewer.w * (1.0 - STEP_BLEND * 2.0), viewer.w, away) : 0.0;
	float farther = smoothstep(reach * (1.0 - STEP_BLEND), reach * (1.0 + STEP_BLEND), away);
	if (level < 1.5) {
		return in_shadow ? vec2(2.0) : vec2(0.0, nearer);
	}
	// The near model also throws the shadow of the close one.
	return level < 2.5 || level > 3.5 ? vec2(in_shadow ? 0.0 : nearer, 1.0 - farther) : vec2(1.0 - farther, 1.0);
}

bool step_hides(vec2 share, vec2 pixel) {
	float grain = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
	return grain < share.x || grain >= share.y;
}
