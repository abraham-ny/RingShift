shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Front-plane water volume. The quad covers the whole chamber face; the
// fragment shader draws the water body below an animated wave line, a bright
// surface rim, a faint distortion of what is behind it (refraction) and
// subtle caustic shimmer. Almost invisible, slightly blue/green.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform float level = 7.2;
uniform float slosh = 0.0;
uniform float amp = 0.05;
uniform float time_s = 0.0;
uniform vec4 ripples[8];
uniform vec2 pressure = vec2(0.0);
uniform vec4 tint : source_color = vec4(0.30, 0.78, 0.85, 1.0);
uniform float tint_strength = 0.075;
uniform float distortion = 0.0009;
uniform float half_w = 6.0;
uniform bool fx_on = true;

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float surface_height(float x) {
	float h = level + slosh * (x / half_w) * 0.55;
	h += amp * (sin(x * 1.7 + time_s * 2.1) * 0.55 + sin(x * 3.1 - time_s * 2.9) * 0.3 + sin(x * 0.7 + time_s * 1.3) * 0.4);
	for (int i = 0; i < 8; i++) {
		vec4 rp = ripples[i];
		float age = time_s - rp.y;
		if (age > 0.0 && age < 5.0) {
			float dx = abs(x - rp.x);
			float wave = sin(dx * 3.2 - age * 7.0);
			h += rp.z * 0.16 * wave * exp(-age * 1.1) * exp(-dx * 0.22);
		}
	}
	return h;
}

void fragment() {
	float x = wpos.x;
	float y = wpos.y;
	float surf = surface_height(x);
	float below = surf - y;
	vec3 col = tint.rgb;
	float alpha = 0.0;
	if (below > 0.0) {
		float depth_t = clamp(below / 7.0, 0.0, 1.0);
		alpha = tint_strength + depth_t * 0.07;
		vec2 off = vec2(0.0);
		if (fx_on) {
			off.x = sin(y * 2.0 + time_s * 0.6 + x * 0.5) * distortion;
			off.y = cos(x * 1.6 + time_s * 0.5) * distortion * 0.6;
			off *= 1.0 + (pressure.x + pressure.y) * 0.5;
		}
		vec3 behind = texture(screen_tex, SCREEN_UV + off).rgb;
		col = mix(behind, behind * (tint.rgb * 0.8 + 0.25) + tint.rgb * 0.05, 0.9);
		// caustic shimmer
		if (fx_on) {
			float c = sin(x * 5.0 + time_s * 1.7 + sin(y * 4.0 + time_s)) * sin(y * 3.7 - time_s * 1.2 + x * 1.3);
			c = smoothstep(0.7, 1.0, c) * 0.025 * (1.0 - depth_t * 0.6);
			col += vec3(c);
		}
		// brighter band just under the surface
		float band = smoothstep(0.55, 0.0, below);
		col += tint.rgb * band * 0.18;
		alpha += band * 0.10;
		ALBEDO = col;
		ALPHA = clamp(alpha + 0.85 * 0.0, 0.0, 1.0);
		if (distortion > 0.0) {
			// Opaque-ish refraction sample requires alpha ~1 to show the distorted copy.
			ALPHA = 0.97;
			ALBEDO = mix(behind, col, clamp(tint_strength * 3.0 + depth_t * 0.2, 0.0, 0.5)) + tint.rgb * band * 0.12;
		}
	}
	// Surface line (visible from both sides)
	float line = smoothstep(0.075, 0.0, abs(y - surf));
	float glint = 0.5 + 0.5 * sin(x * 7.0 + time_s * 3.0);
	vec3 line_col = mix(vec3(0.75, 0.95, 1.0), vec3(1.0), glint);
	if (line > 0.0) {
		ALBEDO = mix(ALBEDO, line_col, line);
		ALPHA = max(ALPHA, line * 0.85);
	}
	if (below <= 0.0 && line <= 0.0) {
		discard;
	}
}
