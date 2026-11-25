shader_type sky;
// Cielo de la academia: una cápsula en medio del espacio.
// Estrellas en tres capas, Vía Láctea con nebulosa, una galaxia espiral (tipo Andrómeda),
// un quásar con chorros, un planeta gigante con anillos y un agujero negro con disco de
// acreción que curva la luz de las estrellas detrás de él. También dibuja la estrella cercana
// (la luz direccional de la escena). Sin TIME: el cielo se calcula una vez y no gasta de más.
// Lo suave (nebulosa, galaxia) se calcula a media resolución para que corra bien en laptops.
render_mode use_half_res_pass, use_debanding;

uniform vec3 planet_dir = vec3(0.45, 0.42, -0.79);
uniform vec3 galaxy_dir = vec3(-0.62, 0.55, -0.56);
uniform vec3 blackhole_dir = vec3(-0.35, 0.40, 0.85);
uniform vec3 quasar_dir = vec3(0.74, 0.60, 0.30);
uniform vec3 band_normal = vec3(0.30, 0.55, 0.78);
uniform vec3 nebula_a : source_color = vec3(0.55, 0.12, 0.65);
uniform vec3 nebula_b : source_color = vec3(0.08, 0.35, 0.75);
uniform float star_power = 1.0;
uniform float nebula_power = 1.0;

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = hash13(i);
	float b = hash13(i + vec3(1.0, 0.0, 0.0));
	float c = hash13(i + vec3(0.0, 1.0, 0.0));
	float d = hash13(i + vec3(1.0, 1.0, 0.0));
	float e = hash13(i + vec3(0.0, 0.0, 1.0));
	float f1 = hash13(i + vec3(1.0, 0.0, 1.0));
	float g = hash13(i + vec3(0.0, 1.0, 1.0));
	float h = hash13(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(a, b, u.x), mix(c, d, u.x), u.y), mix(mix(e, f1, u.x), mix(g, h, u.x), u.y), u.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p = p * 2.07 + vec3(1.7, 9.2, 3.1);
		amp *= 0.5;
	}
	return v;
}

void basis(vec3 dir_c, out vec3 u, out vec3 v) {
	u = normalize(cross(dir_c, vec3(0.0, 1.0, 0.0)));
	v = cross(u, dir_c);
}

mat2 rot2(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, -s), vec2(s, c));
}

// --------------------------------------------------------------- PARTE SUAVE
vec3 galaxy(vec3 dir) {
	vec3 g = normalize(galaxy_dir);
	if (dot(dir, g) < 0.93) return vec3(0.0);
	vec3 u; vec3 v;
	basis(g, u, v);
	vec2 q = rot2(0.62) * (vec2(dot(dir, u), dot(dir, v)) / 0.14);
	q.y /= 0.36;
	float r = length(q);
	float ang = atan(q.y, q.x);
	float arms = pow(0.5 + 0.5 * cos(2.0 * ang - 6.5 * log(r + 0.06)), 2.0);
	float disk = exp(-r * 2.8);
	float core = exp(-r * r * 45.0);
	float dust = fbm(vec3(q * 5.0, 1.3));
	vec3 col = vec3(0.5, 0.62, 1.0) * disk * (0.3 + 1.0 * arms) * (0.45 + 0.8 * dust);
	col += vec3(1.0, 0.82, 0.55) * (core * 2.2 + exp(-r * 6.0) * 0.4);
	return col * 0.85 * smoothstep(1.5, 0.7, r);
}

vec3 smooth_sky(vec3 dir) {
	vec3 bn = normalize(band_normal);
	float band = exp(-pow(dot(dir, bn) / 0.2, 2.0));
	float n = fbm(dir * 3.2 + vec3(4.0));
	float n2 = fbm(dir * 7.5 + vec3(11.0));
	vec3 col = vec3(0.004, 0.006, 0.016);                     // fondo casi negro
	vec3 neb = mix(nebula_a, nebula_b, smoothstep(0.35, 0.65, n2));
	col += neb * pow(n, 3.0) * 0.55 * nebula_power;             // nebulosa por todo el cielo
	float lanes = smoothstep(0.42, 0.62, n2);                   // polvo oscuro en la banda
	col += vec3(0.42, 0.45, 0.65) * band * (0.25 + 0.6 * n) * (1.0 - 0.75 * lanes) * nebula_power;
	col += vec3(0.75, 0.5, 0.95) * band * pow(n, 2.0) * 0.35 * nebula_power;
	col += galaxy(dir);
	return col;
}

// --------------------------------------------------------------- PARTE NÍTIDA
vec3 star_layer(vec3 dir, float scale, float density, float size, float gain) {
	vec3 p = dir * scale;
	vec3 cell = floor(p);
	float h = hash13(cell);
	if (h > density) return vec3(0.0);
	vec3 c = hash33(cell + 17.0) * 0.7 + 0.15;
	vec3 f = p - cell;
	float d2 = dot(f - c, f - c);
	float b = exp(-d2 / (size * size));
	float t = hash13(cell + 5.3);
	vec3 col = mix(vec3(0.62, 0.75, 1.0), vec3(1.0, 0.86, 0.66), t);
	if (t > 0.93) col = vec3(1.0, 0.55, 0.45);
	return col * b * gain * (0.35 + 1.4 * fract(h * 37.0));
}

vec3 stars(vec3 dir) {
	vec3 bn = normalize(band_normal);
	float band = exp(-pow(dot(dir, bn) / 0.22, 2.0));
	vec3 s = star_layer(dir, 240.0, 0.14 + 0.32 * band, 0.13, 0.9);
	s += star_layer(dir, 120.0, 0.07 + 0.08 * band, 0.11, 1.6);
	vec3 big = star_layer(dir, 48.0, 0.035, 0.06, 6.0);
	return (s + big) * star_power;
}

vec3 quasar(vec3 dir) {
	vec3 qd = normalize(quasar_dir);
	if (dot(dir, qd) < 0.994) return vec3(0.0);
	vec3 u; vec3 v;
	basis(qd, u, v);
	vec2 q = vec2(dot(dir, u), dot(dir, v)) / 0.012;
	vec2 j = rot2(0.9) * q;
	float r = length(q);
	float core = exp(-r * r * 3.0) * 6.0 + exp(-r * 0.9) * 0.35;
	float jet = exp(-abs(j.x) * 3.5) * exp(-abs(j.y) * 0.25) * step(abs(j.y), 7.0) * smoothstep(0.5, 1.5, abs(j.y));
	float spikes = (exp(-abs(q.x) * 14.0) + exp(-abs(q.y) * 14.0)) * exp(-r * 0.55) * 0.7;
	return vec3(0.8, 0.88, 1.0) * core + vec3(0.65, 0.4, 1.0) * jet * 1.1 + vec3(0.85, 0.9, 1.0) * spikes;
}

// Planeta con anillos. occl = cuánto tapa lo que hay detrás; halo = brillo de la atmósfera.
vec3 planet(vec3 dir, out float occl, out vec3 halo) {
	occl = 0.0;
	halo = vec3(0.0);
	vec3 pd = normalize(planet_dir);
	if (dot(dir, pd) < 0.965) return vec3(0.0);
	vec3 u; vec3 v;
	basis(pd, u, v);
	vec2 q = vec2(dot(dir, u), dot(dir, v)) / 0.072;
	vec2 rq = rot2(0.38) * q;
	float rr = length(vec2(rq.x, rq.y / 0.27));
	float ring = smoothstep(1.4, 1.46, rr) * smoothstep(2.45, 2.35, rr);
	ring *= (0.55 + 0.45 * sin(rr * 40.0)) * (0.65 + 0.35 * sin(rr * 9.0));
	ring *= 1.0 - 0.85 * smoothstep(1.84, 1.88, rr) * smoothstep(1.98, 1.94, rr);   // división del anillo
	vec3 ring_tint = vec3(0.92, 0.8, 0.62) * 0.75;
	vec3 L = normalize(vec3(-0.65, 0.45, 0.6));
	float d2 = dot(q, q);
	if (d2 < 1.0) {
		float z = sqrt(1.0 - d2);
		vec3 n = vec3(q, z);
		float diff = clamp(dot(n, L), 0.0, 1.0);
		float lat = q.y * 0.95 + q.x * 0.3;
		float turb = fbm(vec3(q * vec2(2.0, 7.0), 2.0));
		float bands = 0.5 + 0.5 * sin(lat * 13.0 + turb * 4.0);
		vec3 base = mix(vec3(0.62, 0.36, 0.2), vec3(0.95, 0.8, 0.58), bands);
		base = mix(base, vec3(0.85, 0.45, 0.32), smoothstep(0.62, 0.75, turb) * 0.6);   // tormenta
		vec3 col = base * (diff * 1.15 + 0.02);
		col += vec3(0.35, 0.55, 1.0) * pow(1.0 - z, 3.0) * (diff + 0.15) * 0.9;           // atmósfera
		occl = 1.0;
		if (rq.y < 0.0) {
			col = mix(col, ring_tint * (0.4 + 0.6 * diff), ring * 0.9);                    // anillo por delante
		}
		return col;
	}
	occl = ring * 0.9;
	halo = vec3(0.35, 0.5, 1.0) * exp(-(sqrt(d2) - 1.0) * 14.0) * 0.3;
	return ring_tint;
}

vec3 sun(vec3 dir) {
	if (!LIGHT0_ENABLED) return vec3(0.0);
	float c = dot(dir, LIGHT0_DIRECTION);
	float a = acos(clamp(c, -1.0, 1.0));
	float disk = smoothstep(0.02, 0.016, a);
	float glow = exp(-a * 18.0) * 0.6 + exp(-a * 4.0) * 0.06;
	return LIGHT0_COLOR * (disk * 18.0 + glow * 2.0);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	if (AT_HALF_RES_PASS) {
		COLOR = smooth_sky(dir);
		ALPHA = 1.0;
	} else {
		vec3 bh = normalize(blackhole_dir);
		float cb = dot(dir, bh);
		vec3 col;
		if (cb > 0.97) {
			// Agujero negro: la luz de detrás se curva alrededor de la sombra
			vec3 u; vec3 v;
			basis(bh, u, v);
			vec2 q = vec2(dot(dir, u), dot(dir, v));
			float rs = 0.028;
			float r = length(q);
			float bend = rs * rs * 2.2 / max(r, rs * 0.5);
			vec3 dl = normalize(dir + normalize(dir - bh * cb) * bend);
			col = smooth_sky(dl) + stars(dl);
			col *= smoothstep(rs * 0.97, rs * 1.08, r);
			col += vec3(1.0, 0.86, 0.62) * exp(-pow((r - rs * 1.12) / (rs * 0.055), 2.0)) * 2.4;
			vec2 rq = rot2(-0.3) * q;
			float dr = length(vec2(rq.x, rq.y / 0.2)) / rs;
			float disk = smoothstep(1.45, 1.9, dr) * smoothstep(5.5, 3.0, dr);
			float doppler = 1.0 + 0.75 * rq.x / (length(rq) + 0.0001);
			vec3 dcol = mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.92, 0.75), smoothstep(4.0, 1.8, dr));
			dcol *= disk * doppler * 2.2 * (0.75 + 0.25 * sin(dr * 7.0));
			if (r > rs * 1.03 || rq.y < 0.0) col += dcol;
			col += vec3(1.0, 0.62, 0.25) * exp(-pow((r - rs * 1.55) / (rs * 0.2), 2.0)) * smoothstep(0.0, rs, rq.y) * 1.1;
		} else {
			col = (AT_CUBEMAP_PASS ? smooth_sky(dir) : HALF_RES_COLOR.rgb) + stars(dir);
		}
		col += quasar(dir);
		float occl;
		vec3 halo;
		vec3 pc = planet(dir, occl, halo);
		col = mix(col, pc, clamp(occl, 0.0, 1.0)) + halo;
		col += sun(dir) * (1.0 - clamp(occl, 0.0, 1.0));
		COLOR = col;
	}
}
