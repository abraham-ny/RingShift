shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Transparent plastic/glass front panel: faint tint, edge fresnel, a couple of
// soft diagonal reflection streaks that drift slightly with the view.

uniform vec4 tint : source_color = vec4(0.65, 0.9, 1.0, 1.0);
uniform float base_alpha = 0.025;
uniform float edge_alpha = 0.22;
uniform float streak_alpha = 0.10;
uniform float time_s = 0.0;
uniform float half_w = 6.0;
uniform float height = 8.0;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = vec2((wpos.x + half_w) / (half_w * 2.0), wpos.y / height);
	// Edge glow: distance to chamber borders
	float ex = min(uv.x, 1.0 - uv.x);
	float ey = min(uv.y, 1.0 - uv.y);
	float edge = smoothstep(0.06, 0.0, min(ex * 1.5, ey));
	// Diagonal streaks
	float d = uv.x * 1.0 + uv.y * 0.55 - time_s * 0.004;
	float s1 = smoothstep(0.035, 0.0, abs(fract(d * 1.0) - 0.22));
	float s2 = smoothstep(0.015, 0.0, abs(fract(d * 1.0) - 0.30));
	float streaks = s1 * 0.8 + s2;
	float fade = smoothstep(0.0, 0.25, uv.y) * smoothstep(1.0, 0.7, uv.y);
	float a = base_alpha + edge * edge_alpha + streaks * streak_alpha * fade;
	ALBEDO = mix(tint.rgb, vec3(1.0), streaks * 0.6 + edge * 0.3);
	ALPHA = clamp(a, 0.0, 0.7);
}
