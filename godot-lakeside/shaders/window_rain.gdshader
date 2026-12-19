shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

// Rain-reactive window glass. This is an overlay-only shader on purpose:
// screen-space refraction sampled an opaque-only prepass in Forward+, which
// replaced transparent layers behind the pane (harbour backdrop / water) with
// a coarse ghost copy and produced visible square mosaic tiles. Keeping the
// pane as a clean alpha overlay preserves every pixel of the real 3D view
// behind it on desktop, web and mobile alike.
//
// Droplets are shaded as glass beads rather than bright blobs: a low-alpha
// cool body, a thin bright rim / lower crescent and a pinpoint glint. The
// drop grid uses metric world-space pane coordinates so every window shows
// the same real-world droplet size regardless of mesh UV stretching.

uniform vec4 glass_tint : source_color = vec4(0.80, 0.90, 0.96, 0.030);
uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float streak_scale : hint_range(0.5, 12.0) = 2.4;
uniform float condensation : hint_range(0.0, 1.0) = 0.0;
uniform float sill_y = -1000.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

// One layer of gravity-driven sliding droplets. Returns
// vec4(body, trail, rim_crescent, glint).
vec4 sliding_layer(vec2 uv, float t, float rain, float seed) {
	vec2 st = uv + vec2(seed, seed * 0.37);
	vec2 id = floor(st);
	float n = hash21(id);
	float n2 = hash21(id + 3.7);
	vec2 gv = fract(st) - 0.5;

	// Each cell hosts one drop on its own slow descent cycle with a pause.
	float cycle = fract(t * (0.030 + 0.055 * n2) + n * 7.13);
	float cy = 0.42 - cycle * 0.84;
	float wob = sin(gv.y * 7.0 + n * 6.2831) * 0.06;
	vec2 d = gv - vec2(wob, cy);
	d.x *= 1.25;
	float r = length(d);
	float rad = mix(0.028, 0.046, hash21(id + 8.1));
	float life = smoothstep(0.0, 0.12, cycle) * (1.0 - smoothstep(0.86, 1.0, cycle));
	float active = step(mix(0.90, 0.60, rain), n) * life;

	float body = active * (1.0 - smoothstep(rad * 0.55, rad, r));
	float rim = active * smoothstep(rad * 0.48, rad * 0.92, r) * (1.0 - smoothstep(rad * 0.92, rad * 1.06, r));
	float crescent = smoothstep(-0.15, 0.9, d.y / max(r, 0.0001));
	float glint = active * (1.0 - smoothstep(0.0, rad * 0.30, length(d - vec2(-rad * 0.28, -rad * 0.30))));

	// Thin wet trail above the drop. It lengthens as the drop descends and is
	// faded toward the tail so the wrap at the top of the cell is invisible.
	float ty = gv.y - cy;
	float trail_len = 0.08 + 0.40 * cycle;
	float tm = step(0.0, ty) * (1.0 - smoothstep(0.0, trail_len, ty));
	float tx = 1.0 - smoothstep(rad * 0.08, rad * 0.40, abs(gv.x - wob));
	float trail = active * tm * tx * 0.55;
	// Residual micro-beads clinging to the wet trail.
	float beads = active * tm * tx * (0.5 + 0.5 * sin(ty * 88.0 + n * 20.0)) * 0.35;

	return vec4(body, max(trail, beads), rim * crescent, glint);
}

// Tiny static condensation beads scattered over the pane.
vec4 static_beads(vec2 uv, float t, float rain) {
	vec2 p = uv * 5.6;
	vec2 id = floor(p);
	vec2 gv = fract(p) - 0.5;
	float n = hash21(id + 5.3);
	vec2 off = (vec2(n, hash21(id + 11.7)) - 0.5) * 0.55;
	vec2 d = gv - off;
	float r = length(d);
	float rad = mix(0.05, 0.17, hash21(id + 19.1));
	float life = 0.7 + 0.3 * sin(t * 0.25 + n * 6.2831);
	float active = step(mix(0.95, 0.84, rain), hash21(id + 2.9)) * life;
	float body = active * (1.0 - smoothstep(rad * 0.50, rad, r));
	float rim = active * smoothstep(rad * 0.50, rad * 0.92, r) * (1.0 - smoothstep(rad * 0.92, rad * 1.05, r));
	float glint = active * (1.0 - smoothstep(0.0, rad * 0.32, length(d - vec2(-rad * 0.25, -rad * 0.28))));
	return vec4(body, rim, glint, 0.0);
}

void over(inout vec3 c, inout float a, vec3 layer_col, float layer_a) {
	layer_a = clamp(layer_a, 0.0, 1.0);
	float na = layer_a + a * (1.0 - layer_a);
	c = (layer_col * layer_a + c * a * (1.0 - layer_a)) / max(na, 0.0001);
	a = na;
}

void fragment() {
	float rain = clamp(rain_intensity, 0.0, 1.0);

	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 pane;
	if (abs(wn.y) > 0.7) {
		pane = wpos.xz;
	} else if (abs(wn.x) > abs(wn.z)) {
		pane = vec2(wpos.z, wpos.y);
	} else {
		pane = vec2(wpos.x, wpos.y);
	}
	vec2 uv = pane * streak_scale;

	vec4 l1 = sliding_layer(uv, TIME, rain, 0.0);
	vec4 l2 = sliding_layer(uv * 1.47 + vec2(3.7, 1.9), TIME * 0.83, rain, 5.1);
	vec4 sb = static_beads(uv, TIME, rain);

	float body = clamp(l1.x + l2.x * 0.8 + sb.x * 0.55, 0.0, 1.0) * rain;
	float trail = clamp(l1.y + l2.y * 0.8 + sb.x * 0.18, 0.0, 1.0) * rain;
	float rim = clamp(l1.z + l2.z * 0.8 + sb.y * 0.55, 0.0, 1.0) * rain;
	float glint = clamp(l1.w + l2.w * 0.8 + sb.z * 0.85, 0.0, 1.0) * rain;

	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	// Pane-edge condensation, wiped slightly clearer where drops pass.
	vec2 edge_d = abs(UV - vec2(0.5)) * 2.0;
	float wipe = clamp(1.0 - (body + trail) * 0.7, 0.3, 1.0);
	float edge_mist = smoothstep(0.64, 1.0, max(edge_d.x, edge_d.y)) * 0.05 * rain * wipe;

	vec3 col = vec3(0.72, 0.82, 0.90);
	float alpha = glass_tint.a * 0.6 + fresnel * 0.03;

	over(col, alpha, glass_tint.rgb * 0.75, edge_mist * 0.25);
	// Cold sill condensation creeping up the bottom edge of the glass
	if (condensation > 0.001) {
		float height_above_sill = wpos.y - sill_y;
		float band = 1.0 - smoothstep(0.0, 0.34, height_above_sill);
		float wisp = 0.55 + 0.45 * sin(wpos.x * 17.0 + wpos.z * 13.0 + wpos.y * 9.0);
		float cold = band * condensation * (0.55 + 0.45 * wisp);
		over(col, alpha, vec3(0.84, 0.90, 0.95), cold * 0.20);
	}
	// Water bodies slightly darken and cool the view behind them like refraction.
	over(col, alpha, vec3(0.05, 0.09, 0.13), body * 0.16 + trail * 0.06);
	// Thin bright rim, lower crescent and pinpoint glint.
	over(col, alpha, vec3(0.80, 0.89, 0.97), rim * 0.32 + trail * 0.05);
	over(col, alpha, vec3(0.96, 0.99, 1.0), glint * 0.60);

	ALBEDO = col;
	ALPHA = clamp(alpha, 0.008, 0.55);
}
