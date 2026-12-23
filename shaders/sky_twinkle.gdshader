shader_type spatial;
// v1.5: estrellas que titilan encima del cielo fijo (las dibuja scripts/fx/sky_life.gd con un MultiMesh).
// Cada estrella es un cuadrito que siempre mira a la cámara. Color por instancia; en CUSTOM.x va la
// fase y en CUSTOM.y la velocidad del titileo.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float intensity = 2.6;

varying float v_tw;

void vertex() {
	float scale = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * scale, INV_VIEW_MATRIX[1] * scale,
			INV_VIEW_MATRIX[2] * scale, MODEL_MATRIX[3]);
	float s = 0.5 + 0.5 * sin(TIME * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x * 6.2832);
	float s2 = 0.5 + 0.5 * sin(TIME * INSTANCE_CUSTOM.y * 2.3 + INSTANCE_CUSTOM.x * 17.0);
	v_tw = 0.25 + 0.75 * pow(s, 3.0) * (0.7 + 0.3 * s2);
}

void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float d2 = dot(q, q);
	float core = exp(-d2 * 9.0);
	float spikes = (exp(-abs(q.x) * 22.0) + exp(-abs(q.y) * 22.0)) * exp(-d2 * 2.0) * 0.45;
	float a = (core + spikes * v_tw) * v_tw;
	ALBEDO = COLOR.rgb * intensity;
	ALPHA = clamp(a, 0.0, 1.0);
}
