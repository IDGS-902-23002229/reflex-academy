shader_type spatial;
// Holograma: bordes brillantes (fresnel), líneas de escaneo y parpadeo.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 color : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform float intensity = 1.8;
uniform float scan_density = 38.0;
uniform float talk = 0.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float scan = 0.6 + 0.4 * sin(world_pos.y * scan_density - TIME * 5.0);
	float flicker = 0.93 + 0.07 * sin(TIME * 41.0);
	ALBEDO = color.rgb * intensity * (1.0 + talk * 0.7);
	ALPHA = clamp((0.16 + fresnel * 0.85) * scan * flicker, 0.0, 1.0);
}
