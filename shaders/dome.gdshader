shader_type spatial;
// Cúpula de cristal de la cápsula: rejilla hexagonal muy tenue y brillo en los bordes.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(0.25, 0.75, 1.0, 1.0);
uniform vec2 cells = vec2(72.0, 22.0);
uniform float line_alpha = 0.07;
uniform float rim_alpha = 0.12;

void fragment() {
	vec2 uv = UV * cells;
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(uv, r) - h;
	vec2 b = mod(uv - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 p = abs(g);
	float d = max(dot(p, normalize(vec2(1.0, 1.7320508))), p.x);
	float w = fwidth(d) * 1.5 + 0.015;
	float line = smoothstep(0.5 - w, 0.5, d);
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	ALBEDO = color.rgb;
	ALPHA = clamp(line * line_alpha + fres * rim_alpha, 0.0, 1.0);
}
