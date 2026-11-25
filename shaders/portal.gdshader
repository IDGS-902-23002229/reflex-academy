shader_type spatial;
// Disco del portal Omega: remolino de energía que gira hacia el centro.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color_a : source_color = vec4(1.0, 0.2, 0.8, 1.0);
uniform vec4 color_b : source_color = vec4(0.25, 0.6, 1.0, 1.0);
uniform float intensity = 1.6;
uniform float open = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float swirl = a + 3.0 / (r + 0.25) + TIME * 1.6;
	float n = noise(vec2(swirl * 1.5, r * 6.0 - TIME * 2.0)) * 0.6 + noise(vec2(swirl * 4.0, r * 14.0)) * 0.4;
	float bands = 0.5 + 0.5 * sin(swirl * 3.0 + n * 4.0);
	vec3 col = mix(color_b.rgb, color_a.rgb, bands) * (0.4 + n);
	float core = smoothstep(0.35, 0.0, r);
	float edge = smoothstep(1.0, 0.85, r);
	ALBEDO = (col + vec3(1.0, 0.9, 1.0) * core * 1.5) * intensity;
	ALPHA = clamp(edge * (0.35 + 0.65 * n) * open, 0.0, 1.0);
}
