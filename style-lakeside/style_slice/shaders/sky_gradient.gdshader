shader_type sky;

uniform vec3 sky_zenith : source_color = vec3(0.180, 0.278, 0.365);
uniform vec3 sky_mid : source_color = vec3(0.290, 0.400, 0.471);
uniform vec3 sky_horizon : source_color = vec3(0.878, 0.545, 0.369);
uniform vec3 sky_nadir : source_color = vec3(0.141, 0.243, 0.302);
uniform vec3 sun_color : source_color = vec3(1.0, 0.80, 0.54);
uniform vec3 sun_dir = vec3(-0.32, 0.14, -0.94);
uniform float horizon_warmth = 0.85;
uniform float sun_size = 0.042;
uniform float star_amount = 0.0;
uniform float cloud_opacity = 0.24;
uniform float time_sec = 0.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float snoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec3 sdir = normalize(sun_dir);
	float elev = clamp(dir.y, -1.0, 1.0);

	// Clean multi-stop Firewatch sky gradient
	vec3 sky_col = mix(sky_horizon, sky_mid, smoothstep(0.0, 0.24, max(0.0, elev)));
	sky_col = mix(sky_col, sky_zenith, smoothstep(0.18, 0.78, max(0.0, elev)));

	// Directional sunset glow band focused around the sun azimuth
	float sun_dot = max(0.0, dot(dir, sdir));
	float az_warm = pow(sun_dot, 3.0) * smoothstep(0.42, -0.02, elev) * horizon_warmth;
	sky_col = mix(sky_col, sky_horizon, clamp(az_warm * 0.85, 0.0, 0.92));

	// Soft layered painterly cloud ribbons (very subtle, drifting slowly)
	if (elev > 0.015 && cloud_opacity > 0.01) {
		vec2 cuv = dir.xz / (elev + 0.19) * 0.55 + vec2(time_sec * 0.004, -time_sec * 0.0015);
		float n1 = snoise(cuv * 1.4);
		float n2 = snoise(cuv * 3.1 + vec2(4.2, 1.7));
		float cloud_mask = smoothstep(0.48, 0.78, n1 * 0.7 + n2 * 0.3);
		cloud_mask *= smoothstep(0.02, 0.16, elev) * smoothstep(0.88, 0.25, elev);
		vec3 cloud_col = mix(sky_mid * 1.12, mix(sky_horizon, sun_color, 0.35), 0.35 + 0.55 * pow(sun_dot, 2.0) * horizon_warmth);
		sky_col = mix(sky_col, cloud_col, cloud_mask * cloud_opacity);
	}

	// Soft sun / moon disc (restrained so it glows warmly without blowing out the window frame)
	float ang = acos(clamp(dot(dir, sdir), -1.0, 1.0));
	float disc = smoothstep(sun_size * 1.05, sun_size * 0.42, ang);
	float halo = pow(sun_dot, 12.0) * 0.28 * (0.45 + 0.55 * horizon_warmth);
	sky_col += sun_color * (disc * 0.62 + halo) * smoothstep(-0.04, 0.03, elev);

	// Delicate stars for blue-hour night preset
	if (star_amount > 0.01 && elev > 0.06) {
		vec2 suv = floor(dir.xz / max(0.15, elev) * 140.0);
		float st = hash21(suv);
		float twinkle = 0.75 + 0.25 * sin(time_sec * 1.4 + st * 45.0);
		float star = smoothstep(0.994, 0.9995, st) * smoothstep(0.06, 0.28, elev) * star_amount * twinkle;
		sky_col += vec3(0.85, 0.90, 1.0) * star * 1.15;
	}

	// Below horizon blends cleanly into deep lake blue/cold shadow
	if (elev < 0.0) {
		sky_col = mix(mix(sky_mid, sky_horizon, 0.32 * horizon_warmth), sky_nadir, smoothstep(0.0, -0.35, elev));
	}

	COLOR = sky_col;
}
