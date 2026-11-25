shader_type canvas_item;
// Mira telescópica: todo negro fuera de un círculo, con retícula fina y viñeta.

uniform vec4 tint : source_color = vec4(0.55, 1.0, 1.0, 0.9);

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (FRAGCOORD.xy - res * 0.5) / res.y;      // centro = (0,0), alto = 1
	float r = length(p);
	float radius = 0.42;
	float edge = smoothstep(radius, radius - 0.006, r);
	float vignette = smoothstep(radius, radius * 0.55, r);
	float line_w = 0.0016;
	float cross = (1.0 - smoothstep(0.0, line_w, abs(p.x))) * step(0.012, abs(p.y))
			+ (1.0 - smoothstep(0.0, line_w, abs(p.y))) * step(0.012, abs(p.x));
	float ring = 1.0 - smoothstep(0.0, 0.002, abs(r - radius + 0.004));
	float marks = 0.0;
	for (int i = 1; i <= 4; i++) {
		float d = float(i) * 0.06;
		marks += (1.0 - smoothstep(0.0, 0.0018, abs(p.y + d))) * step(abs(p.x), 0.014);
	}
	vec3 col = mix(vec3(0.0), tint.rgb, clamp(cross + ring + marks, 0.0, 1.0));
	float a = mix(1.0, 0.0, edge) + (1.0 - vignette) * 0.35 * edge + clamp(cross + ring + marks, 0.0, 1.0) * tint.a;
	COLOR = vec4(col, clamp(a, 0.0, 1.0));
}
